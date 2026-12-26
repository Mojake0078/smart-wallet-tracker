// التقرير الشهري: رقم واحد للشهر، ونص جاهز للمشاركة.
//
// الأرقام بتتجمّع من نفس دوال `spending.dart` اللي التحليلات بتستخدمها، فمفيش
// رقمين لنفس الحاجة. الملف ده منطق ونصوص بس — مفيش ويدجتس ومفيش قاعدة بيانات،
// عشان الاختبار يتحقق من الرقم والنص من غير شاشة.
import 'dart:io';
import 'dart:typed_data';

import 'package:path/path.dart' as p;

import 'analytics_range.dart';
import 'money_format.dart';
import 'spending.dart';
import 'app_name.dart';

/// سطر في «أكبر المصارف»: اسم التاجر، مبلغه، ونسبته من إجمالي مصروف الشهر.
class MonthlyReportLine {
  const MonthlyReportLine({
    required this.label,
    required this.amount,
    required this.share,
  });

  final String label;
  final double amount;

  /// نسبة من إجمالي الخصومات قبل الاسترداد (0..1).
  final double share;
}

/// تقرير شهر واحد.
class MonthlyReport {
  const MonthlyReport({
    required this.year,
    required this.month,
    required this.income,
    required this.expense,
    required this.refund,
    required this.net,
    required this.transactionCount,
    required this.top,
  });

  final int year;
  final int month;
  final double income;

  /// إجمالي الخصومات قبل خصم الاسترداد — نفس معنى «المصروف» في التحليلات.
  final double expense;

  /// الاسترداد والكاش باك اللي رجع في الشهر.
  final double refund;

  /// الصافي = الدخل − المصروف + الاسترداد.
  final double net;
  final int transactionCount;
  final List<MonthlyReportLine> top;

  DateTime get monthDate => DateTime(year, month);

  bool get isEmpty => transactionCount == 0;
}

const List<String> _arabicMonths = <String>[
  'يناير',
  'فبراير',
  'مارس',
  'أبريل',
  'مايو',
  'يونيو',
  'يوليو',
  'أغسطس',
  'سبتمبر',
  'أكتوبر',
  'نوفمبر',
  'ديسمبر',
];

const List<String> _englishMonths = <String>[
  'January',
  'February',
  'March',
  'April',
  'May',
  'June',
  'July',
  'August',
  'September',
  'October',
  'November',
  'December',
];

/// «ديسمبر ٢٠٢٦» أو «December 2026».
String reportMonthLabel(int year, int month, {required bool arabic}) {
  final int index = (month - 1).clamp(0, 11);
  return arabic
      ? '${_arabicMonths[index]} $year'
      : '${_englishMonths[index]} $year';
}

/// المبلغ بنفس تنسيق التطبيق، والعملة بكلمة التقرير: «ج.م» في العربي وEGP في
/// الإنجليزي. الرقم نفسه من `formatMoney` عشان مايختلفش عن باقي الشاشات.
String reportMoney(double value, {required bool arabic}) => arabic
    ? formatMoney(value)
    : 'EGP ${formatMoney(value, withCurrency: false)}';

/// وقت الحركة: وقت الرسالة نفسها لو موجود، وإلا وقت التسجيل — نفس ترتيب
/// `spending.dart`، عشان عدّ المعاملات مايخالفش تجميع الأرقام.
DateTime? _whenOf(Map<String, dynamic> tx) {
  final Object? raw = tx['received_at'] ?? tx['created_at'];
  if (raw == null) return null;
  return DateTime.tryParse(raw.toString());
}

