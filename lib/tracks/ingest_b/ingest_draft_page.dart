/// تأكيد مدخل واحد قبل ما يبقى معاملة.
///
/// الشاشة دي هي الحاجز: التحليل بيملأ الخانات، والمستخدم بيشوفها ويعدّلها،
/// ومفيش صف بيتحفظ كحقيقة غير لما هو يدوس «سجّل المعاملة». التحليل اللي مش
/// واثق بيقول كده بصراحة، وبيبقى «حفظ في المراجعة» هو الطريق الطبيعي.
library;

import 'package:flutter/material.dart';
import 'package:smart_bank_tracker_egypt/main.dart' show parseMoneyInput;

import '../../app_colors.dart';
import '../../app_icons.dart';
import '../../categories.dart';
import '../../message_text.dart';
import '../../money_format.dart';
import 'draft.dart';
import 'ingest_store.dart';

/// التاريخ بصيغة يوم/شهر/سنة بأرقام لاتينية.
String arabicDateText(DateTime date) {
  String two(int value) => value.toString().padLeft(2, '0');
  return '${two(date.day)}/${two(date.month)}/${date.year}';
}

class IngestDraftPage extends StatefulWidget {
  const IngestDraftPage({
    super.key,
    required this.draft,
    required this.sink,
    this.capturedAt,
  });

  final IngestDraft draft;
  final IngestSink sink;

  /// وقت المدخل نفسه (وقت التسجيل أو التصوير)، مش وقت الحفظ.
  final DateTime? capturedAt;

  @override
  State<IngestDraftPage> createState() => _IngestDraftPageState();
}

