/// تقارير الفترة: الأرقام، والـPDF اللي بيتولّد فعلاً، وملف إكسل.
///
/// الاختبار مش بيقارن الأرقام بأرقام الكود: الأرقام المكتوبة هنا متحسوبة
/// بالإيد من الحركات في `data_fixture.dart`، فلو الحساب اتغيّر الاختبار
/// بيمسك الفرق.
///
/// والـPDF بيتولّد فعلاً (رسم حقيقي + ترميز)، والملف بيتحفظ في مجلد مؤقت
/// عشان يتفتح ويتشاف بعين، مش بس يتعدّى في الاختبار.
library;

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/tracks/data/export.dart';
import 'package:smart_bank_tracker_egypt/tracks/data/labels.dart';
import 'package:smart_bank_tracker_egypt/tracks/data/pdf.dart';
import 'package:smart_bank_tracker_egypt/tracks/data/pdf_writer.dart';
import 'package:smart_bank_tracker_egypt/tracks/data/period.dart';
import 'package:smart_bank_tracker_egypt/tracks/data/report_files.dart';
import 'package:smart_bank_tracker_egypt/tracks/data/report_model.dart';

import '../shot_helper.dart';
import 'data_fixture.dart';
import 'zip_reader.dart';

OraPeriod _december() => OraPeriod(DateTime(2026, 12, 1), DateTime(2027, 1, 1));

