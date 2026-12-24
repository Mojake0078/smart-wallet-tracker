// قواعد الميزانية اللي كانت متأكدة في test/budgets_test.dart، متكتوبة على
// قواعد المسار الجديد (tracks/budgets/budget_rules.dart).
//
// القديم والجديد بيتفقوا في الحاجات دي: تصنيف واحد لكل حد، الصف اللي مالهوش
// تصنيف مش داخل في أي ميزانية وبيتقال عدده، اللي عدّى حدّه بيطلع الأول، حد
// على تصنيف مش موجود مابيدورش على «أخرى»، الشهر اللي فات مش داخل، والدخل
// والحركة المحايدة مش مصروف.
//
// الفرق المقصود الوحيد: حد التصنيف الأم بيغطي فروعه. «أكل» بحد 1000 ومصروف
// 600 أكل + 900 مطاعم = عدّى الحد بـ500، لأن المطاعم تحت الأكل. ده تصميم
// المسار الجديد، والشاشة بتعرض المصروفين تحت بعض عشان الرقم يبان من إيه.
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/tracks/budgets/budget_rules.dart';

Map<String, dynamic> tx(
  String category,
  double amount, {
  String type = 'debit',
  int day = 5,
  String title = 'متجر',
}) =>
    <String, dynamic>{
      'title': title,
      'type': type,
      'amount': amount,
      'category': category,
      'received_at': '2026-12-${day.toString().padLeft(2, '0')}T20:00:00.000',
    };

void main() {
  final DateTime now = DateTime(2026, 12, 15);

  test('حد «أكل» بيغطي فروعه، والمطاعم بتتحسب جواه', () {
    final List<Map<String, dynamic>> rows = <Map<String, dynamic>>[
      tx('food', 600),
      tx('restaurants', 900),
      tx('other', 200),
    ];
    final List<BudgetRow> roots = budgetRows(
      const <BudgetLimit>[
        BudgetLimit(categoryId: 'food', monthlyLimit: 1000),
      ],
      rows,
      now: now,
    );
    final BudgetRow food = roots.firstWhere((BudgetRow r) => r.category.id == 'food');
    expect(food.limit, 1000);
    expect(food.spentOwn, 600);
    expect(food.spentTotal, 1500, reason: 'الأكل + المطاعم');
    expect(food.over, isTrue);
    expect(food.remaining, -500);
    expect(food.children.single.category.id, 'restaurants');
    expect(food.children.single.limit, 0, reason: 'المطاعم مالهاش حد لوحدها');
  });

  test('صف من غير تصنيف مابيتحسبش في أي ميزانية وبيتقال عدده', () {
    final List<Map<String, dynamic>> rows = <Map<String, dynamic>>[
      tx('', 700),
      tx('   ', 300),
      tx('food', 100),
    ];
    expect(uncategorizedRows(rows, now: now).length, 2);

    final Map<String, double> spent =
        budgetSpendingByCategory(rows, now: now);
    expect(spent['food'], 100);
    expect(spent['other'], isNull,
        reason: 'الصف الفاضي مابيروحش لـ«أخرى»');

    final List<BudgetRow> roots = budgetRows(
      const <BudgetLimit>[
        BudgetLimit(categoryId: 'food', monthlyLimit: 1000),
        BudgetLimit(categoryId: 'other', monthlyLimit: 1000),
      ],
      rows,
      now: now,
    );
    for (final BudgetRow row in roots) {
      expect(row.spentOwn, isNot(700));
      expect(row.spentOwn, isNot(300));
    }
    expect(
      roots.firstWhere((BudgetRow r) => r.category.id == 'other').spentOwn,
      0,
    );
  });

  test('اللي عدّى حدّه بيطلع الأول', () {
    final List<Map<String, dynamic>> rows = <Map<String, dynamic>>[
      tx('food', 600),
      tx('health', 1200),
    ];
    final List<BudgetRow> roots = budgetRows(
      const <BudgetLimit>[
        BudgetLimit(categoryId: 'food', monthlyLimit: 1000),
        BudgetLimit(categoryId: 'health', monthlyLimit: 1000),
      ],
      rows,
      now: now,
    );
    expect(roots.first.category.id, 'health');
    expect(roots.first.over, isTrue);
    expect(roots.last.over, isFalse);
  });

  test('حد على تصنيف مش موجود مابيدورش على «أخرى»', () {
    final List<Map<String, dynamic>> rows = <Map<String, dynamic>>[
      tx('other', 400),
    ];
    final List<BudgetRow> roots = budgetRows(
      const <BudgetLimit>[
        BudgetLimit(categoryId: 'deleted-custom', monthlyLimit: 100),
      ],
      rows,
      now: now,
    );
    // «أخرى» بيظهر بس عشان عليه مصروف، ومفيش عليه حد: حد التصنيف المحذوف
    // ماتنقلش له.
    final BudgetRow other =
        roots.firstWhere((BudgetRow r) => r.category.id == 'other');
    expect(other.spentOwn, 400);
    expect(other.limit, 0);
    expect(other.effectiveLimit, 0);
    expect(
      roots.any((BudgetRow r) => r.effectiveLimit == 100),
      isFalse,
      reason: 'حد تصنيف محذوف مابيتنقلش لتصنيف تاني',
    );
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
    final List<BudgetRow> roots = budgetRows(
      const <BudgetLimit>[
        BudgetLimit(categoryId: 'food', monthlyLimit: 1000),
      ],
      rows,
      now: now,
    );
    expect(roots.single.spentOwn, 100);
  });

  test('الدخل والحركة المحايدة مش مصروف', () {
    final List<Map<String, dynamic>> rows = <Map<String, dynamic>>[
      tx('food', 500, type: 'credit'),
      tx('food', 300, type: 'transfer'),
      tx('food', 200),
    ];
    final List<BudgetRow> roots = budgetRows(
      const <BudgetLimit>[
        BudgetLimit(categoryId: 'food', monthlyLimit: 1000),
      ],
      rows,
      now: now,
    );
    expect(roots.single.spentOwn, 200);
  });

  test('حصيلة الحدود: كام تصنيف عليه حد وكام جوّه الحد', () {
    final List<Map<String, dynamic>> rows = <Map<String, dynamic>>[
      tx('food', 600),
      tx('health', 1200),
    ];
    final BudgetHealth health = budgetHealth(
      const <BudgetLimit>[
        BudgetLimit(categoryId: 'food', monthlyLimit: 1000),
        BudgetLimit(categoryId: 'health', monthlyLimit: 1000),
        BudgetLimit(categoryId: 'coffee', monthlyLimit: 0),
      ],
      rows,
      now: now,
    );
    expect(health.budgeted, 2, reason: 'حد صفر مش ميزانية');
    expect(health.within, 1);
    expect(health.over, 1);
  });

  test('مفيش حدود خالص: الحصيلة صفر مش خطأ', () {
    final BudgetHealth health = budgetHealth(
      const <BudgetLimit>[],
      const <Map<String, dynamic>>[],
      now: now,
    );
    expect(health.budgeted, 0);
    expect(health.within, 0);
    expect(health.over, 0);
  });
}