class _IngestDraftPageState extends State<IngestDraftPage> {
  late final TextEditingController _amount = TextEditingController(
    text: widget.draft.amount == null
        ? ''
        : formatMoney(widget.draft.amount!, withCurrency: false),
  );
  late final TextEditingController _title = TextEditingController(
    text: widget.draft.title ?? '',
  );
  late String _type = widget.draft.type;
  late String _categoryId =
      widget.draft.categoryId ?? _firstCategoryId(widget.draft.type);
  late DateTime _date = widget.draft.date ?? DateTime.now();
  List<Map<String, dynamic>> _accounts = const <Map<String, dynamic>>[];
  int? _accountId;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _loadAccounts();
  }

  Future<void> _loadAccounts() async {
    try {
      final List<Map<String, dynamic>> accounts = await widget.sink.accounts();
      if (!mounted) return;
      setState(() => _accounts = accounts);
    } catch (_) {
      // القراءة فشلت: المستخدم يقدر يسجّل من غير حساب، والمعاملة بتظهر في
      // «معاملات من غير حساب» زي أي معاملة تانية مربوطة بحساب.
    }
  }

  @override
  void dispose() {
    _amount.dispose();
    _title.dispose();
    super.dispose();
  }

  /// تصنيفات النوع الحالي بمعرّفات فريدة: السجل فيه «أخرى» مرتين (مصروف
  /// ودخل)، والقايمة المكررة بتوقع المنتقي.
  List<AppCategory> _categories() {
    final CategoryKind kind = _type == 'credit'
        ? CategoryKind.income
        : CategoryKind.expense;
    final List<AppCategory> out = <AppCategory>[];
    final Set<String> seen = <String>{};
    for (final AppCategory category in kAllCategories) {
      if (category.kind != kind) continue;
      if (!seen.add(category.id)) continue;
      out.add(category);
    }
    return out;
  }

  String _firstCategoryId(String type) {
    final CategoryKind kind = type == 'credit'
        ? CategoryKind.income
        : CategoryKind.expense;
    for (final AppCategory category in kAllCategories) {
      if (category.kind == kind) return category.id;
    }
    return 'other';
  }

  double? get _amountValue => parseMoneyInput(_amount.text);

  bool get _canSave {
    final double? amount = _amountValue;
    return amount != null && amount > 0 && _title.text.trim().isNotEmpty;
  }

  /// المسودة اللي المستخدم أكدها بعد تعديله.
  IngestDraft get _edited => IngestDraft(
    source: widget.draft.source,
    rawText: widget.draft.rawText,
    amount: _amountValue,
    title: _title.text.trim(),
    categoryId: _categoryId,
    date: _date,
    type: _type,
    confidence: widget.draft.confidence,
  );

  void _notify(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _save() async {
    if (_busy || !_canSave) return;
    setState(() => _busy = true);
    final DateTime capturedAt = widget.capturedAt ?? DateTime.now();
    int? reviewId;
    try {
      // صف المراجعة بيتكتب الأول: لو التسجيل وقف في النص، المدخل يفضل
      // مستني في القايمة ومش بيضيع.
      reviewId = await widget.sink.queuePending(
        source: widget.draft.source,
        body: widget.draft.rawText,
        at: capturedAt,
      );
      await widget.sink.saveConfirmed(
        reviewId: reviewId,
        draft: _edited,
        accountId: _accountId,
      );
      if (!mounted) return;
      _notify('اتسجلت.');
      Navigator.of(context).pop(true);
    } catch (_) {
      if (!mounted) return;
      _notify(
        reviewId == null
            ? 'ما قدرناش نحفظ المدخل. جرّب تاني.'
            : 'ما اتسجلتش. المدخل اتحفظ في قايمة المراجعة.',
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _queueOnly() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await widget.sink.queuePending(
        source: widget.draft.source,
        body: widget.draft.rawText,
        at: widget.capturedAt ?? DateTime.now(),
      );
      if (!mounted) return;
      _notify('اتحفظ في قايمة المراجعة.');
      Navigator.of(context).pop(true);
    } catch (_) {
      if (mounted) _notify('ما قدرناش نحفظ المدخل. جرّب تاني.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _pickDate() async {
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (picked == null) return;
    setState(() => _date = picked);
  }

  String _accountLabel(Map<String, dynamic> account) {
    final String kind = switch (account['account_type']) {
      'credit_card' => 'بطاقة ائتمان',
      'debit_card' => 'بطاقة خصم',
      'wallet' => 'محفظة',
      _ => 'حساب بنكي',
    };
    return '${account['bank_name']} • ${account['last4']} ($kind)';
  }

  @override
  Widget build(BuildContext context) {
    final bool unsure = !widget.draft.ready;
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        appBar: AppBar(title: const Text('تأكيد المدخل')),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
          children: <Widget>[
            Row(
              children: <Widget>[
                Icon(
                  AppIcons.checkCircle,
                  size: 18,
                  color: AppColors.secondaryText(context),
                ),
                const SizedBox(width: 6),
                Text(
                  widget.draft.source.arabicLabel,
                  style: TextStyle(
                    fontSize: 12,
                    color: AppColors.secondaryText(context),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Theme.of(context).brightness == Brightness.dark
                    ? const Color(0xFF0B1315)
                    : const Color(0xFFF1F5F9),
                borderRadius: BorderRadius.circular(14),
              ),
              child: MessageBodyText(
                widget.draft.rawText,
                key: const Key('ora-ingest-b-raw-text'),
                selectable: true,
                style: const TextStyle(fontSize: 12.5, height: 1.6),
              ),
            ),
            if (unsure) ...<Widget>[
              const SizedBox(height: 12),
              Container(
                key: const Key('ora-ingest-b-unsure'),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.errorContainer,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      'التحليل مش واثق في المدخل ده',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: Theme.of(context).colorScheme.onErrorContainer,
                      ),
                    ),
                    const SizedBox(height: 4),
                    for (final String problem in widget.draft.problems)
                      Text(
                        '• $problem',
                        style: TextStyle(
                          fontSize: 12,
                          color: Theme.of(context).colorScheme.onErrorContainer,
                        ),
                      ),
                    const SizedBox(height: 4),
                    Text(
                      'راجعه قبل ما تسجّله، أو سيبه في المراجعة.',
                      style: TextStyle(
                        fontSize: 11.5,
                        color: Theme.of(context).colorScheme.onErrorContainer,
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 16),
            TextField(
              key: const Key('ora-ingest-b-amount'),
              controller: _amount,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: const InputDecoration(
                labelText: 'المبلغ',
                suffixText: 'ج.م',
              ),
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: 12),
            TextField(
              key: const Key('ora-ingest-b-title'),
              controller: _title,
              decoration: const InputDecoration(labelText: 'على إيه'),
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: 12),
            Row(
              children: <Widget>[
                ChoiceChip(
                  key: const Key('ora-ingest-b-type-debit'),
                  label: const Text('مصروف'),
                  selected: _type != 'credit',
                  onSelected: (_) => setState(() {
                    _type = 'debit';
                    _categoryId = _firstCategoryId(_type);
                  }),
                ),
                const SizedBox(width: 8),
                ChoiceChip(
                  key: const Key('ora-ingest-b-type-credit'),
                  label: const Text('دخل'),
                  selected: _type == 'credit',
                  onSelected: (_) => setState(() {
                    _type = 'credit';
                    _categoryId = _firstCategoryId(_type);
                  }),
                ),
              ],
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              key: const Key('ora-ingest-b-category'),
              isExpanded: true,
              initialValue: _categoryId,
              icon: const Icon(AppIcons.caretDown),
              decoration: const InputDecoration(labelText: 'التصنيف'),
              items: <DropdownMenuItem<String>>[
                for (final AppCategory category in _categories())
                  DropdownMenuItem<String>(
                    value: category.id,
                    child: Text(category.label),
                  ),
              ],
              onChanged: (String? value) {
                if (value == null) return;
                setState(() => _categoryId = value);
              },
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<int?>(
              key: const Key('ora-ingest-b-account'),
              isExpanded: true,
              initialValue: _accountId,
              icon: const Icon(AppIcons.caretDown),
              decoration: const InputDecoration(labelText: 'الحساب'),
              items: <DropdownMenuItem<int?>>[
                const DropdownMenuItem<int?>(
                  value: null,
                  child: Text('من غير حساب'),
                ),
                for (final Map<String, dynamic> account in _accounts)
                  DropdownMenuItem<int?>(
                    value: account['id'] as int,
                    child: Text(
                      _accountLabel(account),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
              ],
              onChanged: (int? value) => setState(() => _accountId = value),
            ),
            const SizedBox(height: 4),
            ListTile(
              key: const Key('ora-ingest-b-date'),
              contentPadding: EdgeInsets.zero,
              leading: const Icon(AppIcons.calendarDots, size: 20),
              title: const Text('التاريخ'),
              subtitle: Text(
                arabicDateText(_date),
                textDirection: TextDirection.ltr,
              ),
              trailing: const Text('تغيير'),
              onTap: _pickDate,
            ),
            const SizedBox(height: 12),
            FilledButton(
              key: const Key('ora-ingest-b-save'),
              onPressed: _busy || !_canSave ? null : _save,
              child: const Text('سجّل المعاملة'),
            ),
            const SizedBox(height: 8),
            OutlinedButton(
              key: const Key('ora-ingest-b-queue'),
              onPressed: _busy ? null : _queueOnly,
              child: const Text('حفظ في المراجعة'),
            ),
          ],
        ),
      ),
    );
  }
}
