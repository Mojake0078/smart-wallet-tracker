// اكتشاف الاشتراكات: اقتراح بس، وبشروط دليل واضحة. الاختبارات دي بتثبت الحدود
// اللي بتمنع اختراع اشتراك من خصمين متشابهين.
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/subscriptions.dart';

Map<String, dynamic> charge(
  String title,
  double amount,
  String date, {
  String type = 'debit',
}) => <String, dynamic>{
  'title': title,
  'type': type,
  'amount': amount,
  'category': 'تسوق واشتراكات',
  'received_at': '${date}T20:00:00.000',
};

void main() {
  test('تلات خصومات شهرية بنفس المبلغ: اقتراح واحد', () {
    final List<SubscriptionSuggestion> out = detectSubscriptions(
      <Map<String, dynamic>>[
        charge('NETFLIX', 165, '2026-10-05'),
        charge('NETFLIX', 165, '2026-11-04'),
        charge('NETFLIX', 165, '2026-12-04'),
      ],
    );
    expect(out.length, 1);
    expect(out.single.label, 'NETFLIX');
    expect(out.single.amount, 165);
    expect(out.single.occurrences, 3);
    expect(out.single.nextExpectedAt.day, 3); // 4 ديسمبر + 30 يوم
    expect(out.single.nextExpectedAt.month, 1);
  });

  test('خصمين متشابهين مش اشتراك', () {
    final List<SubscriptionSuggestion> out = detectSubscriptions(
      <Map<String, dynamic>>[
        charge('NETFLIX', 165, '2026-11-04'),
        charge('NETFLIX', 165, '2026-12-04'),
      ],
    );
    expect(out, isEmpty, reason: 'اتنين مش دليل');
  });

  test('فاصل مش شهري: مفيش اقتراح', () {
    final List<SubscriptionSuggestion> out = detectSubscriptions(
      <Map<String, dynamic>>[
        charge('SPOTIFY', 79, '2026-08-01'),
        charge('SPOTIFY', 79, '2026-09-01'),
        charge('SPOTIFY', 79, '2026-12-01'), // فاصل ٩٠ يوم
      ],
    );
    expect(out, isEmpty);
  });

  test('مبلغ بيتغيّر كتير: مفيش اقتراح', () {
    final List<SubscriptionSuggestion> out = detectSubscriptions(
      <Map<String, dynamic>>[
        charge('AMAZON PRIME', 100, '2026-10-05'),
        charge('AMAZON PRIME', 100, '2026-11-04'),
        charge('AMAZON PRIME', 260, '2026-12-04'),
      ],
    );
    expect(out, isEmpty);
  });

  test('فرق بسيط في المبلغ (٢٪) مقبول', () {
    final List<SubscriptionSuggestion> out = detectSubscriptions(
      <Map<String, dynamic>>[
        charge('NETFLIX', 165, '2026-10-05'),
        charge('NETFLIX', 168, '2026-11-04'),
        charge('NETFLIX', 165, '2026-12-04'),
      ],
    );
    expect(out.length, 1);
  });

  test('عنوان عملية عام مش اسم خدمة: مفيش اقتراح', () {
    final List<SubscriptionSuggestion> out = detectSubscriptions(
      <Map<String, dynamic>>[
        charge('خصم من الحساب', 165, '2026-10-05'),
        charge('خصم من الحساب', 165, '2026-11-04'),
        charge('خصم من الحساب', 165, '2026-12-04'),
      ],
    );
    expect(out, isEmpty);
  });

  test('دخل أو حركة محايدة مش اشتراك', () {
    final List<SubscriptionSuggestion> out = detectSubscriptions(
      <Map<String, dynamic>>[
        charge('NETFLIX', 165, '2026-10-05', type: 'credit'),
        charge('NETFLIX', 165, '2026-11-04', type: 'credit'),
        charge('NETFLIX', 165, '2026-12-04', type: 'credit'),
      ],
    );
    expect(out, isEmpty);
  });

  test('المستخدم قال «مش اشتراك»: مابيرجعش', () {
    final List<Map<String, dynamic>> rows = <Map<String, dynamic>>[
      charge('NETFLIX', 165, '2026-10-05'),
      charge('NETFLIX', 165, '2026-11-04'),
      charge('NETFLIX', 165, '2026-12-04'),
    ];
    expect(detectSubscriptions(rows).length, 1);
    expect(detectSubscriptions(rows, dismissed: <String>{'NETFLIX'}), isEmpty);
  });

  test('تاجر واحد بصيغتين بيتجمّع في اشتراك واحد', () {
    final List<SubscriptionSuggestion> out = detectSubscriptions(
      <Map<String, dynamic>>[
        charge('CARREFOUR', 200, '2026-10-05'),
        charge('Carrefour Egypt', 200, '2026-11-04'),
        charge('CARREFOUR EGYPT', 200, '2026-12-04'),
      ],
    );
    expect(out.length, 1);
    expect(out.single.occurrences, 3);
  });
}
