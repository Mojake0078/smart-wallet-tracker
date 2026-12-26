// اختبارات مسار الميزانيات والأهداف: بند لكل مجموعة، وكل رقم متحقق من
// مصدره (معاملة أو شهر كامل أو إيداع)، والسبب اللي الشاشة بتقوله.
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:smart_bank_tracker_egypt/money_storage.dart';
import 'package:smart_bank_tracker_egypt/tracks/budgets/budget_notifier.dart';
import 'package:smart_bank_tracker_egypt/tracks/budgets/budget_rules.dart';
import 'package:smart_bank_tracker_egypt/tracks/budgets/budget_store.dart';
import 'package:smart_bank_tracker_egypt/tracks/budgets/budget_sync.dart';
import 'package:smart_bank_tracker_egypt/tracks/budgets/budget_wiring.dart';
import 'package:smart_bank_tracker_egypt/piastres.dart';

/// معاملة بسيطة بالشكل اللي قاعدة البيانات بترجّعه.
Map<String, dynamic> tx({
  required int id,
  required double amount,
  required String type,
  required String category,
  required DateTime at,
  String title = 'شراء',
  String? counterparty,
}) => <String, dynamic>{
  'id': id,
  'amount': amount,
  'type': type,
  'category': category,
  'title': title,
  'counterparty': counterparty,
  'received_at': at.toIso8601String(),
  'created_at': at.toIso8601String(),
};

/// قاعدة بيانات في الذاكرة فيها جدول المعاملات اللي المخزن بيقرا منه.
///
/// العمود `amount` عدد صحيح بالقروش زي schema 20 بالظبط: المخزن بيقرا بـ
/// `queryPounds` وبيحوّل مرة واحدة، فلو العمود REAL الاختبار كان هيمشي على
/// شكل مش موجود في التطبيق.
Future<Database> memoryDb() async {
  sqfliteFfiInit();
  final Database db = await databaseFactoryFfi.openDatabase(
    inMemoryDatabasePath,
    options: OpenDatabaseOptions(
      version: 1,
      // كل اختبار بياخد قاعدة لوحده: قاعدة الذاكرة بتترجع بنفس المقبض لو
      // اتفتحت مرتين، فالاختبارات كانت بتشوف بيانات بعضها.
      singleInstance: false,
      onCreate: (Database db, int version) async {
        await db.execute('''
          CREATE TABLE transactions (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            title TEXT NOT NULL,
            type TEXT NOT NULL,
            amount INTEGER NOT NULL,
            category TEXT NOT NULL,
            counterparty TEXT,
            raw_sms TEXT,
            received_at TEXT,
            created_at TEXT NOT NULL
          )
        ''');
      },
    ),
  );
  return db;
}

Future<void> insertTx(Database db, Map<String, dynamic> row) async {
  await db.insert('transactions', <String, Object?>{
    'title': row['title'],
    'type': row['type'],
    'amount': piastresFromPounds(row['amount'] as num),
    'category': row['category'],
    'counterparty': row['counterparty'],
    'received_at': row['received_at'],
    'created_at': row['created_at'],
  });
}

