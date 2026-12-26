// التقرير الشهري: الأرقام والنصوص. الملف ده منطق، فالاختبار بيتحقق من الرقم
// ومن النص اللي بيتشارك، من غير شاشة.
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/monthly_report.dart';

Map<String, dynamic> tx({
  required String type,
  required double amount,
  required String title,
  required DateTime when,
  String category = 'أخرى',
}) => <String, dynamic>{
  'type': type,
  'amount': amount,
  'title': title,
  'category': category,
  'received_at': when.toIso8601String(),
};

void main() {
  final DateTime december = DateTime(2026, 12);

  final List<Map<String, dynamic>> rows = <Map<String, dynamic>>[
    tx(
      type: 'credit',
      amount: 12000,
      title: 'مرتب',
      when: DateTime(2026, 12, 1, 9),
    ),
    tx(
      type: 'debit',
      amount: 1240.5,
      title: 'CARREFOUR',
      when: DateTime(2026, 12, 2, 18),
    ),
    tx(
      type: 'debit',
      amount: 800,
      title: 'AMAZON',
      when: DateTime(2026, 12, 3, 21),
    ),
    tx(
      type: 'debit',
      amount: 300,
      title: 'UBER',
      when: DateTime(2026, 12, 4, 8),
    ),
    tx(
      type: 'debit',
      amount: 200,
      title: 'UBER',
      when: DateTime(2026, 12, 5, 8),
    ),
    tx(
      type: 'debit',
      amount: 150,
      title: 'NETFLIX',
      when: DateTime(2026, 12, 6, 8),
    ),
    tx(
      type: 'debit',
      amount: 90,
      title: 'SPOTIFY',
      when: DateTime(2026, 12, 7, 8),
    ),
    tx(
      type: 'debit',
      amount: 60,
      title: 'KIOSK',
      when: DateTime(2026, 12, 8, 8),
    ),
    tx(
      type: 'debit',
      amount: 40,
      title: 'TAXI',
      when: DateTime(2026, 12, 9, 8),
    ),
    tx(
      type: 'credit',
      amount: 120,
      title: 'Refund',
      when: DateTime(2026, 12, 10, 8),
      category: 'استرداد',
    ),
    // شهر تاني — مايتحسبش.
    tx(
      type: 'debit',
      amount: 9999,
      title: 'NOVEMBER',
      when: DateTime(2026, 11, 30, 23),
    ),
  ];

  test('الأرقام من نفس قواعد التحليلات', () {
    final MonthlyReport report = buildMonthlyReport(rows, month: december);
    expect(report.income, 12000, reason: 'الاسترداد مش دخل');
    expect(report.expense, closeTo(2880.5, 0.001));
    expect(report.refund, 120);
    expect(report.net, closeTo(12000 - 2880.5 + 120, 0.001));
    expect(report.year, 2026);
    expect(report.month, 12);
    // عشرة صفوف في ديسمبر + صف نوفمبر اللي بره الشهر.
    expect(report.transactionCount, 10);
  });

  test('أكبر ٥ مصارف: مرتبة، ومتجمّعة على التاجر، ونسبها من المصروف', () {
    final MonthlyReport report = buildMonthlyReport(rows, month: december);
    expect(report.top, hasLength(5));
    expect(report.top.first.label, 'CARREFOUR');
    expect(report.top.first.amount, closeTo(1240.5, 0.001));
    expect(report.top[1].label, 'AMAZON');
    // UBER اتجمّعت: 300 + 200.
    expect(report.top[2].label, 'UBER');
    expect(report.top[2].amount, closeTo(500, 0.001));
    expect(report.top[2].share, closeTo(500 / 2880.5, 0.0001));
    // المجموع مايتعدّاش إجمالي المصروف.
    final double sum = report.top
        .map((MonthlyReportLine l) => l.amount)
        .fold(0, (double a, double b) => a + b);
    expect(sum, lessThanOrEqualTo(report.expense + 0.001));
  });

  test('شهر فاضي: أصفار ومن غير قايمة', () {
    final MonthlyReport report = buildMonthlyReport(
      rows,
      month: DateTime(2026, 10),
    );
    expect(report.isEmpty, isTrue);
    expect(report.income, 0);
    expect(report.expense, 0);
    expect(report.top, isEmpty);
  });

  test('النص العربي فيه العملة والترتيب', () {
    final String text = monthlyReportText(
      buildMonthlyReport(rows, month: december),
      arabic: true,
    );
    expect(text, contains('تقرير ديسمبر 2026'));
    expect(text, contains('الدخل: 12,000.00 ج.م'));
    expect(text, contains('المصروف: 2,880.50 ج.م'));
    expect(text, contains('الاسترداد: 120.00 ج.م'));
    expect(text, contains('1. CARREFOUR — 1,240.50 ج.م (43%)'));
    expect(text, contains('عدد المعاملات: 10'));
  });

  test('النص الإنجليزي بنفس الأرقام وبEGP', () {
    final String text = monthlyReportText(
      buildMonthlyReport(rows, month: december),
      arabic: false,
    );
    expect(text, contains('December 2026 report — My Smart Wallet'));
    expect(text, contains('Income: EGP 12,000.00'));
    expect(text, contains('Spent: EGP 2,880.50'));
    expect(text, contains('Net: EGP 9,239.50'));
    expect(text, contains('Transactions: 10'));
    expect(text, isNot(contains('ج.م')));
  });

  test('اسم الشهر واسم الملف', () {
    expect(reportMonthLabel(2026, 12, arabic: true), 'ديسمبر 2026');
    expect(reportMonthLabel(2026, 1, arabic: false), 'January 2026');
    final MonthlyReport report = buildMonthlyReport(rows, month: december);
    expect(monthlyReportFileName(report), 'monthly-report-2026-12.png');
    expect(
      monthlyReportFileName(report, extension: 'txt'),
      'monthly-report-2026-12.txt',
    );
  });

  test('ملف الصورة بيتكتب بالبايتات والاسم الصح', () async {
    final File file = await writeReportImage(
      Uint8List.fromList(<int>[137, 80, 78, 71]),
      'monthly-report-2026-12.png',
    );
    addTearDown(() => file.parent.delete(recursive: true));
    expect(file.path.endsWith('monthly-report-2026-12.png'), isTrue);
    expect(file.readAsBytesSync(), <int>[137, 80, 78, 71]);
  });
}
