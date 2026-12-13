// الميزانيات: ميزانية تصنيف بتحسب تصنيفها هو بس، والصف اللي مالهوش تصنيف
// مابيتحسبش في أي ميزانية.
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/budgets.dart';

Map<String, dynamic> tx(String category, double amount,
        {String type = 'debit', int day = 5, String title = 'متجر'}) =>
    <String, dynamic>{
      'title': title,
      'type': type,
      'amount': amount,
      'category': category,
      'received_at': '2026-12-${day.toString().padLeft(2, '0')}T20:00:00.000',
    };

void main() {
  final DateTime now = DateTime(2026, 12, 15);

  test('الميزانية بتحسب تصنيفها بس', () {
    final List<Map<String, dynamic>> rows = <Map<String, dynamic>>[
      tx('food', 600),
      tx('restaurants', 900),
      tx('', 500), // مالهوش تصنيف
      tx('other', 200),
    ];
    final List<BudgetStatus> statuses = budgetStatuses(
      const <CategoryBudget>[
        CategoryBudget(categoryId: 'food', monthlyLimit: 1000),
      ],
      rows,
      now: now,
    );
    expect(statuses.length, 1);
    expect(statuses.single.spent, 600, reason: 'المطاعم مش داخلة في ميزانية الأكل');
    expect(statuses.single.remaining, 400);
    expect(statuses.single.over, isFalse);
  });

  test('صف من غير تصنيف مابيتحسبش في أي ميزانية', () {
    final List<Map<String, dynamic>> rows = <Map<String, dynamic>>[
      tx('', 700),
      tx('   ', 300),
    ];
    final BudgetSpending spending = budgetSpending(rows, now: now);
    expect(spending.uncategorizedCount, 2);
    expect(spending.byCategory, isEmpty);

    final List<BudgetStatus> statuses = budgetStatuses(
      const <CategoryBudget>[
        CategoryBudget(categoryId: 'food', monthlyLimit: 1000),
        CategoryBudget(categoryId: 'other', monthlyLimit: 1000),
      ],
      rows,
      now: now,
    );
    for (final BudgetStatus status in statuses) {
      expect(status.spent, 0, reason: 'مفيش ميزانية بتاخد صف مالوش تصنيف');
    }
  });

  test('اللي عدّى حدّه بيطلع الأول', () {
    final List<Map<String, dynamic>> rows = <Map<String, dynamic>>[
      tx('food', 600),
      tx('restaurants', 1200),
    ];
    final List<BudgetStatus> statuses = budgetStatuses(
      const <CategoryBudget>[
        CategoryBudget(categoryId: 'food', monthlyLimit: 1000),
        CategoryBudget(categoryId: 'restaurants', monthlyLimit: 1000),
      ],
      rows,
      now: now,
    );
    expect(statuses.first.category.id, 'restaurants');
    expect(statuses.first.over, isTrue);
    expect(overBudget(statuses).length, 1);
  });

  test('ميزانية على تصنيف مش موجود مابتدورش على «أخرى»', () {
    final List<Map<String, dynamic>> rows = <Map<String, dynamic>>[
      tx('other', 400),
    ];
    final List<BudgetStatus> statuses = budgetStatuses(
      const <CategoryBudget>[
        CategoryBudget(categoryId: 'deleted-custom', monthlyLimit: 100),
      ],
      rows,
      now: now,
    );
    expect(statuses, isEmpty);
  });

  test('الشهر اللي فات مابيتحسبش', () {
    final List<Map<String, dynamic>> rows = <Map<String, dynamic>>[
      <String, dynamic>{
        'title': 'متجر',
        'type': 'debit',
        'amount': 900.0,
        'category': 'food',
        'received_at': '2026-11-20T20:00:00.000',
      },
      tx('food', 100),
    ];
    final List<BudgetStatus> statuses = budgetStatuses(
      const <CategoryBudget>[
        CategoryBudget(categoryId: 'food', monthlyLimit: 1000),
      ],
      rows,
      now: now,
    );
    expect(statuses.single.spent, 100);
  });

  test('الدخل والحركة المحايدة مش مصروف', () {
    final List<Map<String, dynamic>> rows = <Map<String, dynamic>>[
      tx('food', 500, type: 'credit'),
      tx('food', 300, type: 'transfer'),
      tx('food', 200),
    ];
    final List<BudgetStatus> statuses = budgetStatuses(
      const <CategoryBudget>[
        CategoryBudget(categoryId: 'food', monthlyLimit: 1000),
      ],
      rows,
      now: now,
    );
    expect(statuses.single.spent, 200);
  });
}