void main() {
  final DateTime now = DateTime(2026, 12, 17, 12);

  group('١٩ ميزانية الفئة الفرعية', () {
    test('حد الفئة الأم بيغطي الفروع، والفرع ليه سقف جواه', () {
      final List<Map<String, dynamic>> rows = <Map<String, dynamic>>[
        tx(
          id: 1,
          amount: 400,
          type: 'debit',
          category: 'food',
          at: DateTime(2026, 12, 3),
        ),
        tx(
          id: 2,
          amount: 700,
          type: 'debit',
          category: 'restaurants',
          at: DateTime(2026, 12, 4),
        ),
        tx(
          id: 3,
          amount: 200,
          type: 'debit',
          category: 'coffee',
          at: DateTime(2026, 12, 5),
        ),
      ];
      final List<BudgetRow> tree = budgetRows(
        <BudgetLimit>[
          const BudgetLimit(categoryId: 'food', monthlyLimit: 1000),
          const BudgetLimit(categoryId: 'restaurants', monthlyLimit: 500),
        ],
        rows,
        now: now,
      );
      final BudgetRow food = tree.firstWhere(
        (BudgetRow r) => r.category.id == 'food',
      );
      expect(food.spentOwn, 400);
      expect(food.spentTotal, 1300);
      expect(food.effectiveLimit, 1000);
      expect(food.over, isTrue, reason: 'المصروف الشامل عدّى حد الأم');
      final BudgetRow restaurants = food.children.firstWhere(
        (BudgetRow r) => r.category.id == 'restaurants',
      );
      expect(restaurants.spentOwn, 700);
      expect(restaurants.over, isTrue);
      final BudgetRow coffee = food.children.firstWhere(
        (BudgetRow r) => r.category.id == 'coffee',
      );
      expect(coffee.limit, 0);
      expect(coffee.over, isFalse);
    });

    test('فئة فرعية من غير حد لوحدها بتظهر تحت أمها', () {
      final List<BudgetRow> tree = budgetRows(
        const <BudgetLimit>[],
        <Map<String, dynamic>>[
          tx(
            id: 1,
            amount: 120,
            type: 'debit',
            category: 'coffee',
            at: DateTime(2026, 12, 6),
          ),
        ],
        now: now,
      );
      expect(tree.length, 1);
      expect(tree.first.category.id, 'food');
      expect(tree.first.limit, 0);
      expect(tree.first.children.single.category.id, 'coffee');
    });

    test('إسناد الفئة الفرعية من اختيار المستخدم، مش من صف واحد', () {
      final List<Map<String, dynamic>> rows = <Map<String, dynamic>>[
        tx(
          id: 1,
          amount: 90,
          type: 'debit',
          category: 'restaurants',
          at: DateTime(2026, 12, 1),
          title: 'TALABAT',
        ),
        tx(
          id: 2,
          amount: 80,
          type: 'debit',
          category: 'restaurants',
          at: DateTime(2026, 12, 2),
          title: 'TALABAT',
        ),
        tx(
          id: 3,
          amount: 70,
          type: 'debit',
          category: 'food',
          at: DateTime(2026, 12, 3),
          title: 'TALABAT',
        ),
        tx(
          id: 4,
          amount: 60,
          type: 'debit',
          category: 'food',
          at: DateTime(2026, 12, 4),
          title: 'CARREFOUR',
        ),
      ];
      final List<SubcategorySuggestion> suggestions = subcategorySuggestions(
        rows,
        evidenceNeeded: 2,
      );
      expect(suggestions.length, 1, reason: 'كارفور ليه صف واحد بس، مش دليل');
      expect(suggestions.single.transactionId, 3);
      expect(suggestions.single.categoryId, 'restaurants');
      expect(suggestions.single.reason, contains('مطاعم'));
    });

    test('القاعدة المحفوظة بتحط الصف الجديد من غير دليل سابق', () {
      final List<Map<String, dynamic>> rows = <Map<String, dynamic>>[
        tx(
          id: 1,
          amount: 70,
          type: 'debit',
          category: 'food',
          at: DateTime(2026, 12, 3),
          title: 'TALABAT',
        ),
      ];
      final List<SubcategorySuggestion> suggestions = subcategorySuggestions(
        rows,
        rules: <SubcategoryRule>[
          SubcategoryRule(
            merchantKey: 'TALABAT',
            categoryId: 'restaurants',
            createdAt: DateTime(2026, 12, 1),
          ),
        ],
      );
      expect(suggestions.single.categoryId, 'restaurants');
    });
  });

  group('٢٠ أساسي مقابل كمالي', () {
    test('الكمالي والمصروف الأساسي بيتفصلوا، والنص بيبقى التوفير', () {
      final PrioritySplit split = prioritySplit(<Map<String, dynamic>>[
        tx(
          id: 1,
          amount: 3000,
          type: 'debit',
          category: 'rent',
          at: DateTime(2026, 12, 1),
        ),
        tx(
          id: 2,
          amount: 1000,
          type: 'debit',
          category: 'restaurants',
          at: DateTime(2026, 12, 2),
        ),
        tx(
          id: 3,
          amount: 500,
          type: 'debit',
          category: 'coffee',
          at: DateTime(2026, 12, 3),
        ),
      ], now: now);
      expect(split.essential, 3000);
      expect(split.luxury, 1500);
      expect(split.total, 4500);
      expect(split.halfLuxurySaving, 750);
      expect((split.luxuryShare * 100).round(), 33);
    });

    test('اختيار المستخدم بيغلب الافتراضي', () {
      final PrioritySplit split = prioritySplit(
        <Map<String, dynamic>>[
          tx(
            id: 1,
            amount: 1000,
            type: 'debit',
            category: 'restaurants',
            at: DateTime(2026, 12, 2),
          ),
        ],
        now: now,
        overrides: <String, SpendingPriority>{
          'restaurants': SpendingPriority.essential,
        },
      );
      expect(split.essential, 1000);
      expect(split.luxury, 0);
    });

    test('الحركة المحايدة مش مصروف ومابتظهرش في التقسيم', () {
      final PrioritySplit split = prioritySplit(<Map<String, dynamic>>[
        tx(
          id: 1,
          amount: 2000,
          type: 'transfer',
          category: 'transfers',
          at: DateTime(2026, 12, 2),
        ),
      ], now: now);
      expect(split.total, 0);
    });

    test('وسم المعاملة من الكماليات', () {
      final SpendingPriority label = priorityForTransaction(
        tx(
          id: 1,
          amount: 200,
          type: 'debit',
          category: 'travel',
          at: DateTime(2026, 12, 2),
        ),
      );
      expect(label, SpendingPriority.luxury);
      expect(label.labelAr, 'كمالي');
    });
  });

  group('٢٥ نسبة الادخار', () {
    test('(الدخل − المصروف + الاسترداد) ÷ الدخل', () {
      final List<SavingsRateRow> rates = savingsRates(
        <Map<String, dynamic>>[
          tx(
            id: 1,
            amount: 10000,
            type: 'credit',
            category: 'salary',
            at: DateTime(2026, 12, 1),
          ),
          tx(
            id: 2,
            amount: 6000,
            type: 'debit',
            category: 'rent',
            at: DateTime(2026, 12, 2),
          ),
          tx(
            id: 3,
            amount: 500,
            type: 'credit',
            category: 'refund',
            at: DateTime(2026, 12, 3),
            title: 'استرداد',
          ),
        ],
        now: now,
        months: 2,
      );
      expect(rates.first.month, DateTime(2026, 12, 1));
      expect(rates.first.income, 10000);
      expect(rates.first.expense, 6000);
      expect(rates.first.refund, 500);
      expect(rates.first.net, 4500);
      expect((rates.first.rate! * 100).round(), 45);
      expect(rates[1].rate, isNull, reason: 'شهر من غير دخل مالهوش نسبة');
    });

    test('المتوسط على الشهور اللي فيها دخل بس', () {
      final List<SavingsRateRow> rates = savingsRates(
        <Map<String, dynamic>>[
          tx(
            id: 1,
            amount: 1000,
            type: 'credit',
            category: 'salary',
            at: DateTime(2026, 12, 1),
          ),
          tx(
            id: 2,
            amount: 500,
            type: 'debit',
            category: 'rent',
            at: DateTime(2026, 12, 2),
          ),
          tx(
            id: 3,
            amount: 1000,
            type: 'credit',
            category: 'salary',
            at: DateTime(2026, 11, 1),
          ),
          tx(
            id: 4,
            amount: 800,
            type: 'debit',
            category: 'rent',
            at: DateTime(2026, 11, 2),
          ),
        ],
        now: now,
        months: 3,
      );
      final double? average = averageSavingsRate(rates);
      expect(average, isNotNull);
      expect((average! * 100).round(), 35, reason: '(50٪ + 20٪) ÷ 2');
    });
  });
  group('٢١ تنبيه قبل تعدية الحد', () {
    List<BudgetRow> treeWith(double limit, List<Map<String, dynamic>> rows) =>
        budgetRows(
          <BudgetLimit>[BudgetLimit(categoryId: 'food', monthlyLimit: limit)],
          rows,
          now: now,
        );

    test('٨٠٪ بتطلع تنبيه «قرّبت»، وعدّى الحد بيطلع «عدّيت»', () {
      final List<BudgetAlert> near = planBudgetAlerts(
        treeWith(1000, <Map<String, dynamic>>[
          tx(
            id: 1,
            amount: 850,
            type: 'debit',
            category: 'food',
            at: DateTime(2026, 12, 3),
          ),
        ]),
        now: now,
      );
      expect(near.single.kind, BudgetAlertKind.near);
      expect(budgetAlertBody(near.single), contains('فاضل 150.00'));

      final List<BudgetAlert> over = planBudgetAlerts(
        treeWith(1000, <Map<String, dynamic>>[
          tx(
            id: 1,
            amount: 1200,
            type: 'debit',
            category: 'food',
            at: DateTime(2026, 12, 3),
          ),
        ]),
        now: now,
      );
      expect(over.single.kind, BudgetAlertKind.over);
      expect(budgetAlertBody(over.single), contains('عدّيت الحد بـ200.00'));
    });

    test('المعدل الحالي بيقول اليوم اللي هتوصل فيه للحد', () {
      final List<BudgetAlert> alerts = planBudgetAlerts(
        treeWith(1000, <Map<String, dynamic>>[
          // ٣٠٠ جنيه في ٥ أيام = ٦٠ في اليوم، والحد بيخلص يوم ١٧.
          tx(
            id: 1,
            amount: 300,
            type: 'debit',
            category: 'food',
            at: DateTime(2026, 12, 5),
          ),
        ]),
        now: DateTime(2026, 12, 5, 12),
      );
      expect(alerts.single.kind, BudgetAlertKind.projected);
      expect(alerts.single.projectedDay, 17);
      expect(budgetAlertBody(alerts.single), contains('يوم 17'));
    });

    test('مفيش كلام عن المعدل قبل تلات أيام من الشهر', () {
      final List<BudgetAlert> alerts = planBudgetAlerts(
        treeWith(1000, <Map<String, dynamic>>[
          tx(
            id: 1,
            amount: 300,
            type: 'debit',
            category: 'food',
            at: DateTime(2026, 12, 2),
          ),
        ]),
        now: DateTime(2026, 12, 2, 12),
      );
      expect(alerts, isEmpty);
    });

    test('نسبة التنبيه بتتغيّر، والتنبيه مابيتكررش في نفس الشهر', () async {
      final Database db = await memoryDb();
      await insertTx(
        db,
        tx(
          id: 1,
          amount: 850,
          type: 'debit',
          category: 'food',
          at: DateTime(2026, 12, 3),
        ),
      );
      final BudgetStore store = BudgetStore(open: () async => db);
      await store.setLimit('food', 1000);
      // آخر الشهر: المعدل مابيعدّيش الحد، فالتنبيه الوحيد الممكن هو «قرّبت».
      final DateTime late = DateTime(2026, 12, 28, 12);
      await store.setAlertSetting('threshold', '0.9');
      final _FakeNotifier notifier = _FakeNotifier();
      final BudgetAlertResult quiet = await refreshBudgetAlerts(
        store: store,
        now: late,
        notifier: notifier,
      );
      expect(quiet.planned, isEmpty, reason: '٨٥٪ أقل من حد التنبيه ٩٠٪');

      await store.setAlertSetting('threshold', '0.8');
      final BudgetAlertResult first = await refreshBudgetAlerts(
        store: store,
        now: late,
        notifier: notifier,
      );
      expect(first.sent.length, 1);
      expect(first.sent.single.kind, BudgetAlertKind.near);
      final BudgetAlertResult second = await refreshBudgetAlerts(
        store: store,
        now: late,
        notifier: notifier,
      );
      expect(second.sent, isEmpty, reason: 'نفس التنبيه مابيتكررش في الشهر');
      expect(notifier.shown.length, 1);
      expect(notifier.shown.single.title, contains('أكل'));
      expect(notifier.shown.single.body, contains('فاضل 150.00'));
    });

    test('من غير إذن إشعارات، التنبيه بيتحسب ومابيتقال إنه اتبعت', () async {
      final Database db = await memoryDb();
      await insertTx(
        db,
        tx(
          id: 1,
          amount: 900,
          type: 'debit',
          category: 'food',
          at: DateTime(2026, 12, 3),
        ),
      );
      final BudgetStore store = BudgetStore(open: () async => db);
      await store.setLimit('food', 1000);
      final _FakeNotifier notifier = _FakeNotifier()..permission = false;
      final BudgetAlertResult result = await refreshBudgetAlerts(
        store: store,
        now: DateTime(2026, 12, 28, 12),
        notifier: notifier,
        askPermission: true,
      );
      expect(result.needsPermission, isTrue);
      expect(result.sent, isEmpty);
      expect(notifier.shown, isEmpty);
      expect(await store.sentAlertKeys(DateTime(2026, 12, 28)), isEmpty);
    });
  });

  group('٢٢ اقتراح حدود من البيانات', () {
    List<Map<String, dynamic>> threeMonths() => <Map<String, dynamic>>[
      // أغسطس: أول معاملة في التطبيق، عشان سبتمبر يبقى شهر كامل.
      tx(
        id: 90,
        amount: 5000,
        type: 'credit',
        category: 'salary',
        at: DateTime(2026, 8, 20),
      ),
      // سبتمبر، أكتوبر، نوفمبر كاملة، وديسمبر الشهر الحالي.
      tx(
        id: 1,
        amount: 300,
        type: 'debit',
        category: 'food',
        at: DateTime(2026, 9, 4),
      ),
      tx(
        id: 2,
        amount: 330,
        type: 'debit',
        category: 'food',
        at: DateTime(2026, 10, 4),
      ),
      tx(
        id: 3,
        amount: 330,
        type: 'debit',
        category: 'food',
        at: DateTime(2026, 11, 4),
      ),
      tx(
        id: 4,
        amount: 900,
        type: 'debit',
        category: 'food',
        at: DateTime(2026, 12, 4),
      ),
    ];

    test('المتوسط على الشهور الكاملة، والتقريب فوق لأقرب 50', () {
      final SuggestionSet set = suggestBudgetLimits(threeMonths(), now: now);
      expect(set.months.length, 3);
      final BudgetSuggestion food = set.rows.firstWhere(
        (BudgetSuggestion r) => r.categoryId == 'food',
      );
      expect(food.monthsUsed, 3);
      expect((food.average * 100).round(), 32000, reason: '320 في الشهر');
      expect(food.suggested, 350);
      expect(food.reason, contains('3 شهور'));
    });

    test('الشهر الحالي مش كامل ومابيدخلش الحساب', () {
      final SuggestionSet set = suggestBudgetLimits(threeMonths(), now: now);
      for (final CompleteMonth month in set.months) {
        expect(month.month.month, isNot(12));
      }
      final BudgetSuggestion food = set.rows.firstWhere(
        (BudgetSuggestion r) => r.categoryId == 'food',
      );
      expect(food.average, lessThan(900));
    });

    test('شهر واحد كامل مش كفاية، والسبب بيتقال', () {
      final SuggestionSet set = suggestBudgetLimits(<Map<String, dynamic>>[
        tx(
          id: 90,
          amount: 5000,
          type: 'credit',
          category: 'salary',
          at: DateTime(2026, 10, 2),
        ),
        tx(
          id: 1,
          amount: 300,
          type: 'debit',
          category: 'food',
          at: DateTime(2026, 11, 4),
        ),
        tx(
          id: 2,
          amount: 400,
          type: 'debit',
          category: 'food',
          at: DateTime(2026, 12, 4),
        ),
      ], now: now);
      expect(set.months.length, 1);
      expect(set.rows, isEmpty);
      expect(set.blockedReason, contains('محتاج 2 على الأقل'));
    });

    test('التصنيف اللي متوسطه صغير مالوش اقتراح، وليه سبب', () {
      final SuggestionSet set = suggestBudgetLimits(<Map<String, dynamic>>[
        tx(
          id: 90,
          amount: 5000,
          type: 'credit',
          category: 'salary',
          at: DateTime(2026, 9, 2),
        ),
        tx(
          id: 1,
          amount: 20,
          type: 'debit',
          category: 'coffee',
          at: DateTime(2026, 10, 4),
        ),
        tx(
          id: 2,
          amount: 20,
          type: 'debit',
          category: 'coffee',
          at: DateTime(2026, 11, 4),
        ),
      ], now: now);
      final BudgetSuggestion coffee = set.rows.firstWhere(
        (BudgetSuggestion r) => r.categoryId == 'coffee',
      );
      expect(coffee.hasSuggestion, isFalse);
      expect(coffee.reason, isNotNull);
    });

    test('الشهر اللي التطبيق اشتغل في نصه مش كامل', () {
      final SuggestionSet set = suggestBudgetLimits(<Map<String, dynamic>>[
        // أول معاملة ٢٠ نوفمبر: نوفمبر مش كامل، وأكتوبر مفيهوش حاجة.
        tx(
          id: 1,
          amount: 500,
          type: 'debit',
          category: 'food',
          at: DateTime(2026, 11, 20),
        ),
        tx(
          id: 2,
          amount: 500,
          type: 'debit',
          category: 'food',
          at: DateTime(2026, 12, 5),
        ),
      ], now: now);
      expect(set.months, isEmpty);
    });
  });

  group('٢٣ أهداف الادخار وإيداع تلقائي', () {
    final SavingsGoal goal = SavingsGoal(
      id: 1,
      name: 'سفرة',
      kind: GoalKind.savings,
      target: 6000,
      monthlyDeposit: 500,
      depositDay: 15,
      createdAt: DateTime(2026, 11, 10),
    );

    test('مواعيد الإيداع من أول الهدف لحد الشهر الحالي', () {
      final List<DateTime> due = depositDueDates(goal, now: now);
      expect(due.length, 2);
      expect(due.first, DateTime(2026, 11, 15));
      expect(due.last, DateTime(2026, 12, 15));
    });

    test('الإيداع بيتعرف عليه من معاملة بنفس المبلغ حوالين اليوم', () {
      final List<GoalDeposit> deposits = <GoalDeposit>[
        GoalDeposit(
          id: 1,
          goalId: 1,
          dueAt: DateTime(2026, 12, 15),
          amount: 500,
        ),
      ];
      final List<DepositMatch> matches = matchDeposits(
        deposits: deposits,
        transactions: <Map<String, dynamic>>[
          tx(
            id: 9,
            amount: 500,
            type: 'debit',
            category: 'savings',
            at: DateTime(2026, 12, 15),
            title: 'تحويل لمدخراتي',
          ),
        ],
        now: now,
      );
      expect(matches.single.transactionId, 9);
      expect(matches.single.reason, contains('15 ديسمبر'));
    });

    test('المبلغ الغلط أو التاريخ البعيد مابيتطابقش', () {
      final List<GoalDeposit> deposits = <GoalDeposit>[
        GoalDeposit(
          id: 1,
          goalId: 1,
          dueAt: DateTime(2026, 12, 15),
          amount: 500,
        ),
      ];
      final List<DepositMatch> wrongAmount = matchDeposits(
        deposits: deposits,
        transactions: <Map<String, dynamic>>[
          tx(
            id: 9,
            amount: 250,
            type: 'debit',
            category: 'savings',
            at: DateTime(2026, 12, 15),
          ),
        ],
        now: now,
      );
      expect(wrongAmount, isEmpty);
      final List<DepositMatch> wrongDay = matchDeposits(
        deposits: deposits,
        transactions: <Map<String, dynamic>>[
          tx(
            id: 9,
            amount: 500,
            type: 'debit',
            category: 'savings',
            at: DateTime(2026, 12, 4),
          ),
        ],
        now: now,
      );
      expect(wrongDay, isEmpty);
    });

    test('معاملة واحدة مابتدفعش إيداعين', () {
      final List<GoalDeposit> deposits = <GoalDeposit>[
        GoalDeposit(
          id: 1,
          goalId: 1,
          dueAt: DateTime(2026, 11, 15),
          amount: 500,
        ),
        GoalDeposit(
          id: 2,
          goalId: 1,
          dueAt: DateTime(2026, 12, 15),
          amount: 500,
        ),
      ];
      final List<DepositMatch> matches = matchDeposits(
        deposits: deposits,
        transactions: <Map<String, dynamic>>[
          tx(
            id: 9,
            amount: 500,
            type: 'debit',
            category: 'savings',
            at: DateTime(2026, 12, 15),
          ),
        ],
        now: now,
      );
      expect(matches.length, 1);
      expect(matches.single.deposit.id, 2);
    });

    test('التقدّم والموعد المتوقع من الإيداعات اللي اتعرف عليها', () {
      final GoalProgress progress = goalProgress(goal, <GoalDeposit>[
        GoalDeposit(
          id: 1,
          goalId: 1,
          dueAt: DateTime(2026, 11, 15),
          amount: 500,
          status: DepositStatus.matched,
          matchedTransactionId: 9,
        ),
        GoalDeposit(
          id: 2,
          goalId: 1,
          dueAt: DateTime(2026, 12, 15),
          amount: 500,
        ),
      ], now: now);
      expect(progress.saved, 500);
      expect(progress.matchedCount, 1);
      expect(progress.dueCount, 1);
      expect(progress.remaining, 5500);
      expect(progress.monthsToTarget, 11);
      expect(progress.projectedDate, DateTime(2027, 11, 1));
    });
  });

  group('٢٤ صندوق الطوارئ', () {
    final SavingsGoal fund = SavingsGoal(
      id: 2,
      name: 'صندوق الطوارئ',
      kind: GoalKind.emergency,
      target: 30000,
      monthlyDeposit: 1000,
      depositDay: 1,
      createdAt: DateTime(2026, 9, 1),
      openingBalance: 3000,
    );

    test('التغطية = الرصيد ÷ متوسط المصروف الأساسي', () {
      final GoalProgress progress = goalProgress(
        fund,
        const <GoalDeposit>[],
        now: now,
        essentialMonthlyAverage: 1500,
      );
      expect(progress.saved, 3000);
      expect(progress.coverageMonths, 2);
    });

    test('من غير شهر كامل، التغطية بتفضل غير محسوبة', () {
      final GoalProgress progress = goalProgress(
        fund,
        const <GoalDeposit>[],
        now: now,
      );
      expect(progress.coverageMonths, isNull);
    });

    test('متوسط الأساسي من الشهور الكاملة بس، والكمالي مابيدخلش', () {
      final double? average = essentialMonthlyAverage(<Map<String, dynamic>>[
        tx(
          id: 90,
          amount: 5000,
          type: 'credit',
          category: 'salary',
          at: DateTime(2026, 9, 2),
        ),
        tx(
          id: 1,
          amount: 1000,
          type: 'debit',
          category: 'rent',
          at: DateTime(2026, 10, 3),
        ),
        tx(
          id: 2,
          amount: 500,
          type: 'debit',
          category: 'restaurants',
          at: DateTime(2026, 10, 4),
        ),
        tx(
          id: 3,
          amount: 2000,
          type: 'debit',
          category: 'rent',
          at: DateTime(2026, 11, 3),
        ),
        tx(
          id: 4,
          amount: 500,
          type: 'debit',
          category: 'restaurants',
          at: DateTime(2026, 11, 4),
        ),
      ], now: now);
      expect(average, 1500, reason: '(1000 + 2000) ÷ 2، والكمالي بره الحساب');
    });
  });

  group('التوصيل: تنبيه بعد الاستيراد', () {
    test('رسالة بنك عدّت الحد بتطلّع تنبيه بعد الاستيراد', () async {
      final Database db = await memoryDb();
      final BudgetStore store = BudgetStore(open: () async => db);
      await store.setLimit('food', 1000);
      await insertTx(
        db,
        tx(
          id: 1,
          amount: 700,
          type: 'debit',
          category: 'food',
          at: DateTime(2026, 12, 2),
        ),
      );
      final _FakeNotifier notifier = _FakeNotifier();

      // قبل الاستيراد: ٧٠٪ في آخر الشهر، فالمعدل نفسه مابيوعدش بتعدية،
      // ومفيش تنبيه.
      final BudgetAlertResult before = await onBudgetsAfterImport(
        store: store,
        now: DateTime(2026, 12, 28, 12),
        notifier: notifier,
      );
      expect(before.sent, isEmpty);
      expect(notifier.shown, isEmpty);

      // الاستيراد: رسالة ١٥٠ جنيه نزّلت المصروف على ٨٥٪ من الحد.
      await insertTx(
        db,
        tx(
          id: 2,
          amount: 150,
          type: 'debit',
          category: 'food',
          at: DateTime(2026, 12, 21),
        ),
      );
      final BudgetAlertResult after = await onBudgetsAfterImport(
        store: store,
        now: DateTime(2026, 12, 29, 12),
        notifier: notifier,
      );
      expect(after.sent.length, 1);
      expect(after.sent.single.kind, BudgetAlertKind.near);
      expect(notifier.shown.single.title, contains('أكل'));
    });

    test('نفس التعدية مابتطلّعش تنبيه تاني', () async {
      final Database db = await memoryDb();
      final BudgetStore store = BudgetStore(open: () async => db);
      await store.setLimit('food', 1000);
      await insertTx(
        db,
        tx(
          id: 1,
          amount: 900,
          type: 'debit',
          category: 'food',
          at: DateTime(2026, 12, 20),
        ),
      );
      final _FakeNotifier notifier = _FakeNotifier();

      final BudgetAlertResult first = await onBudgetsAfterImport(
        store: store,
        now: DateTime(2026, 12, 28, 12),
        notifier: notifier,
      );
      expect(first.sent.length, 1);

      // رسالة تانية في نفس الشهر بنفس النوع: مفيش إشعار تاني.
      await insertTx(
        db,
        tx(
          id: 2,
          amount: 10,
          type: 'debit',
          category: 'food',
          at: DateTime(2026, 12, 22),
        ),
      );
      final BudgetAlertResult second = await onBudgetsAfterImport(
        store: store,
        now: DateTime(2026, 12, 29, 12),
        notifier: notifier,
      );
      expect(second.sent, isEmpty);
      // ونداء الفتح كمان مابيكررش.
      final BudgetAlertResult atStart = await onBudgetsAtStart(
        store: store,
        now: DateTime(2026, 12, 30, 12),
        notifier: notifier,
      );
      expect(atStart.sent, isEmpty);
      expect(notifier.shown.length, 1);
    });
  });

  group('المخزن', () {
    test('الحدود والأولويات والتنبيهات والأهداف بتتحفظ وتترجع', () async {
      final Database db = await memoryDb();
      final BudgetStore store = BudgetStore(open: () async => db);
      await store.setLimit('food', 1500);
      await store.setLimit('coffee', 200);
      await store.setLimit('coffee', 0);
      final List<BudgetLimit> limits = await store.limits();
      expect(limits.length, 1);
      expect(limits.single.categoryId, 'food');
      expect(limits.single.monthlyLimit, 1500);
      // التخزين قروش بعدد صحيح: ١٥٠٠ جنيه = ١٥٠٠٠٠ قرش.
      final List<Map<String, Object?>> raw = await db.query('category_budgets');
      expect(raw.single['monthly_limit'], 150000);
      expect(raw.single['monthly_limit'], isA<int>());

      await store.setPriority('travel', SpendingPriority.essential);
      final Map<String, SpendingPriority> priorities = await store.priorities();
      expect(priorities['travel'], SpendingPriority.essential);

      await store.markAlertSent('food|near|2026-12', now);
      final Set<String> sent = await store.sentAlertKeys(now);
      expect(sent.contains('food|near|2026-12'), isTrue);
      expect(await store.sentAlertKeys(DateTime(2026, 11, 1)), isEmpty);

      final int id = await store.saveGoal(
        SavingsGoal(
          name: 'لابتوب',
          kind: GoalKind.savings,
          target: 40000,
          monthlyDeposit: 2000,
          depositDay: 5,
          createdAt: now,
        ),
      );
      expect(id, greaterThan(0));
      final List<SavingsGoal> goals = await store.goals();
      expect(goals.single.name, 'لابتوب');
      expect(goals.single.depositDay, 5);
      final List<Map<String, Object?>> rawGoal = await db.query(
        'savings_goals',
      );
      expect(rawGoal.single['target'], 4000000);
      expect(rawGoal.single['monthly_deposit'], 200000);

      await store.addDeposit(
        GoalDeposit(goalId: id, dueAt: DateTime(2026, 12, 5), amount: 2000),
      );
      await store.addDeposit(
        GoalDeposit(goalId: id, dueAt: DateTime(2026, 12, 5), amount: 2000),
      );
      final List<GoalDeposit> deposits = await store.deposits();
      expect(deposits.length, 1, reason: 'نفس الإيداع مابيتكررش');
    });

    test('ميزانية وهدف اتحددوا قبل الترقية بيقروا نفس الرقم بعدها', () async {
      // قاعدة بشكل schema 19: أعمدة الفلوس REAL وبالجنيه، زي أي جهاز قبل
      // الترقية. المطلوب إن الرقم اللي المستخدم حطّه يفضل هو هو بعد
      // migrateLedgerToPiastres، والتخزين يبقى قروش.
      sqfliteFfiInit();
      final Database old = await databaseFactoryFfi.openDatabase(
        inMemoryDatabasePath,
        options: OpenDatabaseOptions(
          version: 19,
          singleInstance: false,
          onCreate: (Database db, int version) async {
            await db.execute('''
              CREATE TABLE category_budgets (
                category_id TEXT PRIMARY KEY,
                monthly_limit REAL NOT NULL,
                updated_at TEXT
              )
            ''');
            await db.execute('''
              CREATE TABLE savings_goals (
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                name TEXT NOT NULL,
                kind TEXT NOT NULL,
                target REAL NOT NULL,
                monthly_deposit REAL NOT NULL,
                deposit_day INTEGER NOT NULL,
                target_date TEXT,
                opening_balance REAL NOT NULL DEFAULT 0,
                archived INTEGER NOT NULL DEFAULT 0,
                created_at TEXT NOT NULL
              )
            ''');
            await db.execute('''
              CREATE TABLE savings_deposits (
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                goal_id INTEGER NOT NULL,
                due_at TEXT NOT NULL,
                amount REAL NOT NULL,
                status TEXT NOT NULL,
                matched_transaction_id INTEGER,
                matched_at TEXT,
                note TEXT,
                UNIQUE(goal_id, due_at)
              )
            ''');
            await db.execute('''
              CREATE TABLE transactions (
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                title TEXT NOT NULL,
                type TEXT NOT NULL,
                amount REAL NOT NULL,
                category TEXT NOT NULL,
                counterparty TEXT,
                raw_sms TEXT,
                received_at TEXT,
                created_at TEXT NOT NULL
              )
            ''');
          },
        ),
      );
      await old.insert('category_budgets', <String, Object?>{
        'category_id': 'food',
        'monthly_limit': 1500.0,
      });
      await old.insert('savings_goals', <String, Object?>{
        'name': 'سفرة',
        'kind': 'savings',
        'target': 6000.0,
        'monthly_deposit': 500.0,
        'deposit_day': 15,
        'opening_balance': 250.0,
        'created_at': DateTime(2026, 11, 1).toIso8601String(),
      });
      await old.insert('transactions', <String, Object?>{
        'title': 'سوبر ماركت',
        'type': 'debit',
        'amount': 850.5,
        'category': 'food',
        'received_at': DateTime(2026, 12, 3).toIso8601String(),
        'created_at': DateTime(2026, 12, 3).toIso8601String(),
      });

      await old.transaction((Transaction txn) => migrateLedgerToPiastres(txn));

      final List<Map<String, Object?>> rawBudget = await old.query(
        'category_budgets',
      );
      expect(
        rawBudget.single['monthly_limit'],
        150000,
        reason: 'التخزين بقى قروش بعدد صحيح',
      );
      expect(rawBudget.single['monthly_limit'], isA<int>());
      expect((await old.query('savings_goals')).single['target'], 600000);

      final BudgetStore store = BudgetStore(open: () async => old);
      final List<BudgetLimit> limits = await store.limits();
      expect(
        limits.single.monthlyLimit,
        1500,
        reason: 'نفس الرقم اللي المستخدم حطّه قبل الترقية',
      );
      final List<SavingsGoal> goals = await store.goals();
      expect(goals.single.target, 6000);
      expect(goals.single.monthlyDeposit, 500);
      expect(goals.single.openingBalance, 250);

      // والحد لسه بيغطي مصروفه بعد الترقية: ٨٥٠٫٥٠ من ١٥٠٠.
      final List<BudgetRow> rows = budgetRows(
        limits,
        await store.transactions(),
        now: now,
      );
      expect(rows.single.spentTotal, 850.5);
      expect(rows.single.over, isFalse);
      expect(rows.single.remaining, 649.5);
    });

    test('التحديث بيولّد الإيداعات ويطابقها مع المعاملات', () async {
      final Database db = await memoryDb();
      final BudgetStore store = BudgetStore(open: () async => db);
      final int id = await store.saveGoal(
        SavingsGoal(
          name: 'سفرة',
          kind: GoalKind.savings,
          target: 6000,
          monthlyDeposit: 500,
          depositDay: 15,
          createdAt: DateTime(2026, 11, 1),
        ),
      );
      await insertTx(
        db,
        tx(
          id: 1,
          amount: 500,
          type: 'debit',
          category: 'savings',
          at: DateTime(2026, 11, 15),
          title: 'تحويل لمدخراتي',
        ),
      );
      final GoalSyncResult result = await syncGoalDeposits(
        store: store,
        now: now,
      );
      expect(result.created, 2);
      expect(result.matched, 1);
      final GoalDeposit matched = result.deposits.firstWhere(
        (GoalDeposit d) => d.status == DepositStatus.matched,
      );
      expect(matched.matchedTransactionId, 1);
      expect(matched.note, contains('اتعرف عليها'));
      expect(result.deposits.every((GoalDeposit d) => d.goalId == id), isTrue);
    });
  });
}

/// إشعارات مزيفة: بتسجّل اللي كان هيتعرض بدل ما تلمس قناة أندرويد.
class _FakeNotifier implements BudgetNotifier {
  final List<({String title, String body})> shown =
      <({String title, String body})>[];
  bool permission = true;

  @override
  Future<bool> ensurePermission() async => permission;

  @override
  Future<void> show({
    required int id,
    required String title,
    required String body,
  }) async {
    shown.add((title: title, body: body));
  }
}
