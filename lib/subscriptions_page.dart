// صفحة الاشتراكات: اقتراحات من السجل، وتثبيت أو رفض. مفيش اشتراك بيتعمل
// لوحده، ومفيش معاملة بتتغيّر.
//
// وبعد التثبيت، الصفحة دي هي مكان الاشتراك: تاريخ الخصم الجاي، والخصم اللي
// اتطابق معاه من رسايل البنك، وتنبيه قبل التجديد.
//
// الخصم المتطابق بيبان بس كدليل على إن الاشتراك شغّال — مش بيتحسب تاني في أي
// رقم. إجمالي الاشتراكات الشهري لسه جاي من مبلغ الاشتراك نفسه (زي شاشة
// «الاشتراكات والأقساط»)، فمفيش رقم بيتحسب مرتين.
import 'package:flutter/material.dart';

import 'app_colors.dart';
import 'instalments.dart' show shortArabicDate;
import 'money_format.dart';
import 'renewal_notifications.dart' show ReminderToggleResult;
import 'renewal_reminders.dart';
import 'subscriptions.dart';

class SubscriptionsPage extends StatefulWidget {
  const SubscriptionsPage({
    super.key,
    required this.suggestions,
    required this.saved,
    required this.onConfirm,
    required this.onDismiss,
    required this.onRemoveSaved,
    this.lastCharges = const <int, Map<String, dynamic>>{},
    this.onUnlinkCharge,
    this.onSetReminder,
    this.onSetReminderDays,
    this.onOpenNotificationSettings,
    this.now,
  });

  final List<SubscriptionSuggestion> suggestions;
  final List<Map<String, dynamic>> saved;

  /// آخر خصم متطابق لكل اشتراك، بمفتاح رقم الاشتراك.
  final Map<int, Map<String, dynamic>> lastCharges;
  final Future<void> Function(SubscriptionSuggestion) onConfirm;
  final Future<void> Function(String merchantKey) onDismiss;
  final Future<void> Function(int id) onRemoveSaved;

  /// بيرجع صف الاشتراك بعد ما «الجاي» بيتحسب من جديد، أو `null`.
  final Future<Map<String, dynamic>?> Function(
    int subscriptionId,
    int chargeId,
  )?
  onUnlinkCharge;

  final Future<ReminderToggleResult> Function(int id, bool enabled)?
  onSetReminder;
  final Future<void> Function(int id, int days)? onSetReminderDays;
  final Future<void> Function()? onOpenNotificationSettings;

  /// الوقت الحالي، بيتحدد في الاختبار.
  final DateTime? now;

  @override
  State<SubscriptionsPage> createState() => _SubscriptionsPageState();
}

class _SubscriptionsPageState extends State<SubscriptionsPage> {
  late List<SubscriptionSuggestion> _suggestions =
      List<SubscriptionSuggestion>.of(widget.suggestions);
  late List<Map<String, dynamic>> _saved = List<Map<String, dynamic>>.of(
    widget.saved,
  );
  late Map<int, Map<String, dynamic>> _charges =
      Map<int, Map<String, dynamic>>.of(widget.lastCharges);

  DateTime get _now => widget.now ?? DateTime.now();

  String _date(DateTime d) =>
      '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';

  String _amount(num? value) =>
      formatMoney((value ?? 0).toDouble(), withCurrency: false);

  void _snack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  void _replaceSaved(int id, Map<String, Object?> values) {
    setState(() {
      _saved = <Map<String, dynamic>>[
        for (final Map<String, dynamic> row in _saved)
          if (row['id'] == id) <String, dynamic>{...row, ...values} else row,
      ];
    });
  }

  bool _reminderOn(Map<String, dynamic> row) {
    final Object? column = row['reminder_enabled'];
    return column != null && (column as num).toInt() != 0;
  }

  /// «قبل يوم / يومين / ٣ أيام / ٧ أيام».
  String _daysLabel(int days) {
    if (days == 1) return 'يوم';
    if (days == 2) return 'يومين';
    return '$days أيام';
  }

