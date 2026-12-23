// صفحة الميزانيات: كل تصنيف وله حد شهري، والمصروف بيتحسب عليه هو بس.
import 'package:flutter/material.dart';

import 'app_colors.dart';
import 'app_icons.dart';
import 'design_tokens.dart';
import 'budgets.dart';
import 'categories.dart';
import 'money_format.dart';

class BudgetsPage extends StatefulWidget {
  const BudgetsPage({
    super.key,
    required this.budgets,
    required this.transactions,
    required this.onSave,
  });

  final List<CategoryBudget> budgets;
  final List<Map<String, dynamic>> transactions;

  /// بيحفظ ميزانية تصنيف (صفر = شيلها).
  final Future<void> Function(String categoryId, double monthlyLimit) onSave;

  @override
  State<BudgetsPage> createState() => _BudgetsPageState();
}

class _BudgetsPageState extends State<BudgetsPage> {
  late List<CategoryBudget> _budgets = List<CategoryBudget>.of(widget.budgets);

  List<AppCategory> get _expenseCategories => <AppCategory>[
        ...kCustomCategories,
        ...kCategories,
      ].where((AppCategory c) => c.kind == CategoryKind.expense).toList();

  Future<void> _edit(AppCategory category, {double? current}) async {
    final TextEditingController controller = TextEditingController(
        text: current == null ? '' : current.toStringAsFixed(0));
    final double? value = await showDialog<double>(
      context: context,
      builder: (BuildContext ctx) => AlertDialog(
        key: const Key('budget-dialog'),
        title: Text('ميزانية ${category.label}'),
        content: TextField(
          key: const Key('budget-amount'),
          controller: controller,
          keyboardType: TextInputType.number,
          textDirection: TextDirection.ltr,
          decoration: const InputDecoration(
            labelText: 'الحد الشهري',
            helperText: 'صفر أو فاضي = شيل الميزانية',
            border: OutlineInputBorder(),
          ),
        ),
        actions: <Widget>[
          TextButton(
            key: const Key('budget-cancel'),
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            key: const Key('budget-save'),
            onPressed: () {
              final double parsed =
                  double.tryParse(controller.text.replaceAll(',', '').trim()) ?? 0;
              Navigator.of(ctx).pop(parsed);
            },
            child: const Text('حفظ'),
          ),
        ],
      ),
    );
    if (value == null) return;
    await widget.onSave(category.id, value);
    setState(() {
      _budgets = <CategoryBudget>[
        for (final CategoryBudget b in _budgets)
          if (b.categoryId != category.id) b,
        if (value > 0)
          CategoryBudget(categoryId: category.id, monthlyLimit: value),
      ];
    });
  }

  Future<void> _add() async {
    final Set<String> taken = <String>{for (final CategoryBudget b in _budgets) b.categoryId};
    final List<AppCategory> available =
        _expenseCategories.where((AppCategory c) => !taken.contains(c.id)).toList();
    if (available.isEmpty) return;
    final AppCategory? picked = await showDialog<AppCategory>(
      context: context,
      builder: (BuildContext ctx) => SimpleDialog(
        key: const Key('budget-category-picker'),
        title: const Text('ميزانية لأي تصنيف؟'),
        children: <Widget>[
          for (final AppCategory category in available)
            SimpleDialogOption(
              key: Key('budget-pick-${category.id}'),
              onPressed: () => Navigator.of(ctx).pop(category),
              child: Row(
                children: <Widget>[
                  Icon(category.icon, size: 18, color: category.color),
                  const SizedBox(width: 8),
                  Text(category.label),
                ],
              ),
            ),
        ],
      ),
    );
    if (picked == null) return;
    await _edit(picked);
  }

  @override
  Widget build(BuildContext context) {
    final List<BudgetStatus> statuses =
        budgetStatuses(_budgets, widget.transactions);
    final BudgetSpending spending = budgetSpending(widget.transactions);
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        appBar: AppBar(title: const Text('ميزانية الشهر')),
        floatingActionButton: FloatingActionButton.extended(
          key: const Key('budget-add'),
          onPressed: _add,
          icon: const Icon(Icons.add),
          label: const Text('ميزانية'),
        ),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(AppSpace.screen, 16, AppSpace.screen, 96),
          children: <Widget>[
            if (statuses.isEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 30),
                child: Text(
                  'مفيش ميزانيات لسه. الميزانية بتتحدد لتصنيف واحد، والمصروف '
                  'بيتحسب على تصنيفه هو بس.',
                  key: const Key('budget-empty'),
                  style: TextStyle(color: AppColors.secondaryText(context)),
                ),
              ),
            for (final BudgetStatus status in statuses) ...<Widget>[
              Container(
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.surfaceContainerLow,
                  borderRadius: BorderRadius.circular(AppRadius.card),
                  border: Border.all(
                      color: Theme.of(context).colorScheme.outlineVariant),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        Icon(status.category.icon,
                            size: 18, color: status.category.color),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(status.category.label,
                              key: Key('budget-row-${status.category.id}'),
                              style:
                                  const TextStyle(fontWeight: FontWeight.bold)),
                        ),
                        Text(
                          '${formatMoney(status.spent, withCurrency: false)} / ${formatMoney(status.limit, withCurrency: false)}',
                          key: Key('budget-amount-${status.category.id}'),
                          textDirection: TextDirection.ltr,
                          style: TextStyle(
                              fontSize: 12,
                              color: status.over
                                  ? AppColors.debit(context)
                                  : AppColors.secondaryText(context)),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(AppRadius.pill),
                      child: LinearProgressIndicator(
                        value: status.ratio,
                        minHeight: 8,
                        backgroundColor: AppColors.secondaryText(context)
                            .withOpacity(0.15),
                        valueColor: AlwaysStoppedAnimation<Color>(
                            status.over
                                ? AppColors.debit(context)
                                : (status.ratio >= 0.8
                                    ? DesignTokens.of(context).warning
                                    : DesignTokens.of(context).chartIncome)),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: <Widget>[
                        Icon(
                          status.over
                              ? AppIcons.warning
                              : (status.ratio >= 0.8
                                  ? AppIcons.warning
                                  : AppIcons.checkCircle),
                          size: 16,
                          color: status.over
                              ? AppColors.debit(context)
                              : (status.ratio >= 0.8
                                  ? DesignTokens.of(context).warning
                                  : AppColors.credit(context)),
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            status.over
                                ? 'عدّيت الحد بـ${formatMoney(status.spent - status.limit, withCurrency: false)}'
                                : 'فاضل ${formatMoney(status.remaining, withCurrency: false)}'
                                    '${status.ratio >= 0.8 ? ' — قربت من الحد' : ' — داخل الحد'}',
                            style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: status.over
                                    ? AppColors.debit(context)
                                    : AppColors.secondaryText(context)),
                          ),
                        ),
                      ],
                    ),
                    Align(
                      alignment: AlignmentDirectional.centerEnd,
                      child: TextButton(
                        key: Key('budget-edit-${status.category.id}'),
                        onPressed: () =>
                            _edit(status.category, current: status.limit),
                        child: const Text('تعديل'),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            if (spending.uncategorizedCount > 0)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  '${spending.uncategorizedCount} صف من غير تصنيف مش داخل في أي ميزانية.',
                  key: const Key('budget-uncategorized'),
                  style: TextStyle(
                      fontSize: 11, color: AppColors.secondaryText(context)),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
