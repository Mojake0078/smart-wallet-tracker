// ميزانية شهرية لكل تصنيف، والقاعدة اللي بتحسب المصروف عليها.
//
// قاعدتين مقصودتين:
//  ١. الميزانية بتخص تصنيف واحد بالمعرّف. مفيش تصنيف بيتحسب في ميزانية تانية
//     غير اللي اتعملت له، ومفيش ميزانية «عامة» بتلم الباقي.
//  ٢. الصف اللي مالهوش تصنيف خالص (العمود فاضي) مابيتحسبش في أي ميزانية.
//     ربطه بأي تصنيف كان هيبقى تخمين بيغيّر رقم فلوس.
//
// المصروف نفسه هو نفسه اللي في التحليلات: `spendingByCategory` من
// lib/spending.dart، فمفيش رقمين لنفس الحاجة في شاشتين.
import 'categories.dart';
import 'piastres.dart';
import 'spending.dart';

/// ميزانية تصنيف واحد في الشهر.
class CategoryBudget {
  const CategoryBudget({
    required this.categoryId,
    required this.monthlyLimit,
  });

  final String categoryId;
  final double monthlyLimit;
}

/// الحالة اللي الشاشة بتعرضها لتصنيف: الميزانية، المصروف، والباقي.
class BudgetStatus {
  const BudgetStatus({
    required this.category,
    required this.limit,
    required this.spent,
  });

  final AppCategory category;
  final double limit;
  final double spent;

  int get remainingPiastres => piastresFromPounds(limit) - piastresFromPounds(spent);
  double get remaining => poundsFromPiastres(remainingPiastres);
  bool get over => remainingPiastres < 0;

  /// نسبة الاستهلاك للسطر الملون. بتتحدد عند 1 عشان الشريط ما يطلعش بره.
  double get ratio => limit <= 0 ? 0 : (spent / limit).clamp(0.0, 1.0);
}

/// المصروف في الشهر لكل تصنيف، من غير الصفوف اللي مالهاش تصنيف.
///
/// [transactions] نفس اللي التحليلات بتقراها. الصف اللي عمود التصنيف فيه فاضي
/// بيتشال قبل الحساب، وبيترجع عدده في [uncategorizedCount] عشان الشاشة تقدر
/// تقول إن فيه صفوف مش داخلة في أي ميزانية بدل ما تسكت عنها.
class BudgetSpending {
  const BudgetSpending({required this.byCategory, required this.uncategorizedCount});

  final Map<String, double> byCategory;
  final int uncategorizedCount;
}

BudgetSpending budgetSpending(
  List<Map<String, dynamic>> transactions, {
  DateTime? now,
}) {
  final List<Map<String, dynamic>> spending =
      spendingTransactions(transactions, now: now);
  int uncategorized = 0;
  final Map<String, int> byCategory = <String, int>{};
  for (final Map<String, dynamic> tx in spending) {
    final String stored = (tx['category'] ?? '').toString().trim();
    if (stored.isEmpty) {
      uncategorized++;
      continue;
    }
    final String id = categoryFor(stored).id;
    byCategory[id] = (byCategory[id] ?? 0) + rowPoundsToPiastres(tx['amount']);
  }
  return BudgetSpending(
    byCategory: byCategory.map((id, amount) => MapEntry(id, poundsFromPiastres(amount))),
    uncategorizedCount: uncategorized,
  );
}

/// حالة كل ميزانية، مرتبة بالأخطر الأول (اللي عدّى حدّه، وبعده الأقرب للحد).
List<BudgetStatus> budgetStatuses(
  List<CategoryBudget> budgets,
  List<Map<String, dynamic>> transactions, {
  DateTime? now,
}) {
  final BudgetSpending spending = budgetSpending(transactions, now: now);
  final List<BudgetStatus> out = <BudgetStatus>[];
  for (final CategoryBudget budget in budgets) {
    final AppCategory category = categoryById(budget.categoryId);
    // تصنيف اتحذف أو معرّف مش معروف: ميزانيته مابتدورش على تصنيف تاني.
    // «أخرى» هو اللي بترجع له الدالة، ولو حسبناها هنا كانت ميزانية تصنيف
    // محذوف بقت بتلم مصروف «أخرى».
    if (category.id != budget.categoryId) continue;
    out.add(BudgetStatus(
      category: category,
      limit: budget.monthlyLimit,
      spent: spending.byCategory[category.id] ?? 0,
    ));
  }
  out.sort((BudgetStatus a, BudgetStatus b) {
    if (a.over != b.over) return a.over ? -1 : 1;
    return b.ratio.compareTo(a.ratio);
  });
  return out;
}

/// الميزانيات اللي عدّت حدّها في الشهر الحالي.
List<BudgetStatus> overBudget(List<BudgetStatus> statuses) =>
    statuses.where((BudgetStatus s) => s.over).toList();
