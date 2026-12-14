// ربط الخصم بالاشتراك: القواعد لوحدها.
//
// الاختبارات دي بتثبت الحدود اللي بتمنع ربط خصم مالوش علاقة بالاشتراك،
// واللي بتخلي فرق المبلغ يبان بدل ما يتقبل بصمت.
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/subscription_link.dart';

Map<String, dynamic> sub({
  int id = 1,
  String key = 'NETFLIX',
  double amount = 165,
  int cadence = 30,
  int enabled = 1,
  String? nextDue = '2026-12-12T00:00:00.000',
}) =>
    <String, dynamic>{
      'id': id,
      'merchant_key': key,
      'label': key,
      'amount': amount,
      'cadence_days': cadence,
      'enabled': enabled,
      'next_due_at': nextDue,
    };

Map<String, dynamic> tx({
  String title = 'NETFLIX',
  double amount = 165,
  String type = 'debit',
  String? receivedAt = '2026-12-12T20:00:00.000',
}) =>
    <String, dynamic>{
      'title': title,
      'type': type,
      'amount': amount,
      'category': 'تسوق واشتراكات',
      'received_at': receivedAt,
    };

void main() {
  test('نفس المتجر ونفس المبلغ: تطابق', () {
    final SubscriptionChargeMatch? match =
        matchChargeToSubscription(tx(), <Map<String, dynamic>>[sub()]);
    expect(match, isNotNull);
    expect(match!.subscriptionId, 1);
    expect(match.amountChanged, isFalse);
  });

  test('فرق ٢٪ مقبول، مش تغيير في المبلغ', () {
    final SubscriptionChargeMatch? match =
        matchChargeToSubscription(tx(amount: 168), <Map<String, dynamic>>[sub()]);
    expect(match, isNotNull);
    expect(match!.amountChanged, isFalse);
  });

  test('المبلغ زاد: بيتطابق بس بيتعلم «اتغيّر»', () {
    final SubscriptionChargeMatch? match =
        matchChargeToSubscription(tx(amount: 199), <Map<String, dynamic>>[sub()]);
    expect(match, isNotNull, reason: 'الخصم من نفس المتجر، فهو خصم الاشتراك');
    expect(match!.amountChanged, isTrue);
    expect(match.expectedAmount, 165);
    expect(match.actualAmount, 199);
  });

  test('متجر تاني: مفيش تطابق', () {
    expect(
      matchChargeToSubscription(tx(title: 'SPOTIFY'),
          <Map<String, dynamic>>[sub()]),
      isNull,
    );
  });

  test('دخل أو استرداد أو تحويل: مفيش تطابق', () {
    expect(
      matchChargeToSubscription(tx(type: 'credit'),
          <Map<String, dynamic>>[sub()]),
      isNull,
    );
    expect(
      matchChargeToSubscription(tx(type: 'transfer'),
          <Map<String, dynamic>>[sub()]),
      isNull,
    );
  });

  test('اشتراك موقوف: مفيش تطابق', () {
    expect(
      matchChargeToSubscription(
          tx(), <Map<String, dynamic>>[sub(enabled: 0)]),
      isNull,
    );
  });

  test('عنوان عملية عام مش اسم متجر: مفيش تطابق', () {
    expect(
      matchChargeToSubscription(tx(title: 'خصم من الحساب'),
          <Map<String, dynamic>>[sub(key: 'خصم من الحساب')]),
      isNull,
    );
  });

  test('تاريخ الخصم الجاي بيتقدّم للأمام بس', () {
    final DateTime charged = DateTime(2026, 12, 12);
    expect(
      advancedNextDue(
        current: DateTime(2026, 12, 10),
        chargedAt: charged,
        cadenceDays: 30,
      ),
      DateTime(2027, 1, 11),
    );
    // رسالة قديمة اتستوردت: المحسوب أقدم من المخزّن، فالمخزّن بيفضل زي ما هو.
    expect(
      advancedNextDue(
        current: DateTime(2026, 12, 10),
        chargedAt: DateTime(2026, 10, 1),
        cadenceDays: 30,
      ),
      isNull,
    );
  });
}
