// الدخل المتكرر: إيه اللي بيتعرف، وإيه اللي ما بيتعرفش، وإنه ما بيلمسش رقم
// «تقدر تصرف النهاردة».
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/instalments.dart';
import 'package:smart_bank_tracker_egypt/money_truth.dart';
import 'package:smart_bank_tracker_egypt/recurring_income.dart';

Map<String, dynamic> _credit({
  required String title,
  required double amount,
  required DateTime at,
}) =>
    <String, dynamic>{
      'title': title,
      'type': 'credit',
      'amount': amount,
      'received_at': at.toIso8601String(),
      'created_at': at.toIso8601String(),
      'category': 'income',
    };

Map<String, dynamic> _debit({
  required double amount,
  required DateTime at,
  String title = 'CARREFOUR',
}) =>
    <String, dynamic>{
      'title': title,
      'type': 'debit',
      'amount': amount,
      'received_at': at.toIso8601String(),
      'created_at': at.toIso8601String(),
      'category': 'food',
    };

/// مرتب ١٨٬٠٠٠ يوم ٢٥ في نوفمبر وديسمبر.
List<Map<String, dynamic>> _salary() => <Map<String, dynamic>>[
      _credit(title: 'SALARY', amount: 18000, at: DateTime(2026, 11, 25)),
      _credit(title: 'SALARY', amount: 18000, at: DateTime(2026, 12, 25)),
    ];

