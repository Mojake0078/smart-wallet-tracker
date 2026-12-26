// الأوراق اللي بتفتح من شاشة الميزانيات: تعديل حد، الاقتراح، تصنيف الأساسي
// والكمالي، هدف جديد، وتفاصيل هدف.
//
// كل ورقة بترجّع قرار المستخدم، ومابتحفظش هي بنفسها: الحفظ في الشاشة، عشان
// يبقى في مكان واحد ومفيش حاجة بتتحفظ من غير ضغطة.
import 'package:flutter/material.dart';

import '../../app_colors.dart';
import '../../app_icons.dart';
import '../../categories.dart';
import '../../money_format.dart';
import 'budget_rules.dart';

/// حوار حد تصنيف. بيرجّع الحد الجديد (صفر = شيل الحد)، أو null لو اتلغى.
Future<double?> showBudgetLimitDialog(
  BuildContext context, {
  required AppCategory category,
  required double current,
  List<String> childNames = const <String>[],
}) {
  final TextEditingController controller = TextEditingController(
    text: current > 0 ? current.toStringAsFixed(0) : '',
  );
  return showDialog<double>(
    context: context,
    builder: (BuildContext ctx) => Directionality(
      textDirection: TextDirection.rtl,
      child: AlertDialog(
        key: const Key('budget-limit-dialog'),
        title: Text('حد «${category.label}»'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            TextField(
              key: const Key('budget-limit-field'),
              controller: controller,
              keyboardType: TextInputType.number,
              textDirection: TextDirection.ltr,
              autofocus: true,
              decoration: const InputDecoration(
                labelText: 'الحد الشهري',
                suffixText: 'ج.م',
                helperText: 'صفر أو فاضي = شيل الحد',
                border: OutlineInputBorder(),
              ),
            ),
            if (childNames.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: Text(
                  'الحد ده بيغطي «${category.label}» و'
                  '${childNames.join(' و')} مع بعض.',
                  style: TextStyle(
                    fontSize: 11,
                    color: AppColors.secondaryText(ctx),
                  ),
                ),
              ),
          ],
        ),
        actions: <Widget>[
          TextButton(
            key: const Key('budget-limit-cancel'),
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            key: const Key('budget-limit-save'),
            onPressed: () {
              final String raw = controller.text
                  .replaceAll(',', '')
                  .replaceAll('٬', '')
                  .trim();
              Navigator.of(ctx).pop(double.tryParse(raw) ?? 0);
            },
            child: const Text('حفظ'),
          ),
        ],
      ),
    ),
  );
}

