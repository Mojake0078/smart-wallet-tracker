// صيغة المعدود: «1 معاملة / 2 معاملتان / 3-10 معاملات / 11+ معاملة».
//
// الاختبار بيغطي التحويل نفسه وبيتأكد إن كارت التقرير الشهري بيرسم الصيغة
// الصح، مش الصيغة الواحدة اللي كانت بتطلع لكل الأعداد.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/arabic_plural.dart';
import 'package:smart_bank_tracker_egypt/monthly_report.dart';
import 'package:smart_bank_tracker_egypt/monthly_report_page.dart';

MonthlyReport _reportWith(int count) => MonthlyReport(
  year: 2026,
  month: 12,
  income: 15000,
  expense: 1240.5,
  refund: 0,
  net: 13759.5,
  transactionCount: count,
  top: const <MonthlyReportLine>[],
);

void main() {
  test('الأعداد الأربعة بتطلع بالصيغة الصح', () {
    expect(arabicTransactionsCount(0), '0 معاملة');
    expect(arabicTransactionsCount(1), '1 معاملة');
    expect(arabicTransactionsCount(2), '2 معاملتان');
    expect(arabicTransactionsCount(3), '3 معاملات');
    expect(arabicTransactionsCount(10), '10 معاملات');
    expect(arabicTransactionsCount(11), '11 معاملة');
    expect(arabicTransactionsCount(100), '100 معاملة');
  });

  test('صيغة المفعول به: المثنى بس اللي بيتغيّر', () {
    expect(arabicTransactionsCountObject(1), '1 معاملة');
    expect(arabicTransactionsCountObject(2), '2 معاملتين');
    expect(arabicTransactionsCountObject(3), '3 معاملات');
    expect(arabicTransactionsCountObject(12), '12 معاملة');
  });

  testWidgets('كارت التقرير بيرسم الصيغة الصح لكل عدد', (
    WidgetTester tester,
  ) async {
    for (final MapEntry<int, String> expected in <int, String>{
      1: '1 معاملة',
      2: '2 معاملتان',
      3: '3 معاملات',
      12: '12 معاملة',
    }.entries) {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: MonthlyReportCard(
              report: _reportWith(expected.key),
              arabic: true,
            ),
          ),
        ),
      );
      await tester.pump();
      expect(
        find.textContaining(expected.value),
        findsOneWidget,
        reason: 'العدد ${expected.key} لازم يقرا «${expected.value}»',
      );
    }
  });
}