  Future<void> _toggleReminder(Map<String, dynamic> row, bool value) async {
    final Future<ReminderToggleResult> Function(int, bool)? setter =
        widget.onSetReminder;
    if (setter == null) return;
    final int id = (row['id'] as num).toInt();
    final ReminderToggleResult result = await setter(id, value);
    if (!mounted) return;
    if (result == ReminderToggleResult.granted) {
      _replaceSaved(id, <String, Object?>{'reminder_enabled': 1});
    } else if (result == ReminderToggleResult.grantedNothingToSchedule) {
      _replaceSaved(id, <String, Object?>{'reminder_enabled': 1});
      _snack(
        'التذكير اتفعّل، بس مفيش خصم جاي متسجل، فمفيش تنبيه هيتظبط دلوقتي.',
      );
    } else if (result == ReminderToggleResult.disabled) {
      _replaceSaved(id, <String, Object?>{'reminder_enabled': 0});
    } else if (result == ReminderToggleResult.denied) {
      _snack(
        'التنبيهات مقفولة للتطبيق، فمفيش تذكير هيوصل. تقدر تفتحها من إعدادات النظام.',
      );
    } else if (result == ReminderToggleResult.permanentlyDenied) {
      await _explainPermanentlyDenied();
    } else {
      _snack(
        'تعذّر ضبط التذكير. جرّب تاني، ولو المشكلة استمرت اقفل التطبيق وافتحه.',
      );
    }
  }

