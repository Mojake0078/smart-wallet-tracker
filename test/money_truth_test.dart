// «تقدر تصرف كام النهاردة» ومسار الرصيد: أرقام بس، من غير واجهة.
//
// كل اختبار هنا بيثبّت داتا معروفة ويكتب الرقم المتوقع بالحرف. الرقم اللي
// الشاشة بتعرضه لازم يكون هو الرقم اللي مكتوب هنا، وإلا يبقى الشاشة بتكدب.
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/account_cash.dart';
import 'package:smart_bank_tracker_egypt/commitments.dart';
import 'package:smart_bank_tracker_egypt/instalments.dart';
import 'package:smart_bank_tracker_egypt/merchant_rules.dart';
import 'package:smart_bank_tracker_egypt/money_truth.dart';

Map<String, dynamic> _account({
  int id = 1,
  String type = 'bank_current',
  double balance = 10000,
  String? closedAt,
}) =>
    <String, dynamic>{
      'id': id,
      'bank_name': 'CIB',
      'account_type': type,
      'last4': '1234',
      'balance': balance,
      'closed_at': closedAt,
    };

Map<String, dynamic> _tx({
  String title = 'CARREFOUR',
  String type = 'debit',
  double amount = 30,
  required String at,
}) =>
    <String, dynamic>{
      'title': title,
      'type': type,
      'amount': amount,
      'received_at': at,
      'created_at': at,
      'category': 'food',
    };

/// ٣٠ يوم صرف، ٣٠ جنيه كل يوم، من ١٨ نوفمبر لـ١٧ ديسمبر.
///
/// العيّنة بتاعة المعدل بتبدأ من أول يوم فيه صرف، فالعيّنة هنا ٣٠ يوم بالظبط
/// والمعدل ٣٠ في اليوم.
List<Map<String, dynamic>> _dailySpend({
  int days = 30,
  double amount = 30,
  String title = 'CARREFOUR',
}) {
  final DateTime last = DateTime(2026, 12, 17);
  return <Map<String, dynamic>>[
    for (int i = days - 1; i >= 0; i--)
      _tx(
        title: title,
        amount: amount,
        at: last
            .subtract(Duration(days: i))
            .toIso8601String(),
      ),
  ];
}

/// خطة قسط واحدة: ١٢ شهر × ٥٠٠، اتدفع منهم ١١، فالجاي يوم ٢٠ ديسمبر.
InstalmentPlan _plan({int paid = 11, int id = 1, String name = 'فاليو'}) =>
    InstalmentPlan(
      id: id,
      providerName: name,
      providerMark: 'V',
      monthlyAmount: 500,
      instalmentCount: 12,
      paidCount: paid,
      startDate: DateTime(2026, 1, 20),
    );

/// اشتراك مثبّت: ٢٥٠ جنيه يوم ٢٠ في الشهر.
Map<String, dynamic> _sub({double amount = 250, String label = 'NETFLIX'}) =>
    <String, dynamic>{
      'id': 1,
      'label': label,
      'amount': amount,
      'next_due_at': null,
      'billing_day': 20,
      'cadence_days': 30,
      'enabled': 1,
      'merchant_key': ruleKeyFor(label) ?? label,
    };

/// الحسابات الأساسية: ١٠٬٠٠٠ جاري + ٢٬٠٠٠ محفظة = ١٢٬٠٠٠ كاش.
/// بطاقة ائتمان بـ٥٬٠٠٠ متاحة، وحساب مقفول بـ٩٩٩ — الاتنين مش كاش.
List<Map<String, dynamic>> _accounts() => <Map<String, dynamic>>[
      _account(id: 1, balance: 10000),
      _account(id: 2, type: 'wallet', balance: 2000),
      _account(id: 3, type: 'credit_card', balance: 5000),
      _account(
          id: 4,
          balance: 999,
          closedAt: '2026-11-01T00:00:00.000'),
    ];

