// توقع الرصيد بيتبع الساعة اللي الشاشة بتديه، مش ساعة الجهاز.
//
// The forecast must be a function of the clock the screen is given, not of the
// wall clock: that is what makes a capture of it reproducible tomorrow. This
// file pins both halves — the arithmetic itself, and that the widget passes its
// `now` down instead of falling back to DateTime.now().
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/analytics_tools.dart';
import 'package:smart_bank_tracker_egypt/commitments.dart';

void main() {
  const List<Map<String, dynamic>> accounts = <Map<String, dynamic>>[
    <String, dynamic>{'balance': 100000.0, 'closed_at': null},
  ];
  const List<Map<String, dynamic>> transactions = <Map<String, dynamic>>[
    <String, dynamic>{
      'type': 'debit',
      'amount': 5000.0,
      'received_at': '2026-12-10T10:00:00.000',
      'title': 'سوبر ماركت',
    },
  ];

  BalanceForecast forecast(DateTime now) => forecastBalance(
    accounts: accounts,
    transactions: transactions,
    plans: const [],
    subscriptions: const <Map<String, dynamic>>[],
    now: now,
  );

  test('the arithmetic is the same for the same clock', () {
    final BalanceForecast a = forecast(DateTime(2026, 12, 14));
    final BalanceForecast b = forecast(DateTime(2026, 12, 14));
    expect(b.projected, a.projected);
    // الرصيد 100,000 ناقص (5,000 على 5 أيام × 30).
    expect(a.sampleDays, 5);
    expect(a.projected, closeTo(70000, 0.01));
  });

  test('one more day in the window is one more day of averaging, not a new formula', () {
    final BalanceForecast a = forecast(DateTime(2026, 12, 14));
    final BalanceForecast b = forecast(DateTime(2026, 12, 15));
    expect(b.sampleDays, 6);
    // نفس الصرف على أيام أكتر: المتوسط بينزل والتوقع بيطلع.
    expect(b.averageDailySpend, lessThan(a.averageDailySpend));
    expect(b.projected, closeTo(75000, 0.01));
  });

  testWidgets('the section draws the forecast of the clock it is handed', (
    WidgetTester tester,
  ) async {
    for (final int day in <int>[14, 15]) {
      final DateTime now = DateTime(2026, 12, day);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: CommitmentsSection(
                plans: const [],
                subscriptions: const <Map<String, dynamic>>[],
                accounts: accounts,
                transactions: transactions,
                onOpenBills: () {},
                onOpenForecast: () {},
                onOpenCalendar: () {},
                now: now,
              ),
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 300));
      final double expected = forecast(now).projected;
      final String shown = tester
          .widgetList<Text>(find.byType(Text))
          .map((Text t) => t.data ?? '')
          .firstWhere((String s) => s.contains('بعد 30 يوم'), orElse: () => '');
      expect(shown, isNotEmpty, reason: 'سطر التوقع مش على الشاشة');
      // الرقم اللي على الشاشة هو رقم الساعة اللي اتدّت، مش رقم النهارده.
      expect(
        shown,
        contains(
          expected.round().toString().replaceAllMapped(
            RegExp(r'\B(?=(\d{3})+(?!\d))'),
            (Match m) => ',',
          ),
        ),
      );
    }
  });
}
