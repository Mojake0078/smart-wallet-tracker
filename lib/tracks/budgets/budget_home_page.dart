// شاشة الميزانيات والأهداف: نسبة الادخار، حدود الفئات وفروعها، أساسي
// مقابل كمالي، والأهداف وصندوق الطوارئ.
//
// القاعدة اللي بتحكم الشاشة كلها: كل رقم بيتحسب من معاملات المستخدم
// ([budget_rules] على [spending.dart])، ولو الرقم مش موجود بيتقال السبب بدل
// ما يتعرض صفر. ومفيش حد بيتحفظ من غير ضغطة منه.
import 'package:flutter/material.dart';

import '../../app_colors.dart';
import '../../design_tokens.dart';
import '../../app_icons.dart';
import '../../categories.dart';
import '../../money_format.dart';
import 'budget_notifier.dart';
import 'budget_rules.dart';
import 'budget_sheets.dart';
import 'budget_store.dart';
import 'budget_sync.dart';

class BudgetHomePage extends StatefulWidget {
  const BudgetHomePage({
    super.key,
    this.store,
    this.now,
    this.notifier,
  });

  final BudgetStore? store;
  final DateTime? now;
  final BudgetNotifier? notifier;

  @override
  State<BudgetHomePage> createState() => _BudgetHomePageState();
}

class _BudgetHomePageState extends State<BudgetHomePage> {
  late final BudgetStore _store = widget.store ?? BudgetStore();
  late final DateTime _now = widget.now ?? DateTime.now();

