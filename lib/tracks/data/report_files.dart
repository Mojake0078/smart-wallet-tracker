/// ملفات التقرير: ورقة إكسل فيها الملخص والتفاصيل، وورقة الحركات نفسها.
///
/// الأرقام هنا هي نفس أرقام `OraPeriodReport`، مفيش حساب تاني. وكل ورقة
/// بتقول الفترة في أولها، عشان الملف اللي يتفتح لوحده بعد شهر يبقى مفهوم.
library;

import 'dart:typed_data';

import 'export.dart';
import 'labels.dart';
import 'report_model.dart';
import 'xlsx.dart';

/// إكسل التقرير: ملخص، تصنيفات، متاجر، حسابات، حركات، وملاحظات.
Uint8List buildOraReportXlsx(
  OraPeriodReport report, {
  required List<Map<String, dynamic>> transactions,
  required List<Map<String, dynamic>> accounts,
  required String appVersion,
  required DateTime generatedAt,
}) {
  final List<OraXlsxSheet> sheets = <OraXlsxSheet>[
    OraXlsxSheet(
      name: 'الملخص',
      columnWidths: const <double>[26, 34],
      rows: <List<Object?>>[
        <Object?>['البند', 'القيمة'],
        <Object?>['الفترة', report.period.labelAr],
        <Object?>['من', oraStampForFile(report.period.start)],
        <Object?>['إلى', oraStampForFile(report.period.lastDay)],
        <Object?>['عدد الأيام', report.period.dayCount],
        <Object?>['الدخل', report.income],
        <Object?>['المصروف', report.expenseGross],
        <Object?>['الاسترداد', report.refund],
        <Object?>['الصافي', report.net],
        <Object?>['عدد الحركات', report.transactionCount],
        <Object?>['حركات من غير حساب', report.unlinkedCount],
        <Object?>['نسخة التطبيق', appVersion],
        <Object?>['اتعمل في', oraStampForFile(generatedAt)],
      ],
    ),
    OraXlsxSheet(
      name: 'التصنيفات',
      columnWidths: const <double>[26, 16, 12],
      rows: <List<Object?>>[
        <Object?>['التصنيف', 'المبلغ', 'النسبة'],
        for (final OraReportLine line in report.categories)
          <Object?>[line.label, line.amount, '${line.sharePercent}%'],
        if (report.categories.isEmpty)
          <Object?>['مفيش مصروف في الفترة دي', null, null],
      ],
    ),
    OraXlsxSheet(
      name: 'أكبر المتاجر',
      columnWidths: const <double>[30, 16, 10],
      rows: <List<Object?>>[
        <Object?>['المتجر', 'المبلغ', 'مرات'],
        for (final OraReportLine line in report.merchants)
          <Object?>[line.label, line.amount, line.count],
        if (report.merchants.isEmpty)
          <Object?>['مفيش مصروف في الفترة دي', null, null],
      ],
    ),
    OraXlsxSheet(
      name: 'الحسابات',
      columnWidths: const <double>[30, 18, 10],
      rows: <List<Object?>>[
        <Object?>['الحساب', 'الصافي', 'حركات'],
        for (final OraReportAccountLine line in report.accounts)
          <Object?>[line.label, line.net, line.count],
        if (report.accounts.isEmpty)
          <Object?>['مفيش حسابات مسجّلة', null, null],
      ],
    ),
    oraTransactionsSheet(
      oraTransactionRows(transactions, accounts, period: report.period),
    ),
    OraXlsxSheet(
      name: 'ملاحظات',
      columnWidths: const <double>[100],
      rows: <List<Object?>>[
        <Object?>['اللي التقرير مش عارفه'],
        for (final String unknown in report.unknowns) <Object?>[unknown],
      ],
    ),
  ];
  return buildOraXlsx(sheets);
}
