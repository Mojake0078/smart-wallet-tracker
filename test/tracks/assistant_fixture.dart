// بيانات ثابتة لاختبارات المساعد وللقطات: نفس الشهر ونفس الأرقام في كل ملف.
//
// الشهر ده: مصروف 1,180.50، منهم 180.50 النهاردة (17/12/2026)، وراتبين نزلوا
// يوم 25، وقسط يوم 20 واشتراك يوم 22، وميزانيتين.
import 'package:smart_bank_tracker_egypt/tracks/budgets/budget_rules.dart';
import 'package:smart_bank_tracker_egypt/instalments.dart';
import 'package:smart_bank_tracker_egypt/tracks/assistant/assistant_engine.dart';

/// الساعة الثابتة اللي كل الاختبارات بتحسب عليها.
final DateTime kNow = DateTime(2026, 12, 17, 15, 30);

int _nextId = 1;

Map<String, dynamic> tx({
  required String type,
  required double amount,
  required DateTime when,
  String title = 'متجر',
  String category = 'other',
}) {
  final String iso = when.toIso8601String();
  return <String, dynamic>{
    'id': _nextId++,
    'account_id': 1,
    'title': title,
    'type': type,
    'amount': amount,
    'category': category,
    'raw_sms': '',
    'received_at': iso,
    'created_at': iso,
    'counterparty': null,
  };
}

List<Map<String, dynamic>> fixtureTransactions() => <Map<String, dynamic>>[
      tx(
        type: 'debit',
        amount: 120.5,
        when: DateTime(2026, 12, 17, 10),
        title: 'كارفور',
        category: 'food',
      ),
      tx(
        type: 'debit',
        amount: 60,
        when: DateTime(2026, 12, 17, 12),
        title: 'ستاربكس',
        category: 'coffee',
      ),
      tx(
        type: 'debit',
        amount: 500,
        when: DateTime(2026, 12, 5, 20),
        title: 'مطعم',
        category: 'restaurants',
      ),
      tx(
        type: 'debit',
        amount: 300,
        when: DateTime(2026, 12, 3, 9),
        title: 'سوق',
        category: 'food',
      ),
      tx(
        type: 'debit',
        amount: 200,
        when: DateTime(2026, 12, 2, 11),
        title: 'نون',
        category: 'shopping',
      ),
      tx(
        type: 'debit',
        amount: 900,
        when: DateTime(2026, 11, 10, 19),
        title: 'مطعم',
        category: 'restaurants',
      ),
      tx(
        type: 'credit',
        amount: 9000,
        when: DateTime(2026, 10, 25, 9),
        title: 'راتب',
        category: 'salary',
      ),
      tx(
        type: 'credit',
        amount: 9000,
        when: DateTime(2026, 11, 25, 9),
        title: 'راتب',
        category: 'salary',
      ),
    ];

AssistantData fixture({
  List<Map<String, dynamic>>? transactions,
  List<BudgetLimit>? budgets,
  List<InstalmentPlan>? plans,
  List<Map<String, dynamic>>? subscriptions,
}) {
  return AssistantData(
    transactions: transactions ?? fixtureTransactions(),
    budgets: budgets ??
        const <BudgetLimit>[
          BudgetLimit(categoryId: 'food', monthlyLimit: 1000),
          BudgetLimit(categoryId: 'restaurants', monthlyLimit: 800),
        ],
    plans: plans ??
        <InstalmentPlan>[
          InstalmentPlan(
            id: 1,
            providerName: 'سيارة',
            providerMark: 'S',
            monthlyAmount: 1200,
            instalmentCount: 6,
            paidCount: 0,
            startDate: DateTime(2026, 12, 20),
          ),
        ],
    subscriptions: subscriptions ??
        <Map<String, dynamic>>[
          <String, dynamic>{
            'id': 1,
            'label': 'نتفليكس',
            'amount': 250.0,
            'billing_day': 22,
            'cadence_days': 30,
            'enabled': 1,
            'next_due_at': '2026-12-22T00:00:00.000',
          },
        ],
    now: kNow,
  );
}

/// بيانات فاضية: تطبيق لسه مفيهوش ولا صف.
AssistantData emptyFixture() => AssistantData(
      transactions: <Map<String, dynamic>>[],
      budgets: const <BudgetLimit>[],
      plans: <InstalmentPlan>[],
      subscriptions: <Map<String, dynamic>>[],
      now: kNow,
    );