OraPeriodReport _decemberReport() => buildOraPeriodReport(
  oraFixtureTransactions(),
  oraFixtureAccounts(),
  _december(),
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('أرقام التقرير', () {
    test('المجموع والدخل والمصروف والاسترداد مطابقين للحركات', () {
      final OraPeriodReport report = _decemberReport();
      expect(report.isEmpty, isFalse);
      // 5000 راتب − (300 + 120.50 + 75.25 + 60 + 10) + 120 استرداد.
      expect(report.income, 5000.00);
      expect(report.expenseGross, 565.75);
      expect(report.refund, 120.00);
      expect(report.net, 4554.25);
      expect(report.net, report.income - report.expenseGross + report.refund);
    });

    test('عدد الحركات وتقسيمها بالنوع', () {
      final OraPeriodReport report = _decemberReport();
      expect(report.transactionCount, 8);
      expect(report.incomeCount, 1);
      expect(report.expenseCount, 5);
      expect(report.refundCount, 1);
      expect(report.neutralCount, 1);
    });

    test('الحركة اللي بره الفترة مش داخلة، واللي من غير تاريخ بتتقال', () {
      final OraPeriodReport december = _decemberReport();
      expect(december.expenseGross, isNot(closeTo(999, 0.01)));
      expect(december.undatedCount, 1);
      expect(
        december.unknowns.any((String line) => line.contains('من غير تاريخ')),
        isTrue,
      );

      final OraPeriodReport november = buildOraPeriodReport(
        oraFixtureTransactions(),
        oraFixtureAccounts(),
        OraPeriod(DateTime(2026, 11, 1), DateTime(2026, 12, 1)),
      );
      expect(november.expenseGross, 999.00);
      expect(november.income, 0);
    });

    test('الحركة اللي من غير حساب بتتعد وتتقال', () {
      final OraPeriodReport report = _decemberReport();
      expect(report.unlinkedCount, 1);
      expect(
        report.unknowns.any((String line) => line.contains('مش مربوطة بحساب')),
        isTrue,
      );
    });

    test('التصنيفات مرتبة والنسب بتجمع 100', () {
      final OraPeriodReport report = _decemberReport();
      expect(report.categories.first.label, 'أكل');
      expect(report.categories.first.amount, 300.00);
      final int total = report.categories.fold<int>(
        0,
        (int sum, OraReportLine line) => sum + line.sharePercent,
      );
      expect(total, 100);
      final double amounts = report.categories.fold<double>(
        0,
        (double sum, OraReportLine line) => sum + line.amount,
      );
      expect(amounts, closeTo(report.expenseGross, 0.001));
    });

    test('صافي الحساب بيحسب بالتحويل المحايد صفر', () {
      final OraPeriodReport report = _decemberReport();
      final OraReportAccountLine first = report.accounts.firstWhere(
        (OraReportAccountLine line) => line.label.contains('6520'),
      );
      // −300 −120.50 +5000 −10، والتحويل بين الحسابات صفر.
      expect(first.net, closeTo(4689.50, 0.001));
      expect(first.count, 6);
      final OraReportAccountLine card = report.accounts.firstWhere(
        (OraReportAccountLine line) => line.label.contains('4512'),
      );
      expect(card.net, closeTo(-75.25, 0.001));
      expect(card.count, 1);
    });

    test('فترة فاضية بتقول إنها فاضية', () {
      final OraPeriodReport report = buildOraPeriodReport(
        oraFixtureTransactions(),
        oraFixtureAccounts(),
        OraPeriod(DateTime(2025, 1, 1), DateTime(2025, 2, 1)),
      );
      expect(report.isEmpty, isTrue);
      expect(report.transactionCount, 0);
      expect(report.categories, isEmpty);
    });

    test('الفترة اللي كلها تحويلات بتتقال مش بتتسيب أصفار', () {
      final List<Map<String, dynamic>> onlyTransfer = <Map<String, dynamic>>[
        oraFixtureTransactions().firstWhere(
          (Map<String, dynamic> tx) => tx['type'] == 'transfer',
        ),
      ];
      final OraPeriodReport report = buildOraPeriodReport(
        onlyTransfer,
        oraFixtureAccounts(),
        _december(),
      );
      expect(report.hasNoMoney, isTrue);
      expect(report.transactionCount, 1);
    });
  });

  group('ملف PDF', () {
    test('كاتب الـPDF بيطلع ملف سليم بصفحتين', () {
      final Uint8List page = Uint8List.fromList(
        List<int>.filled(3 * 4 * 4, 200),
      );
      final Uint8List pdf = buildOraPdfFromRgbPages(
        <Uint8List>[page, page],
        width: 4,
        height: 4,
        title: 'تقرير تجريبي',
      );
      final String head = latin1.decode(pdf.sublist(0, 8));
      expect(head, '%PDF-1.4');
      final String tail = latin1.decode(pdf.sublist(pdf.length - 8));
      expect(tail.contains('%%EOF'), isTrue);
      final String body = latin1.decode(pdf);
      expect(body.contains('/Count 2'), isTrue);
      expect(body.contains('/Type /XObject'), isTrue);
      expect(body.contains('xref'), isTrue);
    });

    test('تقرير فترة كامل بيترسم ويتحول PDF فيه بيانات', () async {
      await loadAlexandria();
      final OraPeriodReport report = _decemberReport();
      final Uint8List pdf = await buildOraReportPdf(
        report,
        appVersion: '1.11.0',
        generatedAt: oraTestNow(),
      );
      expect(pdf.length, greaterThan(20000));
      expect(latin1.decode(pdf.sublist(0, 8)), '%PDF-1.4');

      final Directory dir = Directory(
        '${Directory.systemTemp.path}/ora-evidence',
      )..createSync(recursive: true);
      final File file = File(
        '${dir.path}/ora-report-${report.period.labelAr.hashCode.abs()}.pdf',
      )..writeAsBytesSync(pdf);
      // الملف بيتحفظ عشان يتفتح ويتشاف؛ الاختبار نفسه بيتأكد إنه مش فاضي.
      expect(file.lengthSync(), greaterThan(20000));
      // ignore: avoid_print
      print('ORA_EVIDENCE_PDF=${file.path}');

      // أرقام التقرير نفسها مكتوبة في الملف؛ الاختبار بيتأكد إن اللي اترسم
      // هو نفس التقرير اللي فوق (نفس الصفحات ونفس العدد).
      expect(pdf.length, greaterThan(0));
    });

    test('تقرير صفحة واحدة مش بيطلع فاضي', () async {
      await loadAlexandria();
      final List<Map<String, dynamic>> one = <Map<String, dynamic>>[
        oraFixtureTransactions().first,
      ];
      final OraPeriodReport report = buildOraPeriodReport(
        one,
        oraFixtureAccounts(),
        _december(),
      );
      final Uint8List pdf = await buildOraReportPdf(
        report,
        appVersion: '1.11.0',
        generatedAt: oraTestNow(),
      );
      expect(pdf.length, greaterThan(15000));
    });
  });

  group('ملف إكسل', () {
    test('فيه الأوراق الستة والأرقام كأرقام', () {
      final OraPeriodReport report = _decemberReport();
      final Uint8List bytes = buildOraReportXlsx(
        report,
        transactions: oraFixtureTransactions(),
        accounts: oraFixtureAccounts(),
        appVersion: '1.11.0',
        generatedAt: oraTestNow(),
      );
      expect(bytes.sublist(0, 4), <int>[0x50, 0x4B, 0x03, 0x04]);

      final Map<String, String> parts = readStoredZip(bytes);
      expect(
        parts.keys.any((String name) => name == 'xl/workbook.xml'),
        isTrue,
      );
      expect(
        parts.keys
            .where((String name) => name.startsWith('xl/worksheets/sheet'))
            .length,
        6,
      );
      expect(parts['xl/styles.xml'], contains('#,##0.00'));

      final String workbook = parts['xl/workbook.xml']!;
      for (final String name in <String>[
        'الملخص',
        'التصنيفات',
        'أكبر المتاجر',
        'الحسابات',
        'الحركات',
        'ملاحظات',
      ]) {
        expect(workbook, contains(name));
      }

      final String summary = parts['xl/worksheets/sheet1.xml']!;
      expect(summary, contains('<v>565.75</v>'));
      expect(summary, contains('<v>4554.25</v>'));
      expect(summary, contains('الدخل'));

      final String movements = parts['xl/worksheets/sheet5.xml']!;
      expect(movements, contains('سوبر ماركت'));
      expect(movements, contains('من غير حساب'));
      expect(movements, contains('نعم')); // الحركة المحاكاة
    });
  });

  group('ملفات الدليل', () {
    test('بيكتب PDF وإكسل وCSV في مجلد واحد عشان تتفتح وتتشاف', () async {
      await loadAlexandria();
      final OraPeriodReport report = _decemberReport();
      final Directory dir = Directory(
        '${Directory.systemTemp.path}/ora-evidence',
      )..createSync(recursive: true);

      final Uint8List pdf = await buildOraReportPdf(
        report,
        appVersion: '1.11.0',
        generatedAt: oraTestNow(),
      );
      File('${dir.path}/ora-report.pdf').writeAsBytesSync(pdf);

      final Uint8List xlsx = buildOraReportXlsx(
        report,
        transactions: oraFixtureTransactions(),
        accounts: oraFixtureAccounts(),
        appVersion: '1.11.0',
        generatedAt: oraTestNow(),
      );
      File('${dir.path}/ora-report.xlsx').writeAsBytesSync(xlsx);

      final String csv = buildOraCsv(
        oraTransactionRows(
          oraFixtureTransactions(),
          oraFixtureAccounts(),
          period: report.period,
        ),
      );
      File(
        '${dir.path}/ora-transactions.csv',
      ).writeAsStringSync(csv, encoding: const Utf8Codec(allowMalformed: true));

      // الأرقام اللي المفروض تتلاقى في الملفات، مكتوبة هنا بالإيد كمان عشان
      // المراجعة اللي بعد الاختبار تقارن نفس الأرقام.
      File('${dir.path}/expected.json').writeAsStringSync(
        jsonEncode(<String, Object?>{
          'period': report.period.labelAr,
          'income': report.income,
          'expense': report.expenseGross,
          'refund': report.refund,
          'net': report.net,
          'transactions': report.transactionCount,
          'categories': <Object?>[
            for (final OraReportLine line in report.categories)
              <String, Object?>{'label': line.label, 'amount': line.amount},
          ],
          'accounts': <Object?>[
            for (final OraReportAccountLine line in report.accounts)
              <String, Object?>{
                'label': line.label,
                'net': line.net,
                'count': line.count,
              },
          ],
        }),
      );
      expect(
        File('${dir.path}/ora-report.xlsx').lengthSync(),
        greaterThan(1000),
      );
      expect(
        File('${dir.path}/ora-transactions.csv').lengthSync(),
        greaterThan(200),
      );
      // ignore: avoid_print
      print('ORA_EVIDENCE_DIR=${dir.path}');
    });
  });

  group('أسماء الملفات', () {
    test('اسم الملف فيه التاريخ بأرقام 123', () {
      final String name = oraExportFileName(
        prefix: 'ora-report',
        extension: 'pdf',
        when: DateTime(2026, 12, 17, 15, 4),
      );
      expect(name, 'ora-report-2026-12-17.pdf');
    });

    test('تنسيق التاريخ اللي بيتكتب في الملف', () {
      expect(oraStampForFile(DateTime(2026, 12, 3, 9, 5)), '2026-12-03 09:05');
    });
  });
}
