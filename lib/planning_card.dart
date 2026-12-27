// كارت الميزانيات والاشتراكات في شاشة التحليلات. اتقال من lib/main.dart في
// بند ٥٦ مرحلة ٧ كودجت مستقلة بباراميترات صريحة بدل ما يقرأ حقول الـState.
import 'package:flutter/material.dart';

import 'app_colors.dart';
import 'design_tokens.dart';
import 'subscriptions.dart';
import 'tracks/budgets/budget_rules.dart' as budget_rules;

class PlanningCard extends StatelessWidget {
  const PlanningCard({
    super.key,
    required this.budgets,
    required this.transactions,
    required this.dismissedSubs,
    required this.savedSubs,
    required this.onOpenBudgets,
    required this.onOpenSubscriptions,
  });

  final List<budget_rules.BudgetLimit> budgets;
  final List<Map<String, dynamic>> transactions;
  final Set<String> dismissedSubs;
  final List<Map<String, dynamic>> savedSubs;
  final VoidCallback onOpenBudgets;
  final VoidCallback onOpenSubscriptions;

  @override
  Widget build(BuildContext context) {
  // نفس قواعد شاشة الميزانيات (tracks/budgets) عشان الرقم هنا والرقم هناك
  // مايختلفوش: مصدر واحد للحساب.
  final budget_rules.BudgetHealth health = budget_rules.budgetHealth(
    budgets,
    transactions,
    now: DateTime.now(),
  );
  final int over = health.over;
  final List<SubscriptionSuggestion> suggestions = detectSubscriptions(
    transactions,
    dismissed: dismissedSubs,
  );
  return Container(
    padding: const EdgeInsets.all(20),
    decoration: BoxDecoration(
      color: Theme.of(context).colorScheme.surfaceContainerLow,
      borderRadius: BorderRadius.circular(AppRadius.card),
      border: Border.all(color: Theme.of(context).colorScheme.outlineVariant),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Row(
          children: <Widget>[
            const Expanded(
              child: Text(
                'ميزانيات واشتراكات',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
            TextButton(
              key: const Key('analytics-open-budgets'),
              onPressed: onOpenBudgets,
              child: Text(budgets.isEmpty ? 'حدّد ميزانية' : 'الميزانيات'),
            ),
          ],
        ),
        // الميزانية في التطبيق متعرّفة على الشهر، والاشتراك بيتجدد شهري،
        // فالكارت ده مابيتحركش مع الفترة اللي فوق. السطر ده بيقولها بدل ما
        // حد يفكر إن الرقم غلط.
        Text(
          'شهري، مش بيتأثر بالفترة المختارة فوق.',
          key: const Key('analytics-planning-note'),
          style: TextStyle(
            fontSize: 11,
            color: AppColors.secondaryText(context),
          ),
        ),
        const SizedBox(height: 4),
        Text(
          health.budgeted == 0
              ? 'مفيش ميزانية محددة. الميزانية لتصنيف واحد، والمصروف بيتحسب عليه هو بس.'
              : (over == 0
                    ? '${health.budgeted} ميزانية، كلها في الحد.'
                    : '$over من ${health.budgeted} ميزانية عدّت الحد.'),
          key: const Key('analytics-budget-summary'),
          style: TextStyle(
            fontSize: 12,
            color: AppColors.secondaryText(context),
          ),
        ),
        const SizedBox(height: 6),
        Row(
          children: <Widget>[
            Expanded(
              child: Text(
                suggestions.isEmpty
                    ? (savedSubs.isEmpty
                          ? 'مفيش اشتراكات مثبتة.'
                          : '${savedSubs.length} اشتراك مثبّت.')
                    : '${suggestions.length} اشتراك محتمل من رسايلك.',
                key: const Key('analytics-subs-summary'),
                style: TextStyle(
                  fontSize: 12,
                  color: AppColors.secondaryText(context),
                ),
              ),
            ),
            TextButton(
              key: const Key('analytics-open-subscriptions'),
              onPressed: onOpenSubscriptions,
              child: const Text('الاشتراكات'),
            ),
          ],
        ),
      ],
    ),
  );
  }
}