  Future<void> _explainPermanentlyDenied() async {
    final bool? open = await showDialog<bool>(
      context: context,
      builder: (BuildContext ctx) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          title: const Text('الإشعارات مقفولة'),
          content: const Text(
            'أندرويد مش هيسألك تاني. عشان التذكير يوصل، افتح إعدادات التطبيق '
            'وفعّل «الإشعارات».',
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('بعدين'),
            ),
            TextButton(
              key: const Key('subs-open-settings'),
              onPressed: () => Navigator.of(ctx).pop(true),
              child: const Text('افتح الإعدادات'),
            ),
          ],
        ),
      ),
    );
    if (open == true) await widget.onOpenNotificationSettings?.call();
  }

  Future<void> _unlink(Map<String, dynamic> row) async {
    final int subscriptionId = (row['id'] as num).toInt();
    final Map<String, dynamic>? charge = _charges[subscriptionId];
    if (charge == null) return;
    final int chargeId = (charge['id'] as num).toInt();
    final Map<String, dynamic>? fresh = await widget.onUnlinkCharge?.call(
      subscriptionId,
      chargeId,
    );
    if (!mounted) return;
    setState(() {
      _charges = <int, Map<String, dynamic>>{..._charges}
        ..remove(subscriptionId);
      if (fresh != null) {
        _saved = <Map<String, dynamic>>[
          for (final Map<String, dynamic> r in _saved)
            if (r['id'] == subscriptionId) fresh else r,
        ];
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final TextStyle secondary = TextStyle(
      fontSize: 11,
      color: AppColors.secondaryText(context),
    );
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        appBar: AppBar(title: const Text('الاشتراكات')),
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: <Widget>[
            Text(
              'مثبتة',
              style: TextStyle(
                fontWeight: FontWeight.bold,
                color: AppColors.secondaryText(context),
              ),
            ),
            const SizedBox(height: 8),
            if (_saved.isEmpty)
              Text(
                'مفيش اشتراكات مثبتة.',
                key: const Key('subs-none-saved'),
                style: TextStyle(
                  fontSize: 12,
                  color: AppColors.secondaryText(context),
                ),
              ),
            for (final Map<String, dynamic> row in _saved)
              _savedCard(row, secondary),
            const SizedBox(height: 18),
            Text(
              'اقتراحات من رسايلك',
              style: TextStyle(
                fontWeight: FontWeight.bold,
                color: AppColors.secondaryText(context),
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'الاقتراح بيظهر لما يكون فيه $kSubscriptionMinOccurrences خصومات على الأقل لنفس المتجر، '
              'بفواصل شهرية، وبمبلغ ثابت تقريبًا. مفيش اشتراك بيتعمل من غير موافقتك.',
              key: const Key('subs-rule'),
              style: TextStyle(
                fontSize: 11,
                color: AppColors.secondaryText(context),
              ),
            ),
            const SizedBox(height: 8),
            if (_suggestions.isEmpty)
              Text(
                'مفيش اقتراحات دلوقتي.',
                key: const Key('subs-none-suggested'),
                style: TextStyle(
                  fontSize: 12,
                  color: AppColors.secondaryText(context),
                ),
              ),
            for (final SubscriptionSuggestion suggestion in _suggestions)
              _suggestionCard(suggestion, secondary),
          ],
        ),
      ),
    );
  }

  Widget _savedCard(Map<String, dynamic> row, TextStyle secondary) {
    final int id = (row['id'] as num).toInt();
    final Map<String, dynamic>? charge = _charges[id];
    final DateTime? due = DateTime.tryParse('${row['next_due_at'] ?? ''}');
    final bool overdue =
        due != null && due.isBefore(DateTime(_now.year, _now.month, _now.day));
    final bool amountChanged =
        charge != null && '${charge['status']}' == 'amount_changed';
    // لون التحذير بيتغيّر مع الثيم: الخلفية الفاتحة على الثيم الغامق بتبقى
    // لوحة ساطعة في نص الشاشة.
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final Color warnBackground = isDark
        ? const Color(0xFF3B2F12)
        : const Color(0xFFFEF3C7);
    final Color warnText = isDark
        ? const Color(0xFFFCD34D)
        : const Color(0xFF92400E);
    final bool reminderOn = _reminderOn(row);
    final int days = reminderDaysOf(row);
    final bool hasUpcoming =
        reminderTimeFor(dueAt: due, daysBefore: days, now: _now) != null;

    return Container(
      key: Key('subs-card-$id'),
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      '${row['label']}',
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    Text(
                      '${_amount(row['amount'] as num?)} ج.م كل ${row['cadence_days']} يوم',
                      style: secondary,
                    ),
                  ],
                ),
              ),
              IconButton(
                key: Key('subs-remove-$id'),
                tooltip: 'شيل',
                icon: const Icon(Icons.delete_outline, size: 18),
                onPressed: () async {
                  await widget.onRemoveSaved(id);
                  setState(
                    () => _saved = <Map<String, dynamic>>[
                      for (final Map<String, dynamic> r in _saved)
                        if (r['id'] != id) r,
                    ],
                  );
                },
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            due == null
                ? 'مفيش تاريخ خصم جاي متسجل.'
                : overdue
                ? 'الخصم كان متوقع ${shortArabicDate(due)} — مفيش رسالة وصلت.'
                : 'الخصم الجاي ${shortArabicDate(due)}.',
            key: Key('subs-next-due-$id'),
            style: TextStyle(
              fontSize: 11,
              color: overdue
                  ? const Color(0xFFB45309)
                  : AppColors.secondaryText(context),
            ),
          ),
          const SizedBox(height: 2),
          if (charge == null)
            Text(
              'مفيش خصم متطابق في السجل لسه.',
              key: Key('subs-charge-none-$id'),
              style: secondary,
            )
          else
            Text(
              'آخر خصم اتطابق: ${shortArabicDate(DateTime.tryParse('${charge['charged_at']}') ?? _now)} '
              '· ${_amount(charge['amount'] as num?)} ج.م',
              key: Key('subs-charge-$id'),
              style: secondary,
            ),
          if (amountChanged) ...<Widget>[
            const SizedBox(height: 6),
            Container(
              key: Key('subs-charge-changed-$id'),
              padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
              decoration: BoxDecoration(
                color: warnBackground,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                children: <Widget>[
                  Icon(Icons.error_outline, size: 16, color: warnText),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'المبلغ اتغيّر: المثبّت ${_amount(charge['expected_amount'] as num?)} ج.م، '
                      'والخصم كان ${_amount(charge['amount'] as num?)} ج.م.',
                      style: TextStyle(fontSize: 11, color: warnText),
                    ),
                  ),
                  TextButton(
                    key: Key('subs-unlink-$id'),
                    onPressed: widget.onUnlinkCharge == null
                        ? null
                        : () => _unlink(row),
                    child: Text(
                      'مش خصم الاشتراك',
                      style: TextStyle(fontSize: 11, color: warnText),
                    ),
                  ),
                ],
              ),
            ),
          ],
          const Divider(height: 18),
          Row(
            children: <Widget>[
              Icon(
                Icons.notifications_none,
                size: 16,
                color: AppColors.secondaryText(context),
              ),
              const SizedBox(width: 6),
              const Expanded(
                child: Text(
                  'ذكّرني قبل التجديد',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                ),
              ),
              if (reminderOn)
                DropdownButton<int>(
                  key: Key('subs-reminder-days-$id'),
                  value: days,
                  underline: const SizedBox.shrink(),
                  isDense: true,
                  // الستايل هنا بيحل محل ستايل الثيم، فلو مافيهوش الخط
                  // العربي بيرجع لخط النظام.
                  style:
                      (Theme.of(context).textTheme.bodyMedium ??
                              const TextStyle())
                          .copyWith(
                            fontSize: 11,
                            color: AppColors.secondaryText(context),
                          ),
                  items: <DropdownMenuItem<int>>[
                    for (final int option in kReminderDaysOptions)
                      DropdownMenuItem<int>(
                        value: option,
                        child: Text('قبل ${_daysLabel(option)}'),
                      ),
                  ],
                  onChanged: (int? value) async {
                    if (value == null) return;
                    _replaceSaved(id, <String, Object?>{
                      'reminder_days_before': value,
                    });
                    await widget.onSetReminderDays?.call(id, value);
                  },
                ),
              Switch(
                key: Key('subs-reminder-$id'),
                value: reminderOn,
                onChanged: widget.onSetReminder == null
                    ? null
                    : (bool value) => _toggleReminder(row, value),
              ),
            ],
          ),
          if (reminderOn && !hasUpcoming)
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Text(
                'مفيش تنبيه متظبط: تاريخ الخصم الجاي قريب أو مش مسجل.',
                key: Key('subs-reminder-idle-$id'),
                style: secondary,
              ),
            ),
        ],
      ),
    );
  }

  Widget _suggestionCard(
    SubscriptionSuggestion suggestion,
    TextStyle secondary,
  ) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  suggestion.label,
                  key: Key('subs-suggest-${suggestion.merchantKey}'),
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              Text(
                '${formatMoney(suggestion.amount, withCurrency: false)} ج.م',
                textDirection: TextDirection.ltr,
                style: const TextStyle(fontSize: 13),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            '${suggestion.occurrences} خصومات · آخرها ${_date(suggestion.lastChargedAt)} · المتوقع ${_date(suggestion.nextExpectedAt)}',
            style: secondary,
          ),
          Row(
            children: <Widget>[
              TextButton(
                key: Key('subs-confirm-${suggestion.merchantKey}'),
                onPressed: () async {
                  await widget.onConfirm(suggestion);
                  setState(
                    () => _suggestions = <SubscriptionSuggestion>[
                      for (final SubscriptionSuggestion s in _suggestions)
                        if (s.merchantKey != suggestion.merchantKey) s,
                    ],
                  );
                },
                child: const Text('ثبّت الاشتراك'),
              ),
              TextButton(
                key: Key('subs-dismiss-${suggestion.merchantKey}'),
                onPressed: () async {
                  await widget.onDismiss(suggestion.merchantKey);
                  setState(
                    () => _suggestions = <SubscriptionSuggestion>[
                      for (final SubscriptionSuggestion s in _suggestions)
                        if (s.merchantKey != suggestion.merchantKey) s,
                    ],
                  );
                },
                child: const Text('مش اشتراك'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