/// ورقة الاقتراح: كل تصنيف ومتوسطه، والحد المقترح قابل للتعديل، ومفيش حاجة
/// بتتحفظ غير اللي المستخدم سابه مفعّل.
Future<Map<String, double>> showBudgetSuggestionsSheet(
  BuildContext context, {
  required SuggestionSet set,
}) async {
  final Map<String, TextEditingController> fields =
      <String, TextEditingController>{};
  final Set<String> enabled = <String>{};
  for (final BudgetSuggestion row in set.rows) {
    if (!row.hasSuggestion) continue;
    fields[row.categoryId] = TextEditingController(
      text: row.suggested!.toStringAsFixed(0),
    );
    enabled.add(row.categoryId);
  }
  final Map<String, double>?
  result = await showModalBottomSheet<Map<String, double>>(
    context: context,
    isScrollControlled: true,
    builder: (BuildContext ctx) {
      return Directionality(
        textDirection: TextDirection.rtl,
        child: StatefulBuilder(
          builder: (BuildContext ctx, StateSetter setSheet) {
            final double height = MediaQuery.of(ctx).size.height * 0.85;
            return ConstrainedBox(
              constraints: BoxConstraints(maxHeight: height),
              child: Column(
                key: const Key('budget-suggest-sheet'),
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        const Text(
                          'اقتراح حدود من شهورك',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          _suggestionHeader(set),
                          key: const Key('budget-suggest-header'),
                          style: TextStyle(
                            fontSize: 11,
                            height: 1.5,
                            color: AppColors.secondaryText(ctx),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Divider(height: 1),
                  Flexible(
                    child: ListView(
                      // الورقة بتاخد قد المحتوى: الشهور اللي فيها اقتراح
                      // خمسة سطور، وسَيب الـListView يتمدّد كان بيسيب فراغ
                      // كبير تحتهم.
                      shrinkWrap: true,
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      children: <Widget>[
                        if (set.blockedReason != null)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 20),
                            child: Text(
                              set.blockedReason!,
                              key: const Key('budget-suggest-blocked'),
                              style: TextStyle(
                                fontSize: 12,
                                height: 1.6,
                                color: AppColors.secondaryText(ctx),
                              ),
                            ),
                          ),
                        for (final BudgetSuggestion row in set.rows)
                          _suggestionRow(ctx, row, fields, enabled, setSheet),
                      ],
                    ),
                  ),
                  SafeArea(
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: SizedBox(
                        width: double.infinity,
                        child: FilledButton(
                          key: const Key('budget-suggest-save'),
                          onPressed: fields.isEmpty
                              ? null
                              : () {
                                  final Map<String, double> out =
                                      <String, double>{};
                                  for (final MapEntry<
                                        String,
                                        TextEditingController
                                      >
                                      entry
                                      in fields.entries) {
                                    if (!enabled.contains(entry.key)) continue;
                                    final String raw = entry.value.text
                                        .replaceAll(',', '')
                                        .trim();
                                    final double? value = double.tryParse(raw);
                                    if (value == null || value <= 0) continue;
                                    out[entry.key] = value;
                                  }
                                  Navigator.of(ctx).pop(out);
                                },
                          child: const Text('احفظ اللي مختاره'),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      );
    },
  );
  for (final TextEditingController controller in fields.values) {
    controller.dispose();
  }
  return result ?? const <String, double>{};
}

String _suggestionHeader(SuggestionSet set) {
  if (set.months.isEmpty) {
    return 'مفيش شهر كامل في بياناتك لسه، فالاقتراح مش هينفع.';
  }
  final String names = set.months
      .map((CompleteMonth m) => monthLabel(m.month))
      .join('، ');
  return 'حللنا ${set.months.length} من 3 شهور كاملة ($names). '
      'الحد المقترح = متوسط مصروف التصنيف في الشهور دي، مقرّب لفوق لأقرب 50. '
      'عدّل الرقم أو شيل العلامة لو مش عايزه.';
}

Widget _suggestionRow(
  BuildContext ctx,
  BudgetSuggestion row,
  Map<String, TextEditingController> fields,
  Set<String> enabled,
  StateSetter setSheet,
) {
  final AppCategory category = categoryById(row.categoryId);
  final bool on = enabled.contains(row.categoryId);
  return Padding(
    padding: const EdgeInsets.symmetric(vertical: 6),
    child: Row(
      children: <Widget>[
        if (row.hasSuggestion)
          Checkbox(
            key: Key('budget-suggest-toggle-${row.categoryId}'),
            value: on,
            onChanged: (bool? value) => setSheet(() {
              if (value ?? false) {
                enabled.add(row.categoryId);
              } else {
                enabled.remove(row.categoryId);
              }
            }),
          )
        else
          const SizedBox(width: 48),
        Icon(category.icon, size: 16, color: category.color),
        const SizedBox(width: 8),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                category.label,
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
              Text(
                row.reason ?? '',
                style: TextStyle(
                  fontSize: 10,
                  color: AppColors.secondaryText(ctx),
                ),
              ),
            ],
          ),
        ),
        if (row.hasSuggestion)
          SizedBox(
            width: 96,
            child: TextField(
              key: Key('budget-suggest-field-${row.categoryId}'),
              controller: fields[row.categoryId],
              enabled: on,
              keyboardType: TextInputType.number,
              textDirection: TextDirection.ltr,
              textAlign: TextAlign.end,
              decoration: const InputDecoration(
                isDense: true,
                suffixText: 'ج.م',
              ),
            ),
          ),
      ],
    ),
  );
}

/// ورقة تصنيف الأساسي والكمالي. بترجّع الاختيارات كلها، أو null لو اتلغت.
Future<Map<String, SpendingPriority>?> showPrioritySheet(
  BuildContext context, {
  required Map<String, SpendingPriority> overrides,
  required List<Map<String, dynamic>> transactions,
  required DateTime now,
}) {
  final Map<String, SpendingPriority> working = <String, SpendingPriority>{
    ...overrides,
  };
  return showModalBottomSheet<Map<String, SpendingPriority>>(
    context: context,
    isScrollControlled: true,
    builder: (BuildContext ctx) {
      return Directionality(
        textDirection: TextDirection.rtl,
        child: StatefulBuilder(
          builder: (BuildContext ctx, StateSetter setSheet) {
            final PrioritySplit split = prioritySplit(
              transactions,
              now: now,
              overrides: working,
            );
            return ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.of(ctx).size.height * 0.85,
              ),
              child: Column(
                key: const Key('budget-priority-sheet'),
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        const Text(
                          'أساسي ولا كمالي؟',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'أساسي ${formatMoney(split.essential)} · '
                          'كمالي ${formatMoney(split.luxury)} · '
                          'لو قلّلت الكمالي للنص هتوفّر '
                          '${formatMoney(split.halfLuxurySaving)} في الشهر.',
                          key: const Key('budget-priority-totals'),
                          style: TextStyle(
                            fontSize: 11,
                            height: 1.5,
                            color: AppColors.secondaryText(ctx),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Divider(height: 1),
                  Flexible(
                    child: ListView(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      children: <Widget>[
                        for (final AppCategory category in kAllCategories)
                          if (category.kind == CategoryKind.expense)
                            _priorityRow(ctx, category, working, setSheet),
                      ],
                    ),
                  ),
                  SafeArea(
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: SizedBox(
                        width: double.infinity,
                        child: FilledButton(
                          key: const Key('budget-priority-save'),
                          onPressed: () => Navigator.of(ctx).pop(working),
                          child: const Text('حفظ'),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      );
    },
  );
}

Widget _priorityRow(
  BuildContext ctx,
  AppCategory category,
  Map<String, SpendingPriority> working,
  StateSetter setSheet,
) {
  final SpendingPriority current = priorityOf(category.id, working);
  return Padding(
    padding: const EdgeInsets.symmetric(vertical: 4),
    child: Row(
      children: <Widget>[
        Icon(category.icon, size: 15, color: category.color),
        const SizedBox(width: 8),
        Expanded(
          child: Text(category.label, style: const TextStyle(fontSize: 12)),
        ),
        for (final SpendingPriority priority in SpendingPriority.values)
          Padding(
            padding: const EdgeInsetsDirectional.only(start: 6),
            child: ChoiceChip(
              key: Key('budget-priority-${category.id}-${priority.name}'),
              label: Text(priority.labelAr),
              selected: current == priority,
              onSelected: (bool selected) {
                if (!selected) return;
                setSheet(() => working[category.id] = priority);
              },
            ),
          ),
      ],
    ),
  );
}

/// ورقة هدف جديد. بترجّع الهدف، أو null لو اتلغى.
Future<SavingsGoal?> showGoalSheet(
  BuildContext context, {
  required GoalKind kind,
  required DateTime now,
}) {
  final TextEditingController name = TextEditingController(
    text: kind == GoalKind.emergency ? 'صندوق الطوارئ' : '',
  );
  final TextEditingController target = TextEditingController();
  final TextEditingController monthly = TextEditingController();
  final TextEditingController day = TextEditingController(text: '1');
  final TextEditingController months = TextEditingController();
  String? error;
  return showModalBottomSheet<SavingsGoal>(
    context: context,
    isScrollControlled: true,
    builder: (BuildContext ctx) {
      return Directionality(
        textDirection: TextDirection.rtl,
        child: StatefulBuilder(
          builder: (BuildContext ctx, StateSetter setSheet) {
            final double targetValue =
                double.tryParse(target.text.replaceAll(',', '')) ?? 0;
            final double monthlyValue =
                double.tryParse(monthly.text.replaceAll(',', '')) ?? 0;
            final DateTime? eta = (monthlyValue > 0 && targetValue > 0)
                ? DateTime(
                    now.year,
                    now.month + (targetValue / monthlyValue).ceil(),
                    1,
                  )
                : null;
            return Padding(
              padding: EdgeInsets.only(
                left: 16,
                right: 16,
                top: 16,
                bottom: MediaQuery.of(ctx).viewInsets.bottom + 16,
              ),
              child: SingleChildScrollView(
                key: const Key('budget-goal-sheet'),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      kind == GoalKind.emergency
                          ? 'صندوق طوارئ'
                          : 'هدف ادخار جديد',
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 10),
                    _field(
                      name,
                      'اسم الهدف',
                      TextInputType.text,
                      onChanged: setSheet,
                    ),
                    _field(
                      target,
                      'المبلغ المطلوب',
                      TextInputType.number,
                      suffix: 'ج.م',
                      onChanged: setSheet,
                    ),
                    _field(
                      monthly,
                      'بتدّخر كام كل شهر',
                      TextInputType.number,
                      suffix: 'ج.م',
                      onChanged: setSheet,
                    ),
                    _field(
                      day,
                      'يوم الإيداع في الشهر',
                      TextInputType.number,
                      helper: 'من 1 لـ28',
                      onChanged: setSheet,
                    ),
                    _field(
                      months,
                      'عايز توصل بعد كام شهر؟ (اختياري)',
                      TextInputType.number,
                      onChanged: setSheet,
                    ),
                    if (eta != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Text(
                          'بالمبلغ ده هتوصل في ${monthLabel(eta)}.',
                          key: const Key('budget-goal-eta'),
                          style: TextStyle(
                            fontSize: 11,
                            color: AppColors.secondaryText(ctx),
                          ),
                        ),
                      ),
                    if (error != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: Text(
                          error!,
                          key: const Key('budget-goal-error'),
                          style: TextStyle(
                            fontSize: 11,
                            color: AppColors.debit(ctx),
                          ),
                        ),
                      ),
                    const SizedBox(height: 12),
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: OutlinedButton(
                            key: const Key('budget-goal-cancel'),
                            onPressed: () => Navigator.of(ctx).pop(),
                            child: const Text('إلغاء'),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: FilledButton(
                            key: const Key('budget-goal-save'),
                            onPressed: () {
                              // الأرقام بتتقري من الحقول نفسها وقت الضغط،
                              // مش من نسخة وقت الرسم: الحقل اللي المستخدم
                              // كتبه للتو لسه مابوصلش لإعادة رسم الورقة.
                              final String title = name.text.trim();
                              final double targetNow =
                                  double.tryParse(
                                    target.text.replaceAll(',', ''),
                                  ) ??
                                  0;
                              final double monthlyNow =
                                  double.tryParse(
                                    monthly.text.replaceAll(',', ''),
                                  ) ??
                                  0;
                              final int monthsNow =
                                  int.tryParse(months.text) ?? 0;
                              final int dayValue = int.tryParse(day.text) ?? 0;
                              if (title.isEmpty) {
                                setSheet(() => error = 'اكتب اسم الهدف');
                                return;
                              }
                              if (targetNow <= 0) {
                                setSheet(() => error = 'اكتب المبلغ المطلوب');
                                return;
                              }
                              if (monthlyNow <= 0) {
                                setSheet(
                                  () => error = 'اكتب مبلغ الإيداع الشهري',
                                );
                                return;
                              }
                              if (dayValue < 1 || dayValue > 28) {
                                setSheet(
                                  () => error = 'يوم الإيداع من 1 لـ28، عشان كل الشهور فيها اليوم ده',
                                );
                                return;
                              }
                              Navigator.of(ctx).pop(
                                SavingsGoal(
                                  name: title,
                                  kind: kind,
                                  target: targetNow,
                                  monthlyDeposit: monthlyNow,
                                  depositDay: dayValue,
                                  createdAt: now,
                                  targetDate: monthsNow > 0
                                      ? DateTime(
                                          now.year,
                                          now.month + monthsNow,
                                          1,
                                        )
                                      : null,
                                ),
                              );
                            },
                            child: const Text('حفظ الهدف'),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'التطبيق مابيحوّلش فلوس: بيعرّف الإيداع من معاملة بنفس '
                      'المبلغ حوالين يوم الإيداع.',
                      style: TextStyle(
                        fontSize: 10,
                        height: 1.5,
                        color: AppColors.secondaryText(ctx),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      );
    },
  );
}

Widget _field(
  TextEditingController controller,
  String label,
  TextInputType keyboard, {
  String? suffix,
  String? helper,
  void Function(void Function())? onChanged,
}) => Padding(
  padding: const EdgeInsets.only(bottom: 8),
  child: TextField(
    controller: controller,
    keyboardType: keyboard,
    onChanged: onChanged == null ? null : (String _) => onChanged(() {}),
    textDirection: TextDirection.rtl,
    decoration: InputDecoration(
      labelText: label,
      suffixText: suffix,
      helperText: helper,
      border: const OutlineInputBorder(),
      isDense: true,
    ),
  ),
);

/// تفاصيل هدف: الأرقام، والإيداعات، واللي اتعرف عليه وليه.
Future<void> showGoalDetailSheet(
  BuildContext context, {
  required SavingsGoal goal,
  required List<GoalDeposit> deposits,
  required GoalProgress progress,
}) {
  final List<GoalDeposit> ordered = List<GoalDeposit>.of(deposits)
    ..sort((GoalDeposit a, GoalDeposit b) => b.dueAt.compareTo(a.dueAt));
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (BuildContext ctx) => Directionality(
      textDirection: TextDirection.rtl,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(ctx).size.height * 0.85,
        ),
        child: Column(
          key: const Key('budget-goal-detail'),
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    goal.name,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 6),
                  MoneyText(
                    '${formatMoney(progress.saved)} من '
                    '${formatMoney(goal.target)}',
                    key: const Key('budget-goal-detail-amount'),
                    textDirection: TextDirection.rtl,
                    style: const TextStyle(fontSize: 13),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    goal.kind == GoalKind.emergency
                        ? (progress.coverageMonths == null
                              ? 'التغطية محتاجة شهر كامل من المصروف الأساسي عشان تتحسب.'
                              : 'بيغطي ${progress.coverageMonths!.toStringAsFixed(1)} '
                                    'شهر من مصروفك الأساسي.')
                        : 'فاضل ${formatMoney(progress.remaining)}',
                    style: TextStyle(
                      fontSize: 11,
                      height: 1.5,
                      color: AppColors.secondaryText(ctx),
                    ),
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
            Flexible(
              child: ListView(
                shrinkWrap: true,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                children: <Widget>[
                  if (ordered.isEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 20),
                      child: Text(
                        'مفيش إيداعات مستحقة لسه. أول إيداع بيستحق يوم '
                        '${goal.depositDay} من الشهر.',
                        style: TextStyle(
                          fontSize: 11,
                          color: AppColors.secondaryText(ctx),
                        ),
                      ),
                    ),
                  for (final GoalDeposit deposit in ordered)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: Row(
                        children: <Widget>[
                          Icon(
                            deposit.status == DepositStatus.matched
                                ? AppIcons.checkCircle
                                : AppIcons.timer,
                            size: 16,
                            color: deposit.status == DepositStatus.matched
                                ? AppColors.credit(ctx)
                                : AppColors.secondaryText(ctx),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Text(
                                  longDate(deposit.dueAt),
                                  style: const TextStyle(fontSize: 12),
                                ),
                                if (deposit.note != null)
                                  Text(
                                    deposit.note!,
                                    style: TextStyle(
                                      fontSize: 10,
                                      color: AppColors.secondaryText(ctx),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                          Text(
                            formatMoney(deposit.amount, withCurrency: false),
                            style: const TextStyle(fontSize: 12),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            deposit.status.labelAr,
                            style: TextStyle(
                              fontSize: 10,
                              color: deposit.status == DepositStatus.matched
                                  ? AppColors.credit(ctx)
                                  : AppColors.secondaryText(ctx),
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
            SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: SizedBox(
                  width: double.infinity,
                  child: OutlinedButton(
                    key: const Key('budget-goal-detail-close'),
                    onPressed: () => Navigator.of(ctx).pop(),
                    child: const Text('تم'),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
