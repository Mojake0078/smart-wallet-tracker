// شاشة إضافة حركة: خانة مبلغ فيها آلة حاسبة، ولصق رسالة بنك يتحوّل لحركة مقترحة.
//
// الشاشة بتقف عند حدودها: بتقرا اللي المستخدم كتبه أو لزقه، بتوريه القراية قبل
// الحفظ، وبتسجّل الحركة في دفتر التطبيق. لو الشبكة مش موجودة، الإدخال بيتحفظ في
// الطابور وبينتظر المزامنة (شوف `offline_queue.dart`).
library;

import 'package:smart_bank_tracker_egypt/date_display.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/material.dart';

import '../../app_colors.dart';
import '../../app_icons.dart';
import '../../categories.dart';
import '../../last4.dart';
import '../../main.dart' show DatabaseService;
import '../../money_format.dart';
import 'amount_calculator.dart';
import 'ingest_a_ui.dart';
import 'ledger_writer.dart';
import 'offline_queue.dart';
import 'pasted_message.dart';
import 'queue_location.dart';

class OraAddEntryScreen extends StatefulWidget {
  const OraAddEntryScreen({
    super.key,
    this.ledger,
    this.queue,
    this.now,
    this.isOnline,
    this.loadAccounts,
  });

  /// اللي بيسجل الحركة. الاختبارات بتحط واحد مزيّف.
  final OraLedger? ledger;

  /// طابور الإدخالات. الاختبارات بتحط واحد على مجلد مؤقت.
  final OfflineEntryQueue? queue;

  final DateTime Function()? now;

  /// هل الشبكة موجودة. الاختبارات بتحط دالة ثابتة.
  final Future<bool> Function()? isOnline;

  final Future<List<Map<String, dynamic>>> Function()? loadAccounts;

  @override
  State<OraAddEntryScreen> createState() => _OraAddEntryScreenState();
}

class _OraAddEntryScreenState extends State<OraAddEntryScreen> {
  final TextEditingController _amountController = TextEditingController();
  final TextEditingController _titleController = TextEditingController();
  final TextEditingController _dateController = TextEditingController();

  /// رسالة الخانة لما اللي اتكتب مش تاريخ مفهوم. null يعني تمام.
  String? _dateProblem;

  String _type = 'debit';
  String _categoryId = 'food';
  int? _accountId;
  String? _accountTail;
  late DateTime _date;
  List<Map<String, dynamic>> _accounts = const <Map<String, dynamic>>[];

  /// من فين الحركة جت: 'manual' أو 'paste'.
  String _source = 'manual';
  String _rawText = '';
  List<String> _notes = const <String>[];
  AmountExpression _expression =
      const AmountExpression.rejected(kAmountEmptyReason, isExpression: false);
  bool _saving = false;

  DateTime get _now => (widget.now ?? DateTime.now)();

  @override
  void initState() {
    super.initState();
    final DateTime now = _now;
    _date = DateTime(now.year, now.month, now.day);
    _dateController.text = formatDay(_date);
    _loadAccounts();
  }

  @override
  void dispose() {
    _amountController.dispose();
    _titleController.dispose();
    _dateController.dispose();
    super.dispose();
  }

  Future<void> _loadAccounts() async {
    final Future<List<Map<String, dynamic>>> Function() loader =
        widget.loadAccounts ?? DatabaseService.instance.getAccounts;
    List<Map<String, dynamic>> accounts;
    try {
      accounts = await loader();
    } catch (_) {
      accounts = <Map<String, dynamic>>[];
    }
    if (!mounted) return;
    setState(() {
      _accounts = accounts
          .where((Map<String, dynamic> row) => row['closed_at'] == null)
          .toList();
    });
  }

  List<AppCategory> get _categories => kAllCategories
      .where((AppCategory category) => _type == 'credit'
          ? category.kind == CategoryKind.income
          : category.kind == CategoryKind.expense)
      .toList();