void main() {
  group('التعرف على الدخل المتكرر', () {
    test('مرتب في نفس اليوم من شهرين: بيتعرف، والتوقع يوم ٢٥ يناير', () {
      final List<RecurringIncome> found =
          detectRecurringIncome(_salary(), now: DateTime(2026, 12, 26));
      expect(found.length, 1);
      final RecurringIncome income = found.single;
      expect(income.amount, 18000);
      expect(income.occurrenceCount, 2);
      expect(income.cadenceDays, 30);
      expect(income.nextExpected, DateTime(2027, 1, 25),
          reason: 'الشهر الجاي بنفس اليوم، مش +٣٠ يوم');
      expect(income.confidenceText, 'متوقع');
    });

    test('تلات مرات بيثبّتوا الثقة أكتر من مرتين', () {
      final List<Map<String, dynamic>> three = <Map<String, dynamic>>[
        _credit(title: 'SALARY', amount: 18000, at: DateTime(2026, 9, 25)),
        _credit(title: 'SALARY', amount: 18000, at: DateTime(2026, 10, 25)),
        ..._salary(),
      ];
      final RecurringIncome two = detectRecurringIncome(_salary(),
              now: DateTime(2026, 12, 26))
          .single;
      final RecurringIncome triple =
          detectRecurringIncome(three, now: DateTime(2026, 12, 26)).single;
      expect(triple.occurrenceCount, 4);
      expect(triple.confidence, greaterThan(two.confidence));
      expect(triple.confidenceText, 'متأكد');
    });

    test('حركة دخل واحدة مش نمط', () {
      expect(
        detectRecurringIncome(
          <Map<String, dynamic>>[
            _credit(title: 'SALARY', amount: 18000, at: DateTime(2026, 12, 25)),
          ],
          now: DateTime(2026, 12, 26),
        ),
        isEmpty,
      );
    });

    test('التحويل بين حساباتك مش دخل', () {
      final Map<String, dynamic> transfer = _credit(
        title: 'تحويل من حسابك رقم ***4512 إلى حسابك الآخر',
        amount: 3000,
        at: DateTime(2026, 11, 20),
      );
      expect(
        detectRecurringIncome(
          <Map<String, dynamic>>[
            transfer,
            <String, dynamic>{
              ...transfer,
              'received_at': '2026-12-20T00:00:00.000',
              'created_at': '2026-12-20T00:00:00.000',
            },
          ],
          now: DateTime(2026, 12, 26),
        ),
        isEmpty,
      );
    });

    test('الاسترداد مش دخل متكرر', () {
      final List<Map<String, dynamic>> refunds = <Map<String, dynamic>>[
        _credit(title: 'استرداد مبلغ', amount: 300, at: DateTime(2026, 11, 20)),
        _credit(title: 'استرداد مبلغ', amount: 300, at: DateTime(2026, 12, 20)),
      ];
      expect(detectRecurringIncome(refunds, now: DateTime(2026, 12, 26)), isEmpty);
    });

    test('مبلغ اتغير أكتر من ١٥٪ مش نفس الدخل', () {
      final List<Map<String, dynamic>> rows = <Map<String, dynamic>>[
        _credit(title: 'FREELANCE', amount: 5000, at: DateTime(2026, 11, 20)),
        _credit(title: 'FREELANCE', amount: 7000, at: DateTime(2026, 12, 20)),
      ];
      expect(detectRecurringIncome(rows, now: DateTime(2026, 12, 26)), isEmpty);
    });

    test('فاصل مش شهري مش دخل شهري', () {
      final List<Map<String, dynamic>> rows = <Map<String, dynamic>>[
        _credit(title: 'SALARY', amount: 18000, at: DateTime(2026, 12, 5)),
        _credit(title: 'SALARY', amount: 18000, at: DateTime(2026, 12, 15)),
        _credit(title: 'SALARY', amount: 18000, at: DateTime(2026, 12, 25)),
      ];
      expect(detectRecurringIncome(rows, now: DateTime(2026, 12, 26)), isEmpty);
    });

    test('التوقع بيتكرر على الشهور، وما بيعديش المدى', () {
      final List<RecurringIncome> found =
          detectRecurringIncome(_salary(), now: DateTime(2026, 12, 26));
      final Map<DateTime, double> byDay = expectedIncomeByDay(
        found,
        from: DateTime(2026, 12, 26),
        to: DateTime(2027, 3, 1),
      );
      expect(byDay[DateTime(2027, 1, 25)], 18000);
      expect(byDay[DateTime(2027, 2, 25)], 18000);
      expect(byDay.length, 2, reason: 'مارس برّه المدى');
    });
  });

  group('الدخل المتوقع على المسار', () {
    List<Map<String, dynamic>> transactions() => <Map<String, dynamic>>[
          ..._salary(),
          for (int i = 0; i < 30; i++)
            _debit(
              amount: 30,
              at: DateTime(2026, 12, 26).subtract(Duration(days: i)),
            ),
        ];

    test('بينزل على المسار في يومه، ويرفع الرصيد المتوقع', () {
      final BalancePath withIncome = balancePath(
        accounts: <Map<String, dynamic>>[
          <String, dynamic>{
            'id': 1,
            'account_type': 'bank_current',
            'balance': 5000.0,
            'closed_at': null,
          },
        ],
        transactions: transactions(),
        plans: const <InstalmentPlan>[],
        subscriptions: const <Map<String, dynamic>>[],
        now: DateTime(2026, 12, 26),
        horizonDays: 40,
      );
      expect(withIncome.incomes.length, 1);
      expect(withIncome.expectedIncomeTotal, 18000);

      final BalancePoint jan25 = withIncome.points
          .firstWhere((BalancePoint p) => p.day == DateTime(2027, 1, 25));
      expect(jan25.income, 18000);
      // الرصيد قبله ناقص الصرف، وبعده بيدخل الـ١٨ ألف.
      final BalancePoint jan24 = withIncome.points
          .firstWhere((BalancePoint p) => p.day == DateTime(2027, 1, 24));
      expect(jan25.balance - jan24.balance, 18000 - 30,
          reason: 'اليوم اللي قبله: ناقص الصرف اليومي، وبعده داخل المرتب');
    });

    test('الدخل المتوقع ما بيزوّدش «تقدر تصرف النهاردة»', () {
      final SpendToday withoutIncome = spendToday(
        accounts: <Map<String, dynamic>>[
          <String, dynamic>{
            'id': 1,
            'account_type': 'bank_current',
            'balance': 5000.0,
            'closed_at': null,
          },
        ],
        transactions: <Map<String, dynamic>>[
          for (int i = 0; i < 30; i++)
            _debit(
              amount: 30,
              at: DateTime(2026, 12, 26).subtract(Duration(days: i)),
            ),
        ],
        plans: const <InstalmentPlan>[],
        subscriptions: const <Map<String, dynamic>>[],
        paydayDay: 25,
        now: DateTime(2026, 12, 26),
      );
      final SpendToday withIncome = spendToday(
        accounts: <Map<String, dynamic>>[
          <String, dynamic>{
            'id': 1,
            'account_type': 'bank_current',
            'balance': 5000.0,
            'closed_at': null,
          },
        ],
        transactions: transactions(),
        plans: const <InstalmentPlan>[],
        subscriptions: const <Map<String, dynamic>>[],
        paydayDay: 25,
        now: DateTime(2026, 12, 26),
      );
      expect(withIncome.perDay, withoutIncome.perDay,
          reason: 'الفلوس اللي لسه ما وصلتش مش فلوس في إيدك');
      expect(withIncome.freeToSpread, withoutIncome.freeToSpread);
    });

    test('توقع آخر الشهر بيقول الدخل المتوقع اللي جوّه الشهر', () {
      final MonthEndProjection end = monthEndProjection(
        accounts: <Map<String, dynamic>>[
          <String, dynamic>{
            'id': 1,
            'account_type': 'bank_current',
            'balance': 5000.0,
            'closed_at': null,
          },
        ],
        transactions: transactions(),
        plans: const <InstalmentPlan>[],
        subscriptions: const <Map<String, dynamic>>[],
        now: DateTime(2026, 12, 26),
      );
      // المرتب الجاي ٢٥ يناير، فمفيش دخل متوقع جوّه ديسمبر.
      expect(end.expectedIncome, 0);
    });
  });
}
