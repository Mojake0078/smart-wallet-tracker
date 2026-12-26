import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/spending.dart';

Map<String, dynamic> tx(
  String title,
  String type,
  double amount,
  String category,
  String when, {
  String? raw,
}) => <String, dynamic>{
  'title': title,
  'type': type,
  'amount': amount,
  'category': category,
  'received_at': when,
  if (raw != null) 'raw_sms': raw,
};

/// الرسالة اللي المحلّل بيعرف منها إن الطرفين حسابات المستخدم نفسه.
const String kOwnMove =
    'تم تحويل مبلغ 700.00 جم من حسابك رقم ***4512 إلى حسابك الآخر بتاريخ 11/12/2026. رصيدك المتاح 17,750.00 جم.';

void main() {
  final DateTime now = DateTime(2026, 12, 15);

  final List<Map<String, dynamic>> fixture = <Map<String, dynamic>>[
    tx('CARREFOUR', 'debit', 1240.50, 'طعام وبقالة', '2026-12-10T18:20:00'),
    tx('TALABAT', 'debit', 320, 'طعام وبقالة', '2026-12-10T21:05:00'),
    tx('ATM', 'debit', 2500, 'مصاريف عامة', '2026-12-10T14:30:00'),
    tx('UBER', 'debit', 640, 'مواصلات ووقود', '2026-12-09T08:10:00'),
    tx('كهرباء', 'debit', 180, 'فواتير واتصالات', '2026-12-08T10:00:00'),
    // تحويل لرقم تاني: فلوس خرجت فعلًا، فمصروف حتى لو التصنيف «تحويلات».
    tx('تحويل لرقم', 'debit', 500, 'تحويلات', '2026-12-11T09:00:00'),
    // تحويل بين حساباته: محايد، مش مصروف.
    tx(
      'تحويل لحسابي التاني',
      'transfer',
      3000,
      'تحويلات',
      '2026-12-11T09:10:00',
    ),
    tx(
      'تحويل بين حساباته',
      'credit',
      700,
      'تحويلات',
      '2026-12-11T09:20:00',
      raw: kOwnMove,
    ),
    // الشهر اللي فات: بره تحليل الشهر
    tx('CARREFOUR', 'debit', 900, 'طعام وبقالة', '2026-11-20T12:00:00'),
  ];

  test(
    'a move to another person is spending, a move between his own is not',
    () {
      final List<Map<String, dynamic>> spending = spendingTransactions(
        fixture,
        now: now,
      );
      expect(
        spending.map((Map<String, dynamic> t) => t['title']).toList(),
        <String>['CARREFOUR', 'TALABAT', 'ATM', 'UBER', 'كهرباء', 'تحويل لرقم'],
      );
      // التحويل بين حساباته هو اللي بره، مش تصنيف التحويلات كله.
      expect(isNeutralMovement(fixture[7]), isTrue);
      expect(isNeutralMovement(fixture[6]), isTrue);
      expect(isNeutralMovement(fixture[5]), isFalse);
    },
  );

  test('the total is the month only, and the neutral moves move it', () {
    final double total = spendingTransactions(
      fixture,
      now: now,
    ).fold(0.0, (double s, Map<String, dynamic> t) => s + (t['amount'] as num));
    expect(total, closeTo(5380.50, 0.001));
    // اللي كان بيتحسب قبل التغيير: الحركات المحايدة والشهر اللي فات كمان
    final double withNeutral = fixture
        .where((Map<String, dynamic> t) => t['type'] != 'credit')
        .fold(
          0.0,
          (double s, Map<String, dynamic> t) => s + (t['amount'] as num),
        );
    expect(withNeutral, closeTo(9280.50, 0.001));
    expect(total - withNeutral, closeTo(-3900.00, 0.001));
  });

  test('the categories add up to the same total the rows print', () {
    final Map<String, double> byCat = spendingByCategory(fixture, now: now);
    final double sum = byCat.values.fold(0.0, (double s, double v) => s + v);
    expect(sum, closeTo(5380.50, 0.001));
    // التحويل لرقم تاني بيفضل في التصنيف، عشان المستخدم يشوفه في الترتيب.
    expect(byCat['transfers'], closeTo(500, 0.001));
    expect(byCat['food'], closeTo(1560.50, 0.001));
    expect(byCat['other'], closeTo(2500, 0.001));
    expect(byCat['transport'], closeTo(640, 0.001));
    expect(byCat['bills'], closeTo(180, 0.001));
  });

  test('a refund comes off the spending, it is not income', () {
    final List<Map<String, dynamic>> withRefund = <Map<String, dynamic>>[
      ...fixture,
      tx('استرداد', 'credit', 200, 'استرداد', '2026-12-12T12:00:00'),
      tx('راتب', 'credit', 3000, 'راتب', '2026-12-12T09:00:00'),
      // تحويل وارد من حد تاني: دخل حقيقي
      tx('تحويل وارد', 'credit', 400, 'تحويلات', '2026-12-13T09:30:00'),
    ];
    // المصروف اللي بيتعرض = إجمالي القائمة بالحرف: الشهر، إجمالي، قبل الاسترداد
    expect(monthSpending(withRefund, now: now), closeTo(5380.50, 0.001));
    // الدخل = الراتب + التحويل الوارد من حد تاني، من غير الاسترداد
    expect(monthIncome(withRefund, now: now), closeTo(3400.00, 0.001));
    expect(monthRefund(withRefund, now: now), closeTo(200.00, 0.001));
    // والصافي = دخل − مصروف + استرداد
    expect(
      monthNet(withRefund, now: now),
      closeTo(3400.00 - 5380.50 + 200.00, 0.001),
    );
    // الشهر اللي فات بره الاتنين
    expect(
      monthSpending(fixture, now: DateTime(2026, 11, 15)),
      closeTo(900.00, 0.001),
    );
    expect(
      monthIncome(fixture, now: DateTime(2026, 11, 15)),
      closeTo(0, 0.001),
    );
  });
}
