// تاب التحليلات: الهيدر والحلقة والترتيب ومقارنة الشهور، كلهم من نفس الفترة.
// اتقال من lib/main.dart في بند ٥٦ مرحلة ٧ كودجت مستقلة بباراميترات صريحة بدل
// ما يقرا حقول الـState.
import 'package:flutter/material.dart';

import 'analytics_breakdown.dart';
import 'analytics_range.dart';
import 'analytics_tools.dart';
import 'categories.dart';
import 'design_tokens.dart';
import 'instalments.dart';
import 'month_compare.dart';
import 'period_selector.dart';
import 'period_summary_card.dart';
import 'planning_card.dart';
import 'spend_distribution_card.dart';
import 'spending.dart';
import 'tracks/budgets/budget_rules.dart' as budget_rules;

class AnalyticsTab extends StatelessWidget {
  const AnalyticsTab({
    super.key,
    required this.analyticsRange,
    required this.transactions,
    required this.accountSyncRunning,
    required this.plans,
    required this.subscriptions,
    required this.accounts,
    required this.budgets,
    required this.dismissedSubs,
    required this.onRangeChanged,
    required this.onOpenBills,
    required this.onOpenForecast,
    required this.onOpenCalendar,
    required this.onOpenBudgets,
    required this.onOpenSubscriptions,
  });

  final AnalyticsRange analyticsRange;
  final List<Map<String, dynamic>> transactions;
  final bool accountSyncRunning;
  final List<InstalmentPlan> plans;
  final List<Map<String, dynamic>> subscriptions;
  final List<Map<String, dynamic>> accounts;
  final List<budget_rules.BudgetLimit> budgets;
  final Set<String> dismissedSubs;
  final ValueChanged<AnalyticsRange> onRangeChanged;
  final VoidCallback onOpenBills;
  final VoidCallback onOpenForecast;
  final VoidCallback onOpenCalendar;
  final VoidCallback onOpenBudgets;
  final VoidCallback onOpenSubscriptions;

  @override
  Widget build(BuildContext context) {
    // قسم التحليلات كله بيتكلم عن الفترة اللي المستخدم اختارها من الشريط
    // فوق، بنفس التصنيفات اللي في categories.dart. الهيدر والحلقة والترتيب
    // بيتحسبوا من نفس الفترة ونفس الإجمالي، فالرقم اللي في الهيدر هو نفسه
    // اللي في الحلقة. قبل كده الحلقة كانت بتلمّ كل تصنيف بعد التالت في
    // «أخرى»، فكانت بتقول 55% والصف تحتها يقول 51% لنفس التصنيف.
    // قواعد الصرف في spending.dart: خصومات الفترة، والتحويل بين حساباتك مش
    // منها. نفس الدالة بتغذّي الهيدر والحلقة والترتيب.
    final DateTime now = analyticsNow();
    final DateRange range = resolveAnalyticsRange(analyticsRange, now);
    final PeriodTotals totals = periodTotals(transactions, range);
    // عدد الحركات بيفرّق بين فترة فاضية وفترة كلها تحويلات بين حساباتك،
    // والاتنين أرقامهم صفر. الشاشة بتقول أي واحدة فيهم.
    final int movements = countInRange(transactions, range);
    final List<Map<String, dynamic>> rangeDebits = spendingTransactionsIn(
      transactions,
      range,
    );
    final Map<String, double> spend = spendingByCategoryIn(
      transactions,
      range,
    );
    final List<AppCategory> slices =
        kCategories.where((AppCategory c) => (spend[c.id] ?? 0) > 0).toList()
          ..sort(
            (AppCategory a, AppCategory b) =>
                (spend[b.id] ?? 0).compareTo(spend[a.id] ?? 0),
          );
    final List<double> amounts = <double>[
      for (final AppCategory c in slices) spend[c.id] ?? 0,
    ];
    final double totalCat = amounts.fold(0.0, (double s, double v) => s + v);

    // نفس تقريب الصفوف اللي تحت: (المبلغ / الإجمالي * 100).round()، عشان
    // الرقم اللي في اللجند يطابق الرقم اللي في القائمة بالحرف.
    // النسب بتتوزّع بنفس طريقة تقريب الصفوف، فبتجمع 100 بالظبط زي ما كانت.
    final List<int> percents = roundedPercents(amounts);

    // مفتاح للقايمة: اختبار المصفوفة بيلفّ لحد كارت الميزانيات، ومحتاج
    // Scrollable معيّن يلفّه بدل ما يخمّن واحد من الشاشة.
    return ListView(
      key: const Key('analytics-list'),
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
      children: [
        PeriodSelector(
          range: analyticsRange,
          transactions: transactions,
          now: now,
          onChanged: onRangeChanged,
        ),
        const SizedBox(height: 10),
        PeriodSummaryCard(
          totals: totals,
          movements: movements,
          accountSyncRunning: accountSyncRunning,
        ),
        const SizedBox(height: 14),
        PlanningCard(
          budgets: budgets,
          transactions: transactions,
          dismissedSubs: dismissedSubs,
          savedSubs: subscriptions,
          onOpenBudgets: onOpenBudgets,
          onOpenSubscriptions: onOpenSubscriptions,
        ),
        const SizedBox(height: 14),
        CommitmentsSection(
          plans: plans,
          subscriptions: subscriptions,
          accounts: accounts,
          transactions: transactions,
          onOpenBills: onOpenBills,
          onOpenForecast: onOpenForecast,
          onOpenCalendar: onOpenCalendar,
        ),
        const SizedBox(height: 22),
        SectionHeader(title: 'تحليل المصاريف'),
        const SizedBox(height: 4),
        Text(
          '${analyticsRange.labelAr} — توزيع إجمالي الخصومات قبل خصم الاستردادات والكاش باك',
          key: const Key('analytics-spend-subtitle'),
          style: TextStyle(fontSize: 11, color: Theme.of(context).hintColor),
        ),
        const SizedBox(height: 12),
        SpendDistributionCard(
          slices: slices,
          percents: percents,
          totalCat: totalCat,
        ),
        const SizedBox(height: 18),
        // الترتيب التنازلي تحت الحلقة، مش بدالها.
        SectionHeader(title: 'المصاريف بالترتيب'),
        const SizedBox(height: 10),
        AnalyticsBreakdown(transactions: rangeDebits),
        const SizedBox(height: 22),
        // مقارنة الشهور بتفضل شهرية بطبيعتها: بتقارن شهور كاملة ببعض، وفيها
        // اختيار ٣ أو ٤ أو ٦ شهور. تحويلها لأسبوع محتاج قواعد جديدة (يعني
        // إيه «٣ شهور» لما الفترة أسبوع؟)، فبتفضل زي ما هي، بس بعنوان وسطر
        // بيقولوا ده بصراحة. السكوت هنا هو اللي كان بيخلي الهيدر يقول «أمس»
        // والكارت تحته يقول «صافي ديسمبر» من غير ما حد يفهم ليه.
        SectionHeader(title: 'مقارنة الشهور'),
        const SizedBox(height: 4),
        Text(
          'مقارنة شهرية كاملة، مش بتتأثر بالفترة المختارة فوق.',
          key: const Key('analytics-month-compare-note'),
          style: TextStyle(fontSize: 11, color: Theme.of(context).hintColor),
        ),
        const SizedBox(height: 10),
        MonthCompareCard(transactions: transactions, now: now),
        const SizedBox(height: 22),
      ],
    );
  }
}