  bool _loading = true;
  List<BudgetRow> _rows = const <BudgetRow>[];
  Map<String, SpendingPriority> _priorities = const <String, SpendingPriority>{};
  List<SavingsRateRow> _rates = const <SavingsRateRow>[];
  PrioritySplit _split = const PrioritySplit.empty();
  List<Map<String, dynamic>> _transactions = const <Map<String, dynamic>>[];
  // صفوف الشهر اللي مالهاش تصنيف: مالهاش ميزانية، وبتتقال على الشاشة.
  int _uncategorized = 0;
  List<SavingsGoal> _goals = const <SavingsGoal>[];
  List<GoalDeposit> _deposits = const <GoalDeposit>[];
  List<BudgetAlert> _alerts = const <BudgetAlert>[];
  double _threshold = kDefaultAlertThreshold;
  double? _essentialAverage;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final List<BudgetLimit> limits = await _store.limits();
    final Map<String, SpendingPriority> priorities = await _store.priorities();
    final ({double threshold, bool enabled}) settings =
        await _store.alertSettings();
    final GoalSyncResult sync = await syncGoalDeposits(store: _store, now: _now);
    final List<Map<String, dynamic>> transactions = await _store.transactions();
    final List<BudgetRow> rows = budgetRows(limits, transactions, now: _now);
    final List<BudgetAlert> alerts = planBudgetAlerts(
      limitedRows(rows),
      now: _now,
      threshold: settings.threshold,
    );
    // فتح الشاشة فرصة كمان: اللي لسه مابعتش في الشهر ده بيتبعت هنا كمان،
    // بنفس المفتاح، فمفيش إشعار مكرر لو الاستيراد بعته قبل كده.
    if (widget.notifier != null) {
      await refreshBudgetAlerts(
        store: _store,
        now: _now,
        notifier: widget.notifier,
      );
    }
    final double? essential = essentialMonthlyAverage(
      transactions,
      now: _now,
      overrides: priorities,
    );
    if (!mounted) return;
    setState(() {
      _priorities = priorities;
      _threshold = settings.threshold;
      _transactions = transactions;
      _uncategorized = uncategorizedRows(transactions, now: _now).length;
      _rows = rows;
      _alerts = alerts;
      _rates = savingsRates(transactions, now: _now);
      _split = prioritySplit(transactions, now: _now, overrides: priorities);
      _goals = sync.goals;
      _deposits = sync.deposits;
      _essentialAverage = essential;
      _loading = false;
    });
  }

  void _snack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _editLimit(BudgetRow row) async {
    final double? value = await showBudgetLimitDialog(
      context,
      category: row.category,
      current: row.limit,
      childNames: <String>[
        for (final BudgetRow child in row.children) child.category.label,
      ],
    );
    if (value == null) return;
    await _store.setLimit(row.category.id, value);
    await _load();
    if (!mounted) return;
    _snack(value <= 0
        ? 'اتشال حد «${row.category.label}»'
        : 'حد «${row.category.label}» بقى ${formatMoney(value)}');
  }

  Future<void> _openSuggestions() async {
    final SuggestionSet set =
        suggestBudgetLimits(_transactions, now: _now);
    final Map<String, double> accepted = await showBudgetSuggestionsSheet(
      context,
      set: set,
    );
    if (accepted.isEmpty) return;
    for (final MapEntry<String, double> entry in accepted.entries) {
      await _store.setLimit(entry.key, entry.value);
    }
    await _load();
    if (!mounted) return;
    _snack(accepted.length == 1
        ? 'اتحفظ حد واحد'
        : 'اتحفظت ${accepted.length} حدود');
  }

  Future<void> _openPriorities() async {
    final Map<String, SpendingPriority>? result = await showPrioritySheet(
      context,
      overrides: _priorities,
      transactions: _transactions,
      now: _now,
    );
    if (result == null) return;
    for (final AppCategory category in kAllCategories) {
      if (category.kind != CategoryKind.expense) continue;
      final SpendingPriority before = priorityOf(category.id, _priorities);
      final SpendingPriority after = priorityOf(category.id, result);
      if (before != after) await _store.setPriority(category.id, after);
    }
    await _load();
    if (!mounted) return;
    _snack('اتحفظ تصنيف الأساسي والكمالي');
  }

  Future<void> _newGoal(GoalKind kind) async {
    final SavingsGoal? goal = await showGoalSheet(
      context,
      kind: kind,
      now: _now,
    );
    if (goal == null) return;
    await _store.saveGoal(goal);
    await _load();
    if (!mounted) return;
    _snack(kind == GoalKind.emergency
        ? 'اتعمل صندوق الطوارئ'
        : 'اتعمل هدف «${goal.name}»');
  }

  Future<void> _openGoal(SavingsGoal goal) async {
    await showGoalDetailSheet(
      context,
      goal: goal,
      deposits: _deposits
          .where((GoalDeposit deposit) => deposit.goalId == goal.id)
          .toList(),
      progress: goalProgress(
        goal,
        _deposits,
        now: _now,
        essentialMonthlyAverage: _essentialAverage,
      ),
    );
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        key: const Key('budgets-home'),
        appBar: AppBar(title: const Text('الميزانيات والأهداف')),
        body: _loading
            ? const Center(
                key: Key('budgets-loading'),
                child: CircularProgressIndicator(),
              )
            : RefreshIndicator(
                onRefresh: _load,
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
                  children: <Widget>[
                    _remainingHero(context),
                    const SizedBox(height: 18),
                    _savingsRateCard(context),
                    const SizedBox(height: 18),
                    _budgetsSection(context),
                    const SizedBox(height: 18),
                    _priorityCard(context),
                    const SizedBox(height: 18),
                    _goalsSection(context),
                    const SizedBox(height: 18),
                    _footnote(context),
                  ],
                ),
              ),
      ),
    );
  }


  /// هيرو الصور: المتبقي من ميزانيات الشهر أول رقم، وشريط اللي اتصرف.
  Widget _remainingHero(BuildContext context) {
    double limit = 0;
    double spent = 0;
    for (final BudgetRow row in _rows) {
      if (row.effectiveLimit > 0) {
        limit += row.effectiveLimit;
        spent += row.spentTotal;
      }
    }
    final double remaining = limit - spent;
    final DesignTokens tokens = DesignTokens.of(context);
    return DesignHeroShell(
      key: const Key('budget-remaining-hero'),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: <Widget>[
        Row(children: <Widget>[
          Icon(AppIcons.wallet, size: 18, color: tokens.onHeroGold),
          const SizedBox(width: 8),
          Expanded(child: Text('المتبقي من ميزانيات ${monthLabel(_now)}',
              maxLines: 1, overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 12.5, color: tokens.onHeroMuted))),
        ]),
        const SizedBox(height: 8),
        FittedBox(fit: BoxFit.scaleDown, alignment: AlignmentDirectional.centerStart,
          child: MoneyText(formatMoney(remaining, decimals: false), textDirection: TextDirection.ltr,
              style: TextStyle(fontSize: 48, fontWeight: FontWeight.w800,
                  color: remaining < 0 ? tokens.onHeroExpense : tokens.onHero))),
        const SizedBox(height: 12),
        ClipRRect(borderRadius: BorderRadius.circular(999),
          child: LinearProgressIndicator(
            value: limit <= 0 ? 0 : (spent / limit).clamp(0.0, 1.0),
            minHeight: 7,
            backgroundColor: tokens.onHero.withValues(alpha: 0.18),
            valueColor: AlwaysStoppedAnimation<Color>(remaining < 0 ? tokens.onHeroExpense : tokens.onHeroGold),
          )),
        const SizedBox(height: 8),
        Row(children: <Widget>[
          Expanded(child: Text(limit <= 0 ? 'مفيش حدود محددة لسه' : 'انصرف ${formatMoney(spent, decimals: false)} من ${formatMoney(limit, decimals: false)}',
              maxLines: 1, overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 11.5, color: tokens.onHeroMuted))),
          const SizedBox(width: 8),
          if (limit > 0)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(color: tokens.onHeroGold.withValues(alpha: 0.18), borderRadius: BorderRadius.circular(999)),
              child: Text('${(spent / limit * 100).round()}%',
                  style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: tokens.onHeroGold)),
            ),
        ]),
      ]),
    );
  }

  // ---- ٢٥. نسبة الادخار ----

  Widget _savingsRateCard(BuildContext context) {
    final SavingsRateRow current = _rates.isEmpty
        ? SavingsRateRow(
            month: _now,
            income: 0,
            expense: 0,
            refund: 0,
            net: 0,
          )
        : _rates.first;
    final double? average = averageSavingsRate(_rates.skip(1).toList());
    return _card(
      context,
      key: const Key('budget-savings-card'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          _sectionHeader(context, 'نسبة الادخار', monthLabel(_now)),
          const SizedBox(height: 10),
          if (!current.hasIncome)
            Text(
              'مفيش دخل مسجل في ${monthLabel(_now)}، فنسبة الادخار مالهاش '
              'معنى. النسبة = (الدخل − المصروف + الاسترداد) ÷ الدخل.',
              key: const Key('budget-savings-empty'),
              style: TextStyle(
                fontSize: 12,
                color: AppColors.secondaryText(context),
              ),
            )
          else ...<Widget>[
            Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: <Widget>[
                MoneyText(
                  percentText(current.rate!),
                  key: const Key('budget-savings-value'),
                  style: TextStyle(
                    fontSize: 30,
                    fontWeight: FontWeight.bold,
                    color: current.net >= 0
                        ? AppColors.credit(context)
                        : AppColors.debit(context),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'اتدخّر ${formatMoney(current.net)} من دخل '
                    '${formatMoney(current.income)}',
                    style: TextStyle(
                      fontSize: 12,
                      color: AppColors.secondaryText(context),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            _rateRows(context),
            if (average != null) ...<Widget>[
              const SizedBox(height: 8),
              Text(
                'متوسط الشهور اللي قبل كده: ${percentText(average)}',
                key: const Key('budget-savings-average'),
                style: TextStyle(
                  fontSize: 11,
                  color: AppColors.secondaryText(context),
                ),
              ),
            ],
          ],
        ],
      ),
    );
  }

  Widget _rateRows(BuildContext context) {
    final List<SavingsRateRow> previous = _rates.skip(1).toList();
    if (previous.isEmpty) return const SizedBox.shrink();
    return Column(
      children: <Widget>[
        for (final SavingsRateRow row in previous)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    monthLabel(row.month),
                    style: const TextStyle(fontSize: 12),
                  ),
                ),
                Text(
                  row.hasIncome ? percentText(row.rate!) : 'مفيش دخل',
                  key: Key('budget-rate-${monthKey(row.month)}'),
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: row.hasIncome
                        ? (row.net >= 0
                            ? AppColors.credit(context)
                            : AppColors.debit(context))
                        : AppColors.secondaryText(context),
                  ),
                ),
                if (row.hasIncome) ...<Widget>[
                  const SizedBox(width: 10),
                  Text(
                    '${formatMoney(row.net, withCurrency: false)} / '
                    '${formatMoney(row.income, withCurrency: false)}',
                    style: TextStyle(
                      fontSize: 11,
                      color: AppColors.secondaryText(context),
                    ),
                  ),
                ],
              ],
            ),
          ),
      ],
    );
  }

  // ---- ١٩ و٢١ و٢٢. الحدود ----

  Widget _budgetsSection(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Row(
          children: <Widget>[
            Expanded(child: _sectionTitle(context, 'ميزانيات الشهر')),
            TextButton.icon(
              key: const Key('budget-suggest'),
              onPressed: _openSuggestions,
              icon: const Icon(AppIcons.sparkle, size: 16),
              label: const Text('اقتراح من بياناتك'),
            ),
          ],
        ),
        if (_rows.isEmpty)
          _card(
            context,
            key: const Key('budget-empty'),
            child: Text(
              'مفيش حدود لسه. الحد بيتحدد لتصنيف واحد، ومصروفه هو اللي '
              'بيتحسب عليه. تقدر تحدد حد بنفسك، أو تسيب التطبيق يقترح من '
              'شهورك الكاملة وتعدّل الاقتراح قبل الحفظ.',
              style: TextStyle(
                fontSize: 12,
                color: AppColors.secondaryText(context),
              ),
            ),
          )
        else
          for (final BudgetRow row in _rows)
            _budgetCard(context, row),
        if (_uncategorized > 0)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(
              '$_uncategorized صف من غير تصنيف مش داخل في أي ميزانية.',
              key: const Key('budget-uncategorized'),
              style: TextStyle(
                fontSize: 11,
                color: AppColors.secondaryText(context),
              ),
            ),
          ),
      ],
    );
  }

  Widget _budgetCard(BuildContext context, BudgetRow row) {
    final BudgetAlert? alert = _alerts
        .where((BudgetAlert a) => a.categoryId == row.category.id)
        .firstOrNull;
    final double limit = row.effectiveLimit;
    final bool over = row.over;
    final Color tone = over ? AppColors.debit(context) : row.category.color;
    return _card(
      context,
      key: Key('budget-row-${row.category.id}'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Icon(row.category.icon, size: 18, color: row.category.color),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  row.category.label,
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
              ),
              MoneyText(
                limit > 0
                    ? '${formatMoney(row.spentTotal, withCurrency: false)} / '
                        '${formatMoney(limit, withCurrency: false)}'
                    : formatMoney(row.spentTotal, withCurrency: false),
                key: Key('budget-amount-${row.category.id}'),
                textDirection: TextDirection.ltr,
                style: TextStyle(
                  fontSize: 12,
                  color: over ? tone : AppColors.secondaryText(context),
                ),
              ),
              TextButton(
                key: Key('budget-edit-${row.category.id}'),
                onPressed: () => _editLimit(row),
                child: const Text('تعديل', style: TextStyle(fontSize: 11)),
              ),
            ],
          ),
          if (limit > 0) ...<Widget>[
            const SizedBox(height: 8),
            Row(children: <Widget>[
              Flexible(child: FittedBox(fit: BoxFit.scaleDown, alignment: AlignmentDirectional.centerStart,
                child: MoneyText(
                over ? 'زاد ${formatMoney(row.spentTotal - limit, decimals: false)}' : 'متبقي ${formatMoney(limit - row.spentTotal, decimals: false)}',
                textDirection: TextDirection.ltr,
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800,
                    color: over ? AppColors.debit(context) : AppColors.credit(context)),
              ))),
              const SizedBox(width: 8),
              Flexible(child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                decoration: BoxDecoration(
                  color: (over ? AppColors.debit(context) : (row.ratio >= 0.8 ? DesignTokens.of(context).gold : AppColors.credit(context))).withValues(alpha: 0.13),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Row(mainAxisSize: MainAxisSize.min, children: <Widget>[
                  Icon(over ? AppIcons.warning : (row.ratio >= 0.8 ? AppIcons.warning : AppIcons.shieldCheck), size: 13,
                      color: over ? AppColors.debit(context) : (row.ratio >= 0.8 ? DesignTokens.of(context).gold : AppColors.credit(context))),
                  const SizedBox(width: 4),
                  Flexible(child: Text(over ? 'عدّى الحد' : (row.ratio >= 0.8 ? 'قرب يخلص' : 'في المسار'),
                      maxLines: 1, overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800,
                          color: over ? AppColors.debit(context) : (row.ratio >= 0.8 ? DesignTokens.of(context).gold : AppColors.credit(context))))),
                ]),
              )),
            ]),
            const SizedBox(height: 8),
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: LinearProgressIndicator(
                value: row.ratio,
                minHeight: 6,
                backgroundColor:
                    AppColors.secondaryText(context).withValues(alpha: 0.15),
                valueColor: AlwaysStoppedAnimation<Color>(tone),
              ),
            ),
          ],
          const SizedBox(height: 6),
          Text(
            _budgetNote(row, alert),
            key: Key('budget-note-${row.category.id}'),
            style: TextStyle(
              fontSize: 11,
              color: over ? tone : AppColors.secondaryText(context),
            ),
          ),
          for (final BudgetRow child in row.children) ...<Widget>[
            const SizedBox(height: 10),
            Container(
              key: Key('budget-child-${child.category.id}'),
              padding: const EdgeInsetsDirectional.only(start: 12),
              decoration: BoxDecoration(
                border: BorderDirectional(
                  start: BorderSide(
                    color: AppColors.secondaryText(context)
                        .withValues(alpha: 0.25),
                  ),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      Icon(child.category.icon,
                          size: 15, color: child.category.color),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          child.category.label,
                          style: const TextStyle(fontSize: 12),
                        ),
                      ),
                      MoneyText(
                        child.limit > 0
                            ? '${formatMoney(child.spentOwn, withCurrency: false)}'
                                ' / ${formatMoney(child.limit, withCurrency: false)}'
                            : formatMoney(child.spentOwn, withCurrency: false),
                        key: Key('budget-child-amount-${child.category.id}'),
                        textDirection: TextDirection.ltr,
                        style: TextStyle(
                          fontSize: 11,
                          color: child.over
                              ? AppColors.debit(context)
                              : AppColors.secondaryText(context),
                        ),
                      ),
                      TextButton(
                        key: Key('budget-child-edit-${child.category.id}'),
                        onPressed: () => _editLimit(child),
                        child: const Text('تعديل',
                            style: TextStyle(fontSize: 10)),
                      ),
                    ],
                  ),
                  Text(
                    child.limit > 0
                        ? (child.over
                            ? 'عدّى حده بـ${formatMoney(child.spentOwn - child.limit)}'
                            : 'فاضل ${formatMoney(child.limit - child.spentOwn)}')
                        : 'من غير حد لوحده، ومصروفه داخل في حد '
                            '«${row.category.label}»',
                    style: TextStyle(
                      fontSize: 10,
                      color: child.over
                          ? AppColors.debit(context)
                          : AppColors.secondaryText(context),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  /// سطر الشرح تحت كل ميزانية: عدّى، فاضل، وقرب من الحد.
  String _budgetNote(BudgetRow row, BudgetAlert? alert) {
    final double limit = row.effectiveLimit;
    if (limit <= 0) {
      return 'من غير حد. مصروفه ${formatMoney(row.spentTotal)} الشهر ده.';
    }
    final String left = row.over
        ? 'عدّيت الحد بـ${formatMoney(row.spentTotal - limit)}'
        : 'فاضل ${formatMoney(limit - row.spentTotal)}';
    final String when =
        'تنبيهك عند ${formatMoney(limit * _threshold, withCurrency: false)} ج.م '
        '(${percentText(_threshold)})';
    if (alert == null) return '$left · $when';
    switch (alert.kind) {
      case BudgetAlertKind.over:
        return left;
      case BudgetAlertKind.near:
        return '$left · ${alert.kind.labelAr} (${percentText(alert.ratio)})';
      case BudgetAlertKind.projected:
        return '$left · بمعدلك الحالي هتوصل للحد يوم ${alert.projectedDay}';
    }
  }

  // ---- ٢٠. أساسي مقابل كمالي ----

  Widget _priorityCard(BuildContext context) {
    final double total = _split.total;
    final List<PrioritySpendRow> luxury = _split.rows
        .where((PrioritySpendRow row) => row.priority == SpendingPriority.luxury)
        .take(3)
        .toList();
    return _card(
      context,
      key: const Key('budget-priority-card'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(child: _sectionHeader(context, 'أساسي وكمالي', 'الشهر ده')),
              TextButton(
                key: const Key('budget-priority-edit'),
                onPressed: _openPriorities,
                child: const Text('تعديل التصنيف'),
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (total <= 0)
            Text(
              'مفيش مصروف مسجل الشهر ده، فمفيش تقسيم.',
              key: const Key('budget-priority-empty'),
              style: TextStyle(
                fontSize: 12,
                color: AppColors.secondaryText(context),
              ),
            )
          else ...<Widget>[
            Row(
              children: <Widget>[
                _splitCell(
                  context,
                  label: SpendingPriority.essential.labelAr,
                  amount: _split.essential,
                  share: 1 - _split.luxuryShare,
                  color: AppColors.credit(context),
                  keyName: 'essential',
                ),
                const SizedBox(width: 12),
                _splitCell(
                  context,
                  label: SpendingPriority.luxury.labelAr,
                  amount: _split.luxury,
                  share: _split.luxuryShare,
                  color: AppColors.debit(context),
                  keyName: 'luxury',
                ),
              ],
            ),
            const SizedBox(height: 10),
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: Row(
                children: <Widget>[
                  Expanded(
                    flex: (_split.essential * 100).round().clamp(1, 10000),
                    child: Container(
                      height: 8,
                      color: AppColors.credit(context),
                    ),
                  ),
                  Expanded(
                    flex: (_split.luxury * 100).round().clamp(1, 10000),
                    child: Container(
                      height: 8,
                      color: AppColors.debit(context),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            Text(
              'لو قلّلت الكمالي للنص، هتوفّر '
              '${formatMoney(_split.halfLuxurySaving)} في الشهر.',
              key: const Key('budget-half-luxury'),
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
            ),
            if (luxury.isNotEmpty) ...<Widget>[
              const SizedBox(height: 8),
              for (final PrioritySpendRow row in luxury)
                Padding(
                  padding: const EdgeInsets.only(top: 3),
                  child: Row(
                    children: <Widget>[
                      Icon(row.category.icon, size: 13, color: row.category.color),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          '${row.category.label} · من الكماليات',
                          key: Key('budget-luxury-${row.category.id}'),
                          style: const TextStyle(fontSize: 11),
                        ),
                      ),
                      Text(
                        formatMoney(row.spent, withCurrency: false),
                        style: TextStyle(
                          fontSize: 11,
                          color: AppColors.secondaryText(context),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ],
        ],
      ),
    );
  }

  Widget _splitCell(
    BuildContext context, {
    required String label,
    required double amount,
    required double share,
    required Color color,
    required String keyName,
  }) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              label,
              style: TextStyle(fontSize: 11, color: AppColors.secondaryText(context)),
            ),
            const SizedBox(height: 2),
            MoneyText(
              formatMoney(amount),
              key: Key('budget-split-$keyName'),
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.bold,
                color: color,
              ),
            ),
            Text(
              percentText(share),
              style: TextStyle(fontSize: 10, color: AppColors.secondaryText(context)),
            ),
          ],
        ),
      ),
    );
  }

  // ---- ٢٣ و٢٤. الأهداف ----

  Widget _goalsSection(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Row(
          children: <Widget>[
            Expanded(child: _sectionTitle(context, 'الأهداف')),
            TextButton(
              key: const Key('budget-goal-new'),
              onPressed: () => _newGoal(GoalKind.savings),
              child: const Text('هدف جديد'),
            ),
            TextButton(
              key: const Key('budget-goal-emergency'),
              onPressed: () => _newGoal(GoalKind.emergency),
              child: const Text('صندوق طوارئ'),
            ),
          ],
        ),
        if (_goals.isEmpty)
          _card(
            context,
            key: const Key('budget-goals-empty'),
            child: Text(
              'مفيش أهداف لسه. الهدف ليه مبلغ وميعاد وإيداع شهري، والتطبيق '
              'بيعرّف الإيداع من معاملاتك: مابيحوّلش فلوس بنفسه.',
              style: TextStyle(
                fontSize: 12,
                color: AppColors.secondaryText(context),
              ),
            ),
          )
        else
          for (final SavingsGoal goal in _goals) _goalCard(context, goal),
      ],
    );
  }

  Widget _goalCard(BuildContext context, SavingsGoal goal) {
    final GoalProgress progress = goalProgress(
      goal,
      _deposits,
      now: _now,
      essentialMonthlyAverage: _essentialAverage,
    );
    final bool emergency = goal.kind == GoalKind.emergency;
    return _card(
      context,
      key: Key('budget-goal-${goal.id}'),
      child: InkWell(
        onTap: () => _openGoal(goal),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                Icon(
                  emergency ? AppIcons.shieldCheck : AppIcons.piggyBank,
                  size: 18,
                  color: Theme.of(context).colorScheme.primary,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    goal.name,
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
                MoneyText(
                  '${formatMoney(progress.saved, withCurrency: false)} / '
                  '${formatMoney(goal.target, withCurrency: false)}',
                  key: Key('budget-goal-amount-${goal.id}'),
                  textDirection: TextDirection.ltr,
                  style: TextStyle(
                    fontSize: 12,
                    color: AppColors.secondaryText(context),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: LinearProgressIndicator(
                value: progress.ratio,
                minHeight: 6,
                backgroundColor:
                    AppColors.secondaryText(context).withValues(alpha: 0.15),
                valueColor: AlwaysStoppedAnimation<Color>(
                  Theme.of(context).colorScheme.primary,
                ),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              _goalNote(progress, emergency: emergency),
              key: Key('budget-goal-note-${goal.id}'),
              style: TextStyle(
                fontSize: 11,
                color: AppColors.secondaryText(context),
              ),
            ),
            if (goal.monthlyDeposit > 0)
              Padding(
                padding: const EdgeInsets.only(top: 3),
                child: Text(
                  'إيداع ${formatMoney(goal.monthlyDeposit)} يوم '
                  '${goal.depositDay} من الشهر · '
                  '${progress.matchedCount} اتعرف عليها · '
                  '${progress.dueCount} مستحق',
                  style: TextStyle(
                    fontSize: 10,
                    color: AppColors.secondaryText(context),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  String _goalNote(GoalProgress progress, {required bool emergency}) {
    if (progress.reached) {
      return 'وصلت للهدف.';
    }
    final List<String> parts = <String>[];
    if (progress.projectedDate != null && progress.monthsToTarget != null) {
      parts.add('هتوصل في ${monthLabel(progress.projectedDate!)}');
    }
    if (progress.requiredMonthly != null) {
      parts.add('محتاج ${formatMoney(progress.requiredMonthly!)} شهريًا للموعد');
    }
    if (emergency) {
      parts.add(progress.coverageMonths == null
          ? 'التغطية محتاجة شهر كامل من المصروف الأساسي'
          : 'بيغطي ${progress.coverageMonths!.toStringAsFixed(1)} شهر من الأساسي');
    }
    if (parts.isEmpty) {
      return 'محتاج إيداع شهري عشان نقول هتوصل امتى.';
    }
    return parts.join(' · ');
  }

  Widget _footnote(BuildContext context) => Text(
        'كل الأرقام من معاملاتك المسجلة في التطبيق. التطبيق مابيوصلش لحسابك '
        'ومابيحوّلش فلوس — بيقرا رسايلك، والإيداع بيتعرف عليه لما تحوّله إنت.',
        key: const Key('budget-footnote'),
        style: TextStyle(
          fontSize: 10,
          height: 1.5,
          color: AppColors.secondaryText(context),
        ),
      );

  // ---- عناصر مشتركة ----

  Widget _card(
    BuildContext context, {
    required Key key,
    required Widget child,
  }) =>
      Container(
        key: key,
        // نفس كارت التصميم: مسافة 12 تحت، حشو 16، زاوية AppRadius.card،
        // وحد outlineVariant — الشاشة دي كانت لسه بالقياسات القديمة بعد ما
        // مسار الميزانيات شال الصفحة القديمة اللي كانت متظبّطة.
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surfaceContainerLow,
          borderRadius: BorderRadius.circular(AppRadius.card),
          border: Border.all(
              color: Theme.of(context).colorScheme.outlineVariant),
        ),
        child: child,
      );

  Widget _sectionTitle(BuildContext context, String title) => Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Text(
          title,
          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
        ),
      );

  Widget _sectionHeader(BuildContext context, String title, String trailing) =>
      Row(
        children: <Widget>[
          Expanded(
            child: Text(
              title,
              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
            ),
          ),
          Text(
            trailing,
            style: TextStyle(
              fontSize: 11,
              color: AppColors.secondaryText(context),
            ),
          ),
        ],
      );
}