void main() {
  group('يوم المرتب', () {
    test('القراءة من النص المحفوظ: ١..٣١ بس', () {
      expect(parsePaydayDay('25'), 25);
      expect(parsePaydayDay(' 1 '), 1);
      expect(parsePaydayDay('31'), 31);
      expect(parsePaydayDay(null), isNull);
      expect(parsePaydayDay(''), isNull);
      expect(parsePaydayDay('0'), isNull);
      expect(parsePaydayDay('32'), isNull);
      expect(parsePaydayDay('٢٥'), isNull, reason: 'التخزين لاتيني');
    });

    test('٣١ في الشهور القصيرة بيقع على آخر يوم في الشهر', () {
      expect(paydayInMonth(31, 2027, 2), DateTime(2027, 2, 28));
      expect(paydayInMonth(31, 2028, 2), DateTime(2028, 2, 29));
      expect(paydayInMonth(31, 2027, 4), DateTime(2027, 4, 30));
      expect(paydayInMonth(25, 2027, 4), DateTime(2027, 4, 25));
    });

    test('المرتب الجاي بعد النهاردة، والفايت أقرب واحد قبله', () {
      expect(nextPayday(25, DateTime(2026, 12, 17)), DateTime(2026, 12, 25));
      expect(lastPayday(25, DateTime(2026, 12, 17)), DateTime(2026, 11, 25));
      // النهاردة يوم المرتب: الجاي الشهر اللي بعده، والفايت النهاردة نفسه.
      expect(nextPayday(25, DateTime(2026, 12, 25)), DateTime(2027, 1, 25));
      expect(lastPayday(25, DateTime(2026, 12, 25)), DateTime(2026, 12, 25));
      // يوم ٣١ في فبراير: آخر يوم في الشهر هو يوم المرتب.
      expect(nextPayday(31, DateTime(2027, 2, 28)), DateTime(2027, 3, 31));
      expect(lastPayday(31, DateTime(2027, 2, 28)), DateTime(2027, 2, 28));
    });

    test('الدورة: من آخر مرتب للمرتب الجاي', () {
      final MoneyPeriod p =
          moneyPeriod(paydayDay: 25, now: DateTime(2026, 12, 17));
      expect(p.start, DateTime(2026, 11, 25));
      expect(p.end, DateTime(2026, 12, 25));
      expect(p.daysLeft, 8);
      expect(p.lengthDays, 30);
      expect(p.paydayKnown, isTrue);
    });

    test('من غير يوم مرتب: الدورة هي الشهر، والشاشة بتقول كده', () {
      final MoneyPeriod p = moneyPeriod(now: DateTime(2026, 12, 17));
      expect(p.start, DateTime(2026, 12, 1));
      expect(p.end, DateTime(2027, 1, 1));
      expect(p.daysLeft, 15);
      expect(p.lengthDays, 31);
      expect(p.paydayKnown, isFalse);

      // آخر يوم في الشهر: يوم واحد باقي، ومفيش قسمة على صفر.
      final MoneyPeriod last = moneyPeriod(now: DateTime(2026, 12, 31));
      expect(last.daysLeft, 1);
    });
  });

  group('الكاش', () {
    test('من غير بطاقات الائتمان والحسابات المقفولة', () {
      expect(cashInAccounts(_accounts()), 12000);
      expect(cashAccountCount(_accounts()), 2);
      expect(cashInAccounts(const <Map<String, dynamic>>[]), 0);
    });
  });

  group('تقدر تصرف النهاردة', () {
    test('الحساب كامل، وكل مكوّن فيه متطابق مع الرقم النهائي', () {
      final SpendToday s = spendToday(
        accounts: _accounts(),
        transactions: _dailySpend(),
        plans: <InstalmentPlan>[_plan()],
        subscriptions: <Map<String, dynamic>>[_sub()],
        paydayDay: 25,
        now: DateTime(2026, 12, 17),
      );

      expect(s.gaps, isEmpty);
      expect(s.hasNumber, isTrue);
      expect(s.cash, 12000);
      expect(s.cashAccounts, 2);
      // المعدل: ٩٠٠ جنيه على ٣٠ يوم = ٣٠ في اليوم.
      expect(s.averageDailySpend, 30);
      expect(s.sampleDays, 30);
      // الدورة ٣٠ يوم، فصرفك المعتاد ٩٠٠.
      expect(s.usualSpendForPeriod, 900);
      // من ٢٥ نوفمبر لـ١٧ ديسمبر = ٢٣ يوم × ٣٠ = ٦٩٠.
      expect(s.spentSoFar, 690);
      expect(s.remainingUsualSpend, 210);
      // قسط ٥٠٠ يوم ٢٠ + اشتراك ٢٥٠ يوم ٢٠.
      expect(s.commitmentsTotal, 750);
      expect(s.commitments.length, 2);
      // ١٢٠٠٠ − ٧٥٠ − ٢١٠ = ١١٠٤٠.
      expect(s.freeToSpread, 11040);
      // ÷ ٨ أيام = ١٣٨٠.
      expect(s.perDay, 1380);
      expect(s.isShort, isFalse);
    });

    test('من غير يوم مرتب: الدورة شهر، والرقم بيتحسب بنفس الطريقة', () {
      final SpendToday s = spendToday(
        accounts: _accounts(),
        transactions: _dailySpend(),
        plans: <InstalmentPlan>[_plan()],
        subscriptions: <Map<String, dynamic>>[_sub()],
        now: DateTime(2026, 12, 17),
      );
      expect(s.hasNumber, isTrue);
      expect(s.period.paydayKnown, isFalse);
      expect(s.period.lengthDays, 31);
      // ٣٠ × ٣١ = ٩٣٠ معتاد، اتصرف ١٧ يوم × ٣٠ = ٥١٠، فاضل ٤٢٠.
      expect(s.usualSpendForPeriod, 930);
      expect(s.spentSoFar, 510);
      expect(s.remainingUsualSpend, 420);
      expect(s.commitmentsTotal, 750);
      // ١٢٠٠٠ − ٧٥٠ − ٤٢٠ = ١٠٨٣٠، ÷ ١٥ يوم = ٧٢٢.
      expect(s.freeToSpread, 10830);
      expect(s.perDay, 722);
    });

    test('حركة الاشتراك المثبّت ما بتتحسبش مرتين', () {
      // نفس الشهر، بس مع حركة Netflix اللي جاية من الاشتراك نفسه. لو دخلت في
      // المصروف كمان، كانت اتخصمت مرة كاشتراك ومرة كصرف.
      final List<Map<String, dynamic>> txs = <Map<String, dynamic>>[
        ..._dailySpend(),
        _tx(title: 'NETFLIX', amount: 250, at: '2026-12-20T00:00:00.000'),
      ];
      final SpendToday s = spendToday(
        accounts: _accounts(),
        transactions: txs,
        plans: <InstalmentPlan>[_plan()],
        subscriptions: <Map<String, dynamic>>[_sub()],
        paydayDay: 25,
        now: DateTime(2026, 12, 17),
      );
      expect(s.spentSoFar, 690);
      expect(s.averageDailySpend, 30);
    });

    test('المتأخر بيفضل محسوب: الالتزام اللي فات معاده لسه فلوس هتخرج', () {
      final SpendToday s = spendToday(
        accounts: _accounts(),
        transactions: _dailySpend(),
        // مدفوع ١٠ من ١٢: القسط الجاي كان ٢٠ نوفمبر (فات) واللي بعده ٢٠ ديسمبر.
        plans: <InstalmentPlan>[_plan(paid: 10)],
        subscriptions: <Map<String, dynamic>>[],
        paydayDay: 25,
        now: DateTime(2026, 12, 17),
      );
      expect(s.commitmentsTotal, 1000);
      expect(s.freeToSpread, 12000 - 1000 - 210);
    });

    test('صرفت أكتر من معتادك: الفاضي هو اللي بيقل، مش المعتاد اللي بيبقى سالب',
        () {
      final SpendToday s = spendToday(
        accounts: _accounts(),
        transactions: _dailySpend(amount: 100),
        plans: <InstalmentPlan>[_plan()],
        subscriptions: <Map<String, dynamic>>[_sub()],
        paydayDay: 25,
        now: DateTime(2026, 12, 17),
      );
      // المعدل ١٠٠ في اليوم، والدورة ٣٠ يوم → ٣٠٠٠ معتاد، واتصرف ٢٣٠٠.
      expect(s.usualSpendForPeriod, 3000);
      expect(s.spentSoFar, 2300);
      expect(s.remainingUsualSpend, 700);
      expect(s.freeToSpread, 12000 - 750 - 700);
    });

    test('الالتزامات أكتر من الكاش: الرقم صفر، والشاشة بتقول إنه مش فاضي لحاجة',
        () {
      final SpendToday s = spendToday(
        accounts: <Map<String, dynamic>>[_account(balance: 500)],
        transactions: _dailySpend(),
        plans: <InstalmentPlan>[_plan()],
        subscriptions: <Map<String, dynamic>>[_sub()],
        paydayDay: 25,
        now: DateTime(2026, 12, 17),
      );
      expect(s.hasNumber, isTrue, reason: 'الداتا كاملة، الرقم صفر مش غايب');
      // ٥٠٠ − ٧٥٠ − ٢١٠ = −٤٦٠.
      expect(s.freeToSpread, -460);
      expect(s.isShort, isTrue);
      expect(s.perDay, 0);
    });

    test('مفيش حساب: مفيش رقم، والسبب مكتوب', () {
      final SpendToday s = spendToday(
        accounts: const <Map<String, dynamic>>[],
        transactions: _dailySpend(),
        plans: <InstalmentPlan>[],
        subscriptions: <Map<String, dynamic>>[],
        paydayDay: 25,
        now: DateTime(2026, 12, 17),
      );
      expect(s.hasNumber, isFalse);
      expect(s.gaps, <MoneyTruthGap>[MoneyTruthGap.noAccounts]);
    });

    test('مفيش سجل صرف: مفيش رقم، لأن الصفر هنا غياب داتا مش صرف', () {
      final SpendToday s = spendToday(
        accounts: _accounts(),
        transactions: const <Map<String, dynamic>>[],
        plans: <InstalmentPlan>[],
        subscriptions: <Map<String, dynamic>>[],
        paydayDay: 25,
        now: DateTime(2026, 12, 17),
      );
      expect(s.hasNumber, isFalse);
      expect(s.gaps, <MoneyTruthGap>[MoneyTruthGap.noHistory]);
    });

    test('الحساب المقفول وبطاقة الائتمان مش كاش', () {
      final SpendToday s = spendToday(
        accounts: <Map<String, dynamic>>[
          _account(id: 1, type: 'credit_card', balance: 8000),
          _account(id: 2, balance: 400, closedAt: '2026-12-01T00:00:00.000'),
        ],
        transactions: _dailySpend(),
        plans: <InstalmentPlan>[],
        subscriptions: <Map<String, dynamic>>[],
        now: DateTime(2026, 12, 17),
      );
      expect(s.cash, 0);
      expect(s.cashAccounts, 0);
      expect(s.gaps.contains(MoneyTruthGap.noAccounts), isTrue);
    });
  });

  group('مسار الرصيد وتوقع آخر الشهر', () {
    test('٤٥ يوم، والرصيد بينزل بالمعدل وبالالتزامات في يومها', () {
      final BalancePath path = balancePath(
        accounts: _accounts(),
        transactions: _dailySpend(),
        plans: <InstalmentPlan>[_plan()],
        subscriptions: <Map<String, dynamic>>[_sub()],
        now: DateTime(2026, 12, 17),
      );
      expect(path.points.length, 46);
      expect(path.points.first.day, DateTime(2026, 12, 17));
      expect(path.points.last.day, DateTime(2027, 1, 31));
      expect(path.startBalance, 12000);
      expect(path.averageDailySpend, 30);
      expect(path.hasNumber, isTrue);
      // أول يوم: ١٢٠٠٠ − ٣٠ صرف − صفر التزامات = ١١٩٧٠.
      expect(path.points.first.balance, 11970);
      expect(path.points.first.committed, 0);
      // يوم ٢٠ ديسمبر (النقطة ٤): الالتزامات ٧٥٠ نزلت عليه.
      final BalancePoint dec20 = path.points[3];
      expect(dec20.day, DateTime(2026, 12, 20));
      expect(dec20.committed, 750);
      expect(dec20.balance, 12000 - 30 * 4 - 750);
      // الاشتراك بيتكرر: ٢٥٠ يوم ٢٠ ديسمبر و٢٥٠ يوم ١٩ يناير، فمجموع
      // الالتزامات في الـ٤٥ يوم ١٠٠٠ مش ٧٥٠.
      expect(path.committedTotal, 1000);
      // آخر نقطة: ١٢٠٠٠ − ٣٠ × ٤٦ − ١٠٠٠ = ٩٦٢٠.
      expect(path.endBalance, 9620);
      expect(path.lowestPoint?.balance, 9620);
      expect(path.biggestDrop?.day, DateTime(2026, 12, 20));
      expect(path.firstNegative, isNull);
    });

    test('المسار بيوصّل لتحت الصفر لما الالتزامات أكبر من الكاش', () {
      final BalancePath path = balancePath(
        accounts: <Map<String, dynamic>>[_account(balance: 1000)],
        transactions: _dailySpend(),
        plans: <InstalmentPlan>[_plan()],
        subscriptions: <Map<String, dynamic>>[_sub()],
        now: DateTime(2026, 12, 17),
        horizonDays: 10,
      );
      // ١٠٠٠ − ٧٥٠ − ٣٠ × ٤ = ١٣٠ قبل يوم ٢٠، وبعده الرصيد بينزل تحت الصفر
      // مع الصرف اليومي: ١٠٠٠ − ٧٥٠ − ٣٠×٥ = ١٠٠. لسه فوق الصفر.
      expect(path.points[3].balance, 1000 - 750 - 120);
      // ١٠ أيام: ١٠٠٠ − ٧٥٠ − ٣٠×١١ = −٨٠.
      expect(path.endBalance, -80);
      expect(path.firstNegative, isNotNull);
    });

    test('توقع آخر الشهر هو نفس نقطة المسار في آخر يوم في الشهر', () {
      final MonthEndProjection end = monthEndProjection(
        accounts: _accounts(),
        transactions: _dailySpend(),
        plans: <InstalmentPlan>[_plan()],
        subscriptions: <Map<String, dynamic>>[_sub()],
        now: DateTime(2026, 12, 17),
      );
      expect(end.monthEnd, DateTime(2026, 12, 31));
      expect(end.daysLeft, 15);
      expect(end.startBalance, 12000);
      expect(end.committed, 750);
      expect(end.averageDailySpend, 30);
      // ١٢٠٠٠ − ٣٠ × ١٥ − ٧٥٠ = ١٠٨٠٠.
      expect(end.projected, 10800);

      final BalancePath same = balancePath(
        accounts: _accounts(),
        transactions: _dailySpend(),
        plans: <InstalmentPlan>[_plan()],
        subscriptions: <Map<String, dynamic>>[_sub()],
        now: DateTime(2026, 12, 17),
        horizonDays: 14,
      );
      expect(same.endBalance, end.projected);
    });

    test('من غير سجل صرف: المسار مش بيتعرض، والتوقع بيقول إنه مش عارف', () {
      final MonthEndProjection end = monthEndProjection(
        accounts: _accounts(),
        transactions: const <Map<String, dynamic>>[],
        plans: const <InstalmentPlan>[],
        subscriptions: const <Map<String, dynamic>>[],
        now: DateTime(2026, 12, 17),
      );
      expect(end.hasNumber, isFalse);

      final BalancePath path = balancePath(
        accounts: _accounts(),
        transactions: const <Map<String, dynamic>>[],
        plans: const <InstalmentPlan>[],
        subscriptions: const <Map<String, dynamic>>[],
        now: DateTime(2026, 12, 17),
      );
      expect(path.hasNumber, isFalse);
    });

    test('الرصيد اللي المسار بيبدأ منه هو نفس كاش «تقدر تصرف»', () {
      final SpendToday s = spendToday(
        accounts: _accounts(),
        transactions: _dailySpend(),
        plans: const <InstalmentPlan>[],
        subscriptions: const <Map<String, dynamic>>[],
        now: DateTime(2026, 12, 17),
      );
      final BalancePath path = balancePath(
        accounts: _accounts(),
        transactions: _dailySpend(),
        plans: const <InstalmentPlan>[],
        subscriptions: const <Map<String, dynamic>>[],
        now: DateTime(2026, 12, 17),
      );
      expect(path.startBalance, s.cash);
    });
  });
}