/// بيبني تقرير الشهر من كل المعاملات.
MonthlyReport buildMonthlyReport(
  List<Map<String, dynamic>> transactions, {
  required DateTime month,
  int topCount = 5,
}) {
  final DateRange range = monthDateRange(month);
  final PeriodTotals totals = periodTotals(transactions, range);
  final List<Map<String, dynamic>> spent = spendingTransactionsIn(
    transactions,
    range,
  );

  // التجميع باسم التاجر زي ما هو مكتوب في الصف. الصف اللي مالوش اسم بيتجمّع
  // تحت «—» بدل ما يختفي من الترتيب.
  final Map<String, double> byMerchant = <String, double>{};
  for (final Map<String, dynamic> row in spent) {
    final String label = (row['title'] ?? '').toString().trim();
    final String key = label.isEmpty ? '—' : label;
    final double amount = (row['amount'] as num?)?.toDouble() ?? 0;
    byMerchant[key] = (byMerchant[key] ?? 0) + amount;
  }
  final List<MapEntry<String, double>> ordered = byMerchant.entries.toList()
    ..sort(
      (MapEntry<String, double> a, MapEntry<String, double> b) =>
          b.value.compareTo(a.value),
    );

  final List<MonthlyReportLine> top = <MonthlyReportLine>[
    for (final MapEntry<String, double> entry in ordered.take(topCount))
      MonthlyReportLine(
        label: entry.key,
        amount: entry.value,
        share: totals.expenseGross <= 0 ? 0 : entry.value / totals.expenseGross,
      ),
  ];

  var count = 0;
  for (final Map<String, dynamic> tx in transactions) {
    final DateTime? when = _whenOf(tx);
    if (when != null && range.contains(when)) count++;
  }

  return MonthlyReport(
    year: month.year,
    month: month.month,
    income: totals.income,
    expense: totals.expenseGross,
    refund: totals.refund,
    net: totals.net,
    transactionCount: count,
    top: top,
  );
}

/// النص اللي بيتبعت في شيت المشاركة. عربي أو إنجليزي، بنفس الأرقام.
String monthlyReportText(MonthlyReport report, {required bool arabic}) {
  final String monthLabel = reportMonthLabel(
    report.year,
    report.month,
    arabic: arabic,
  );
  final StringBuffer out = StringBuffer();
  if (arabic) {
    out.writeln('تقرير $monthLabel — $kAppName');
    out.writeln('الدخل: ${reportMoney(report.income, arabic: true)}');
    out.writeln('المصروف: ${reportMoney(report.expense, arabic: true)}');
    if (report.refund > 0) {
      out.writeln('الاسترداد: ${reportMoney(report.refund, arabic: true)}');
    }
    out.writeln('الصافي: ${reportMoney(report.net, arabic: true)}');
    if (report.top.isNotEmpty) {
      out.writeln('أكبر ${report.top.length} مصارف:');
      for (var i = 0; i < report.top.length; i++) {
        final MonthlyReportLine line = report.top[i];
        out.writeln(
          '${i + 1}. ${line.label} — '
          '${reportMoney(line.amount, arabic: true)} '
          '(${(line.share * 100).round()}%)',
        );
      }
    }
    out.write('عدد المعاملات: ${report.transactionCount}');
  } else {
    out.writeln('$monthLabel report — $kAppNameEn');
    out.writeln('Income: ${reportMoney(report.income, arabic: false)}');
    out.writeln('Spent: ${reportMoney(report.expense, arabic: false)}');
    if (report.refund > 0) {
      out.writeln('Refunds: ${reportMoney(report.refund, arabic: false)}');
    }
    out.writeln('Net: ${reportMoney(report.net, arabic: false)}');
    if (report.top.isNotEmpty) {
      out.writeln('Top ${report.top.length}:');
      for (var i = 0; i < report.top.length; i++) {
        final MonthlyReportLine line = report.top[i];
        out.writeln(
          '${i + 1}. ${line.label} — '
          '${reportMoney(line.amount, arabic: false)} '
          '(${(line.share * 100).round()}%)',
        );
      }
    }
    out.write('Transactions: ${report.transactionCount}');
  }
  return out.toString();
}

/// بيكتب بايتات صورة التقرير في ملف مؤقت باسم الشهر، ويرجّعه للمشاركة.
/// الملف في مجلد مؤقت بتاع التطبيق: بيتشال مع النظام، ومش بيتخزن في بيانات
/// المستخدم.
Future<File> writeReportImage(Uint8List bytes, String fileName) async {
  final Directory dir = await Directory.systemTemp.createTemp('report');
  final File file = File(p.join(dir.path, fileName));
  await file.writeAsBytes(bytes, flush: true);
  return file;
}

/// اسم ملف الصورة اللي بيتشارك.
String monthlyReportFileName(MonthlyReport report, {String extension = 'png'}) {
  final String m = report.month.toString().padLeft(2, '0');
  return 'monthly-report-${report.year}-$m.$extension';
}