  void _setType(String type) {
    if (_type == type) return;
    setState(() {
      _type = type;
      final List<AppCategory> allowed = kAllCategories
          .where((AppCategory category) => type == 'credit'
              ? category.kind == CategoryKind.income
              : category.kind == CategoryKind.expense)
          .toList();
      if (!allowed.any((AppCategory category) => category.id == _categoryId)) {
        _categoryId = allowed.isEmpty ? 'other' : allowed.first.id;
      }
    });
  }

  void _snack(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        key: const Key('ora-add-result'),
        content: Text(message),
      ),
    );
  }

  Future<bool> _checkOnline() async {
    try {
      final List<ConnectivityResult> results =
          await Connectivity().checkConnectivity();
      return !results.contains(ConnectivityResult.none);
    } catch (_) {
      // مش عارفين حالة الشبكة (منصة مش مدعومة): بنسجل على طول بدل ما نحبس
      // إدخال المستخدم في الطابور بسبب سؤال مالوش جواب.
      return true;
    }
  }

  OfflineEntryQueue get _queue =>
      widget.queue ??
      OfflineEntryQueue(
        directory: oraQueueDirectory,
        now: widget.now ?? DateTime.now,
      );

  OraLedger get _ledger => widget.ledger ?? const DatabaseLedger();

  Future<void> _openPasteSheet() async {
    final PastedReading? reading = await showModalBottomSheet<PastedReading>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).colorScheme.surfaceContainerLow,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (BuildContext sheetContext) => const _PasteSheet(),
    );
    if (reading == null || !mounted) return;
    setState(() {
      _source = 'paste';
      _rawText = reading.rawText;
      _notes = reading.notes;
      _accountTail = reading.accountTail;
      _amountController.text = plainAmountText(reading.amount!);
      _expression = readAmountExpression(_amountController.text);
      _type = reading.type ?? _type;
      _categoryId = reading.categoryId ?? _categoryId;
      _titleController.text = reading.title ?? '';
      final int? matched = _matchAccount(reading.accountTail);
      if (matched != null) _accountId = matched;
    });
  }

  /// الحساب اللي آخر أرقامه مطابقة للي في الرسالة. لو مفيش، المستخدم بيختار.
  int? _matchAccount(String? tail) {
    if (tail == null) return null;
    final String digits = digitsOnly(tail);
    if (digits.isEmpty) return null;
    for (final Map<String, dynamic> account in _accounts) {
      final String accountTail = normalizeLast4('${account['last4'] ?? ''}');
      if (accountTail.isNotEmpty && accountTail.endsWith(digits)) {
        return account['id'] as int;
      }
    }
    return null;
  }

  String _dedupeKey(double amount, String title) {
    if (_source != 'paste') return '';
    final String day =
        '${_date.year}-${_date.month.toString().padLeft(2, '0')}-${_date.day.toString().padLeft(2, '0')}';
    return 'ora-ingest-a|paste|${amount.toStringAsFixed(2)}|$day|$title|${_accountTail ?? ''}';
  }

  Future<void> _save() async {
    final AmountExpression expression = readAmountExpression(_amountController.text);
    if (!expression.ok) {
      _snack(expression.reason ?? kAmountEmptyReason);
      return;
    }
    final double amount = expression.value!;
    if (amount <= 0) {
      _snack(kAmountNotPositiveReason);
      return;
    }
    final AppCategory category = categoryById(_categoryId);
    final String typed = _titleController.text.trim();
    final String title = typed.isEmpty ? category.label : typed;

    final DateTime now = _now;
    final LedgerEntry entry = LedgerEntry(
      title: title,
      type: _type,
      amount: amount,
      categoryId: _categoryId,
      date: DateTime(_date.year, _date.month, _date.day, now.hour, now.minute),
      accountId: _accountId,
      accountTail: _accountTail,
      rawText: _rawText,
      sourceLabel: _source,
      dedupeKey: _dedupeKey(amount, title),
    );

    setState(() => _saving = true);
    // الطابور الأول: الإدخال بيتكتب على القرص قبل أي محاولة تسجيل، فلو التطبيق
    // اتقفل في النص ما يضيعش.
    final QueuedEntry queued = await _queue.add(entry.toJson());
    final bool online = await (widget.isOnline ?? _checkOnline)();
    LedgerResult? result;
    if (online) {
      try {
        result = await _ledger.write(entry);
      } catch (_) {
        result = null;
      }
    }
    if (result != null && (result.saved || result.duplicate)) {
      await _queue.remove(queued.id);
      if (!mounted) return;
      setState(() => _saving = false);
      _snack(result.saved ? 'اتسجلت الحركة' : kDuplicateMovementReason);
      Navigator.of(context).pop(true);
      return;
    }
    if (!mounted) return;
    setState(() => _saving = false);
    _snack('اتحفظت في الإدخالات المنتظرة، وهتتزامن أول ما الشبكة ترجع');
    Navigator.of(context).pop(true);
  }

  Future<void> _pickDate() async {
    final DateTime now = _now;
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(now.year - 5),
      lastDate: DateTime(now.year + 1, 12, 31),
    );
    if (picked == null || !mounted) return;
    setState(() {
      _date = DateTime(picked.year, picked.month, picked.day);
      // المنتقي بيكتب التاريخ بصيغة القراية، زي أي تاريخ بيعرضه التطبيق.
      _dateController.text = formatDay(_date);
      _dateProblem = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final AppCategory category = categoryById(_categoryId);
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('إضافة حركة'),
          centerTitle: true,
        ),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          children: <Widget>[
            _typeSelector(context),
            OraSectionTitle('المبلغ'),
            OraCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  TextField(
                    key: const Key('ora-add-amount'),
                    controller: _amountController,
                    textDirection: TextDirection.ltr,
                    textAlign: TextAlign.center,
                    keyboardType: TextInputType.text,
                    style: moneyStyle(const TextStyle(
                      fontSize: 30,
                      fontWeight: FontWeight.w700,
                    )),
                    onChanged: (String value) => setState(
                        () => _expression = readAmountExpression(value)),
                    decoration: const InputDecoration(
                      hintText: '120+35',
                      border: InputBorder.none,
                      helperText: 'تقدر تكتب عملية حسابية زي 120+35',
                      helperMaxLines: 2,
                    ),
                  ),
                  _amountHelper(context),
                ],
              ),
            ),
            OraSectionTitle('الرسالة'),
            _pasteButton(context),
            if (_notes.isNotEmpty)
              for (final String note in _notes) OraReasonBox(note),
            OraSectionTitle('التفاصيل'),
            OraCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  TextField(
                    key: const Key('ora-add-title'),
                    controller: _titleController,
                    // الخط بيعدّي من ورا الكلمة لو الحقل مش مليان بلون الورقة،
                    // فالحقل بياخد لون الورقة نفسه والكلمة بتقطع الخط.
                    decoration: InputDecoration(
                      labelText: 'الجهة أو المتجر',
                      border: const OutlineInputBorder(gapPadding: 8),
                      filled: true,
                      fillColor: Theme.of(context).colorScheme.surfaceContainerLow,
                      helperText: 'لو سبتها فاضية، اسم التصنيف هو اللي بيتسجل',
                      helperMaxLines: 2,
                    ),
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<int?>(
                    // المفتاح بيتغيّر مع الحساب المختار عشان الورقة تعرض اللي
                    // اتاختار من الرسالة، مش قيمة أول بناء بس.
                    key: ValueKey<String>(
                        'ora-add-account-${_accountId ?? 'none'}'),
                    initialValue: _accountId,
                    isExpanded: true,
                    decoration: InputDecoration(
                      labelText: 'الحساب',
                      border: const OutlineInputBorder(gapPadding: 8),
                      filled: true,
                      fillColor: Theme.of(context).colorScheme.surfaceContainerLow,
                    ),
                    items: <DropdownMenuItem<int?>>[
                      const DropdownMenuItem<int?>(
                        value: null,
                        child: Text('بدون حساب'),
                      ),
                      for (final Map<String, dynamic> account in _accounts)
                        DropdownMenuItem<int?>(
                          value: account['id'] as int,
                          child: Text(
                            '${account['bank_name'] ?? ''} • ${account['last4'] ?? ''}',
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                    ],
                    onChanged: (int? value) => setState(() => _accountId = value),
                  ),
                  const SizedBox(height: 8),
                  ListTile(
                    key: const Key('ora-add-date'),
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(AppIcons.calendarDots),
                    title: const Text('التاريخ'),
                    subtitle: _dateProblem == null
                        ? null
                        : Text(
                            _dateProblem!,
                            style: TextStyle(
                                fontSize: 11.5,
                                color: Theme.of(context).colorScheme.error),
                          ),
                    // الخانة بتعرض «17 ديسمبر 2026» وبتاخد أرقامه برضه.
                    // الدوس على المنتقي في الأول بيفتح التقويم، والكتابة
                    // بتتفهم لما تبقى تاريخ كامل — من غير ما نغيّر اللي
                    // كتبه ولا نختار بدلًا عنه.
                    trailing: SizedBox(
                      width: 170,
                      child: TextField(
                        key: const Key('ora-add-date-field'),
                        controller: _dateController,
                        textAlign: TextAlign.end,
                        style: moneyStyle(const TextStyle(fontSize: 13)),
                        decoration: const InputDecoration(
                          isDense: true,
                          border: InputBorder.none,
                          hintText: 'يوم/شهر/سنة',
                        ),
                        onChanged: (String typed) {
                          final TypedDay parsed = parseTypedDay(typed);
                          setState(() {
                            if (parsed.isOk) {
                              _date = parsed.date!;
                              _dateProblem = null;
                            } else {
                              // اللي كتبه بيفضل زي ما هو، والرسالة بتقول
                              // ليه مش مقبول. مفيش إعادة تفسير في السر.
                              _dateProblem = parsed.problem;
                            }
                          });
                        },
                      ),
                    ),
                    onTap: _pickDate,
                  ),
                ],
              ),
            ),
            OraSectionTitle('التصنيف'),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: <Widget>[
                for (final AppCategory item in _categories)
                  ChoiceChip(
                    key: Key('ora-add-cat-${item.id}'),
                    avatar: Icon(item.icon, size: 16, color: item.color),
                    label: Text(item.label),
                    selected: item.id == _categoryId,
                    onSelected: (_) => setState(() => _categoryId = item.id),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            OraReasonBox(
              'الحركة اللي هتتسجل بتظهر في قايمة المعاملات بنفس شكل باقي الحركات، '
              'والحساب اللي تختاره رصيده بيتحرك معاها.',
            ),
          ],
        ),
        bottomNavigationBar: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
            child: SizedBox(
              height: 50,
              child: FilledButton.icon(
                key: const Key('ora-add-save'),
                onPressed: _saving ? null : _save,
                icon: _saving
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(AppIcons.checkCircle),
                label: Text(
                  _saving
                      ? 'بيتسجل...'
                      : 'احفظ الحركة في ${category.label}',
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _typeSelector(BuildContext context) {
    return Row(
      children: <Widget>[
        Expanded(
          child: ChoiceChip(
            key: const Key('ora-add-type-debit'),
            label: const Center(child: Text('مصروف')),
            selected: _type == 'debit',
            onSelected: (_) => _setType('debit'),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: ChoiceChip(
            key: const Key('ora-add-type-credit'),
            label: const Center(child: Text('دخل')),
            selected: _type == 'credit',
            onSelected: (_) => _setType('credit'),
          ),
        ),
      ],
    );
  }

  Widget _amountHelper(BuildContext context) {
    if (_expression.ok && _expression.isExpression) {
      return Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: <Widget>[
          MoneyText(
            '= ${formatMoney(_expression.value!)}',
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: AppColors.credit(context),
            ),
          ),
          const SizedBox(width: 8),
          TextButton(
            key: const Key('ora-add-apply'),
            onPressed: () => setState(() {
              _amountController.text = plainAmountText(_expression.value!);
              _expression = readAmountExpression(_amountController.text);
            }),
            child: const Text('استخدم الناتج'),
          ),
        ],
      );
    }
    if (!_expression.ok && _expression.reason != kAmountEmptyReason) {
      return OraReasonBox(
        _expression.reason!,
        tone: OraReasonTone.problem,
      );
    }
    return const SizedBox.shrink();
  }

  Widget _pasteButton(BuildContext context) {
    return OraCard(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      child: ListTile(
        key: const Key('ora-add-paste'),
        contentPadding: EdgeInsets.zero,
        leading: const Icon(AppIcons.envelopeSimple),
        title: const Text('الصق رسالة بنك'),
        subtitle: const Text('بنقراها ونقترح حركة — تراجعها قبل الحفظ'),
        trailing: const Icon(AppIcons.caretLeft),
        onTap: _openPasteSheet,
      ),
    );
  }
}

/// ورقة لصق الرسالة: النص فوق، والقراية تحت، والقرار للمستخدم.
class _PasteSheet extends StatefulWidget {
  const _PasteSheet();

  @override
  State<_PasteSheet> createState() => _PasteSheetState();
}

class _PasteSheetState extends State<_PasteSheet> {
  final TextEditingController _controller = TextEditingController();
  PastedReading? _reading;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _parse() {
    setState(() => _reading = readPastedBankMessage(_controller.text));
  }

  @override
  Widget build(BuildContext context) {
    final PastedReading? reading = _reading;
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.of(context).viewInsets.bottom + 16,
          top: 16,
          left: 16,
          right: 16,
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              const Text(
                'الصق رسالة البنك',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 4),
              Text(
                'أي رسالة من بنكك أو محفظتك. بنقراها بنفس المحلّل اللي بيقرا رسايل '
                'التطبيق، والقراية بتظهرلك قبل ما تتسجل.',
                style: TextStyle(
                  fontSize: 12,
                  height: 1.5,
                  color: AppColors.secondaryText(context),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                key: const Key('ora-paste-input'),
                controller: _controller,
                maxLines: 6,
                minLines: 3,
                decoration: InputDecoration(
                  labelText: 'نص الرسالة',
                  border: const OutlineInputBorder(gapPadding: 8),
                  filled: true,
                  fillColor: Theme.of(context).colorScheme.surfaceContainerLow,
                ),
              ),
              const SizedBox(height: 10),
              SizedBox(
                height: 44,
                child: OutlinedButton.icon(
                  key: const Key('ora-paste-read'),
                  onPressed: _parse,
                  icon: const Icon(AppIcons.sparkle, size: 18),
                  label: const Text('اقرا الرسالة'),
                ),
              ),
              if (reading != null) _readingBox(context, reading),
            ],
          ),
        ),
      ),
    );
  }

  Widget _readingBox(BuildContext context, PastedReading reading) {
    if (!reading.ok) {
      return OraReasonBox(
        reading.reason ?? kPastedNoMovementReason,
        tone: OraReasonTone.problem,
      );
    }
    final AppCategory category = categoryById(reading.categoryId);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        OraSectionTitle('اللي فهمناه'),
        OraCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              OraFactRow('المبلغ', formatMoney(reading.amount!)),
              OraFactRow(
                'النوع',
                reading.type == 'credit' ? 'دخل' : 'مصروف',
              ),
              OraFactRow('الجهة', reading.title ?? ''),
              OraFactRow('التصنيف', category.label),
              OraFactRow(
                'آخر أرقام الحساب',
                reading.accountTail ?? 'مش مكتوبة في الرسالة',
              ),
              if (reading.balance != null)
                OraFactRow('الرصيد بعد الحركة', formatMoney(reading.balance!)),
            ],
          ),
        ),
        for (final String note in reading.notes) OraReasonBox(note),
        const SizedBox(height: 12),
        SizedBox(
          height: 46,
          child: FilledButton(
            key: const Key('ora-paste-use'),
            onPressed: () => Navigator.of(context).pop(reading),
            child: const Text('استخدم القراية دي'),
          ),
        ),
      ],
    );
  }
}
