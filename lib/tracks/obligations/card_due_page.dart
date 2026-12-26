// شاشة البند ٢٨: كروت الائتمان بموعد سداد وتذكير.
//
// الكارت بيوري: المتاح من الحد، واللي على الكارت، وموعد السداد الجاي، والحد
// الأدنى. ويوم السداد ويوم الكشف والحد الأدنى بيتكتبوا من شيت التعديل.
//
// التذكير: الشاشة مابتقولش «اتظبط» غير لما النظام يقبل الجدولة فعلًا. لو
// الإذن مقفول أو الميعاد فات، بتقول إن التنبيه مش هيتنبه وليه — وده اللي
// البند بيطلبه.
import 'package:flutter/material.dart';

import '../../app_icons.dart';
import '../../digits.dart';
import '../../instalments.dart' show shortArabicDate;
import 'card_due.dart';
import 'reminders.dart';
import 'store.dart';
import 'ui.dart';

class CardDuePage extends StatefulWidget {
  const CardDuePage({
    super.key,
    required this.repository,
    this.now,
    this.scheduler,
  });

  final ObligationsRepository repository;
  final DateTime? now;

  /// بيدخل من الاختبار كنسخة مزيفة. في التطبيق بياخد التنفيذ الحقيقي.
  final ObligationReminderScheduler? scheduler;

  @override
  State<CardDuePage> createState() => _CardDuePageState();
}

class _CardDuePageState extends State<CardDuePage> {
  bool _loading = true;
  List<CardTerms> _cards = <CardTerms>[];

  /// حالة التنبيه بعد محاولة حقيقية في الجلسة دي (مفتاحها رقم الحساب).
  final Map<int, CardReminderStatus> _statuses = <int, CardReminderStatus>{};

  DateTime get _now => widget.now ?? DateTime.now();

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final List<CardTerms> cards = await widget.repository.loadCards();
    if (!mounted) return;
    setState(() {
      _cards = cards;
      _loading = false;
    });
  }

  Future<void> _edit(CardTerms card) async {
    final CardTerms? updated = await showOraSheet<CardTerms>(
      context,
      builder: (BuildContext sheetContext) => _CardTermsSheet(card: card),
    );
    if (updated == null) return;
    await widget.repository.saveCardTerms(
      accountId: updated.accountId,
      dueDay: updated.dueDay,
      statementDay: updated.statementDay,
      minimumDue: updated.minimumDue,
      reminderDaysBefore: updated.reminderDaysBefore,
      reminderEnabled: updated.reminderEnabled,
    );
    final CardReminderStatus status = await applyCardReminder(
      terms: updated,
      now: _now,
      scheduler: widget.scheduler,
    );
    if (!mounted) return;
    setState(() => _statuses[updated.accountId] = status);
    await _load();
    _snack(status.text);
  }

  Future<void> _applyReminder(CardTerms card) async {
    final CardReminderStatus status = await applyCardReminder(
      terms: card,
      now: _now,
      scheduler: widget.scheduler,
    );
    if (!mounted) return;
    setState(() => _statuses[card.accountId] = status);
    _snack(status.text);
  }

  void _snack(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  @override
  Widget build(BuildContext context) {
    final ColorScheme colors = Theme.of(context).colorScheme;
    return OraScreen(
      title: 'مواعيد سداد الكروت',
      child: _loading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(14, 14, 14, 28),
                children: <Widget>[
                  const OraNote(
                    'المتاح = الحد الائتماني − اللي على الكارت. الحد الأدنى '
                    'بتكتبه انت من البنك، والتطبيق مابيخترعش نسبة.',
                  ),
                  const SizedBox(height: 14),
                  if (_cards.isEmpty)
                    const OraEmptyState(
                      icon: AppIcons.creditCard,
                      title: 'مفيش كروت ائتمان',
                      subtitle:
                          'ضيف كارت ائتمان من الحسابات، وبعدها تقدر '
                          'تسجّل موعد السداد والحد الأدنى والتذكير هنا.',
                    )
                  else ...<Widget>[
                    const OraSectionTitle('الكروت'),
                    for (final CardTerms card in _cards) ...<Widget>[
                      _cardCard(card, colors),
                      const SizedBox(height: 8),
                    ],
                  ],
                ],
              ),
            ),
    );
  }

  Widget _cardCard(CardTerms card, ColorScheme colors) {
    final DateTime? due = nextDueDate(card.dueDay, _now);
    final CardReminderStatus planned = cardReminderStatus(
      terms: card,
      now: _now,
    );
    final CardReminderStatus? actual = _statuses[card.accountId];
    final String reminderText =
        actual?.text ??
        (planned.state == CardReminderState.scheduled
            ? 'التنبيه مش متظبط دلوقتي — دوس «ظبّط التنبيه» وهيتظبط قبل الموعد.'
            : planned.text);
    final bool willFire = actual?.willFire ?? false;
    return OraCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Container(
                width: 40,
                height: 40,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: colors.primary.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  AppIcons.creditCard,
                  size: 20,
                  color: colors.primary,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      card.cardName.isEmpty ? 'كارت ائتمان' : card.cardName,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      card.last4.isEmpty ? '' : '•••• ${card.last4}',
                      style: TextStyle(
                        fontSize: 11,
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                key: Key('card-edit-${card.accountId}'),
                onPressed: () => _edit(card),
                icon: const Icon(AppIcons.gearSix, size: 18),
                tooltip: 'تعديل موعد السداد',
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: <Widget>[
              Expanded(
                child: _fact(
                  'المتاح',
                  card.availableLimit == null ? 'محتاج الحد الائتماني' : null,
                  value: card.availableLimit,
                  color: colors.primary,
                ),
              ),
              Expanded(
                child: _fact(
                  'على الكارت',
                  null,
                  value: card.used,
                  color: colors.onSurface,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: <Widget>[
              Expanded(
                child: _textFact(
                  'موعد السداد',
                  due == null
                      ? 'مش متسجل'
                      : '${shortArabicDate(due)} · ${dueLabel(card.dueDay, _now)}',
                  warn:
                      due != null &&
                      (daysUntilDue(card.dueDay, _now) ?? 99) <= 3,
                ),
              ),
              Expanded(
                child: _textFact(
                  'الحد الأدنى',
                  card.minimumDue == null ? 'مش محدد' : '',
                  value: card.minimumDue,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Icon(
                willFire ? AppIcons.bellRinging : AppIcons.warning,
                size: 14,
                color: willFire ? colors.primary : colors.error,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  reminderText,
                  key: Key('card-reminder-${card.accountId}'),
                  style: TextStyle(
                    fontSize: 11.5,
                    height: 1.5,
                    color: willFire ? colors.onSurfaceVariant : colors.error,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextButton.icon(
              key: Key('card-remind-${card.accountId}'),
              onPressed: () => _applyReminder(card),
              icon: const Icon(AppIcons.bellRinging, size: 16),
              label: const Text('ظبّط التنبيه'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _fact(
    String label,
    String? text, {
    double? value,
    required Color color,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          label,
          style: TextStyle(
            fontSize: 11,
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 2),
        if (value != null)
          OraMoney(value, size: 15, color: color)
        else
          Text(text ?? '', style: TextStyle(fontSize: 13, color: color)),
      ],
    );
  }

  Widget _textFact(
    String label,
    String text, {
    double? value,
    bool warn = false,
  }) {
    final ColorScheme colors = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          label,
          style: TextStyle(fontSize: 11, color: colors.onSurfaceVariant),
        ),
        const SizedBox(height: 2),
        if (value != null)
          OraMoney(value, size: 13)
        else
          Text(
            text,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: warn ? colors.error : colors.onSurface,
            ),
          ),
      ],
    );
  }
}

/// شيت تعديل شروط الكارت.
class _CardTermsSheet extends StatefulWidget {
  const _CardTermsSheet({required this.card});

  final CardTerms card;

  @override
  State<_CardTermsSheet> createState() => _CardTermsSheetState();
}

class _CardTermsSheetState extends State<_CardTermsSheet> {
  late final TextEditingController _dueDay = TextEditingController(
    text: widget.card.dueDay?.toString() ?? '',
  );
  late final TextEditingController _statementDay = TextEditingController(
    text: widget.card.statementDay?.toString() ?? '',
  );
  late final TextEditingController _minimum = TextEditingController(
    text: widget.card.minimumDue == null
        ? ''
        : widget.card.minimumDue!.toStringAsFixed(2),
  );
  late int _daysBefore = widget.card.reminderDaysBefore;
  late bool _enabled = widget.card.reminderEnabled;
  String? _error;

  @override
  void dispose() {
    _dueDay.dispose();
    _statementDay.dispose();
    _minimum.dispose();
    super.dispose();
  }

  int? _parseDay(TextEditingController controller) {
    final String raw = normalizeDigits(controller.text).trim();
    if (raw.isEmpty) return null;
    final int? value = int.tryParse(raw);
    if (value == null || value < 1 || value > 31) return null;
    return value;
  }

  void _save() {
    final String dueRaw = normalizeDigits(_dueDay.text).trim();
    final int? due = _parseDay(_dueDay);
    if (dueRaw.isNotEmpty && due == null) {
      setState(() => _error = 'يوم السداد لازم يكون رقم من 1 لـ 31.');
      return;
    }
    final String statementRaw = normalizeDigits(_statementDay.text).trim();
    final int? statement = _parseDay(_statementDay);
    if (statementRaw.isNotEmpty && statement == null) {
      setState(() => _error = 'يوم الكشف لازم يكون رقم من 1 لـ 31.');
      return;
    }
    final String minimumRaw = normalizeDigits(_minimum.text).trim();
    double? minimum;
    if (minimumRaw.isNotEmpty) {
      minimum = double.tryParse(minimumRaw);
      if (minimum == null || minimum < 0) {
        setState(() => _error = 'الحد الأدنى لازم يكون رقم موجب.');
        return;
      }
    }
    Navigator.of(context).pop(
      widget.card.copyWith(
        dueDay: due,
        statementDay: statement,
        minimumDue: minimum,
        reminderDaysBefore: _daysBefore,
        reminderEnabled: _enabled,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final ColorScheme colors = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              widget.card.cardName.isEmpty
                  ? 'كارت ائتمان'
                  : widget.card.cardName,
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 12),
            OraField(
              controller: _dueDay,
              label: 'يوم السداد في الشهر',
              keyboardType: TextInputType.number,
              hint: 'من 1 لـ 31',
            ),
            OraField(
              controller: _statementDay,
              label: 'يوم كشف الحساب',
              keyboardType: TextInputType.number,
              hint: 'من 1 لـ 31',
            ),
            OraField(
              controller: _minimum,
              label: 'الحد الأدنى للسداد',
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              hint: 'المبلغ اللي البنك بيطلبه',
              prefix: 'ج.م ',
            ),
            const SizedBox(height: 4),
            Row(
              children: <Widget>[
                const Expanded(
                  child: Text(
                    'التذكير قبل الموعد بـ',
                    style: TextStyle(fontSize: 13),
                  ),
                ),
                DropdownButton<int>(
                  value: _daysBefore,
                  onChanged: (int? value) =>
                      setState(() => _daysBefore = value ?? _daysBefore),
                  items: <DropdownMenuItem<int>>[
                    for (final int days in kCardReminderDaysOptions)
                      DropdownMenuItem<int>(
                        value: days,
                        child: Text('$days يوم'),
                      ),
                  ],
                ),
              ],
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              value: _enabled,
              onChanged: (bool value) => setState(() => _enabled = value),
              title: const Text('تذكير قبل موعد السداد'),
            ),
            if (_error != null) ...<Widget>[
              Text(
                _error!,
                style: TextStyle(color: colors.error, fontSize: 12),
              ),
              const SizedBox(height: 8),
            ],
            OraPrimaryButton(label: 'احفظ', onPressed: _save),
          ],
        ),
      ),
    );
  }
}
