/// تصدير الحركات: الصفوف، والـCSV، وورقة إكسل، والنطاق.
library;

import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/tracks/data/export.dart';
import 'package:smart_bank_tracker_egypt/tracks/data/period.dart';
import 'package:smart_bank_tracker_egypt/tracks/data/xlsx.dart';

import 'data_fixture.dart';
import 'zip_reader.dart';

void main() {
  group('صفوف التصدير', () {
    test('عمود لكل حقل، وصف لكل حركة في الفترة', () {
      final List<List<Object?>> rows = oraTransactionRows(
        oraFixtureTransactions(),
        oraFixtureAccounts(),
        period: OraPeriod(DateTime(2026, 12, 1), DateTime(2027, 1, 1)),
      );
      expect(rows.first, kOraTransactionHeaders);
      expect(rows.length - 1, 8);
      // الأقدم الأول: التصدير بيتقرا زي الكشف.
      expect(rows[1][0], '2026-12-02 10:15');
      expect(rows[1][1], 'خصم');
      expect(rows[1][2], 300.00);
      expect(rows[1][3], 'أكل');
      expect(rows[1][4], 'سوبر ماركت');
      expect(rows[1][5], contains('6520'));
    });

    test('من غير فترة: كل الحركات، واللي من غير تاريخ بتتكتب كده', () {
      final List<List<Object?>> rows = oraTransactionRows(
        oraFixtureTransactions(),
        oraFixtureAccounts(),
      );
      expect(rows.length - 1, oraFixtureTransactions().length);
      final List<Object?> undated = rows.firstWhere(
        (List<Object?> row) => row[0] == 'من غير تاريخ',
      );
      expect(undated[4], 'من غير تاريخ');
    });

    test('الحركة اللي من غير حساب بتتكتب «من غير حساب» مش فاضية', () {
      final List<List<Object?>> rows = oraTransactionRows(
        oraFixtureTransactions(),
        oraFixtureAccounts(),
        period: OraPeriod(DateTime(2026, 12, 1), DateTime(2027, 1, 1)),
      );
      final List<Object?> unlinked = rows.firstWhere(
        (List<Object?> row) => row[4] == 'حاجة صغيرة',
      );
      expect(unlinked[5], 'من غير حساب');
    });

    test('الحركة المحاكاة معلمة', () {
      final List<List<Object?>> rows = oraTransactionRows(
        oraFixtureTransactions(),
        oraFixtureAccounts(),
        period: OraPeriod(DateTime(2026, 12, 1), DateTime(2027, 1, 1)),
      );
      final List<Object?> simulated = rows.firstWhere(
        (List<Object?> row) => row[4] == 'حركة محاكاة',
      );
      expect(simulated.last, 'نعم');
    });
  });

  group('CSV', () {
    test('بيبدأ بعلامة الترميز وكل سطر بينتهي CRLF', () {
      final String csv = buildOraCsv(<List<Object?>>[
        kOraTransactionHeaders,
        <Object?>[
          '2026-12-02 10:15',
          'خصم',
          300.0,
          'أكل',
          'سوبر ماركت',
          'CIB • 6520',
          'CIB',
          '',
          'لا',
        ],
      ]);
      expect(csv.startsWith('\uFEFF'), isTrue);
      expect(csv.endsWith('\r\n'), isTrue);
      expect(csv.split('\r\n').length, 3); // سطرين + آخر فاضي بعد CRLF
      expect(csv, contains('300.00'));
      // الأرقام بدون فواصل آلاف: الفاصلة كانت هتتقري كعمود جديد.
      expect(csv, isNot(contains('1,234')));
    });

    test('الفاصلة والتنصيص والسطر الجديد بيتلفّوا في علامات تنصيص', () {
      final String csv = buildOraCsv(<List<Object?>>[
        <Object?>['عادي', 'فيه, فاصلة', 'فيه "تنصيص"', 'سطر\nجديد'],
      ]);
      expect(csv, contains('"فيه, فاصلة"'));
      expect(csv, contains('"فيه ""تنصيص"""'));
      expect(csv, contains('"سطر\nجديد"'));
    });

    test('الخانة الفاضية بتتكتب فاضية مش «null»', () {
      final String csv = buildOraCsv(<List<Object?>>[
        <Object?>[null, 'x'],
      ]);
      expect(csv.contains('null'), isFalse);
    });
  });

  group('ورقة إكسل', () {
    test('المبلغ رقم بخانتين عشريتين، والعدد الصحيح من غير كسور', () {
      final Uint8List bytes = buildOraXlsx(<OraXlsxSheet>[
        oraTransactionsSheet(<List<Object?>>[
          kOraTransactionHeaders,
          <Object?>[
            '2026-12-02 10:15',
            'خصم',
            300.0,
            'أكل',
            'سوبر ماركت',
            'CIB • 6520',
            'CIB',
            '',
            'لا',
          ],
          <Object?>['إجمالي', null, 3, null, null, null, null, null, null],
        ]),
      ]);
      final Map<String, String> parts = readStoredZip(bytes);
      final String sheet = parts['xl/worksheets/sheet1.xml']!;
      expect(sheet, contains('<v>300.00</v>'));
      expect(sheet, contains('<v>3</v>'));
      expect(sheet, contains('xml:space="preserve"'));
      expect(parts.keys.contains('xl/styles.xml'), isTrue);
    });

    test('اسم الورقة الطويل بيتقص والأسماء الممنوعة بتتشال', () {
      final Uint8List bytes = buildOraXlsx(<OraXlsxSheet>[
        OraXlsxSheet(
          name: 'اسم طويل جداً جداً جداً جداً جداً جداً جداً [ممنوع]/',
          rows: <List<Object?>>[
            <Object?>['x'],
          ],
        ),
      ]);
      final String workbook = readStoredZip(bytes)['xl/workbook.xml']!;
      final RegExpMatch? match = RegExp(r'name="([^"]+)"').firstMatch(workbook);
      expect(match, isNotNull);
      expect(match!.group(1)!.length, lessThanOrEqualTo(31));
      expect(match.group(1)!.contains('['), isFalse);
      expect(match.group(1)!.contains('/'), isFalse);
    });

    test('كل ملف xlsx فيه الأجزاء اللي إكسل محتاجها', () {
      final Uint8List bytes = buildOraXlsx(<OraXlsxSheet>[
        OraXlsxSheet(
          name: 'ورقة',
          rows: <List<Object?>>[
            <Object?>['أ'],
          ],
        ),
      ]);
      final Map<String, String> parts = readStoredZip(bytes);
      for (final String required in <String>[
        '[Content_Types].xml',
        '_rels/.rels',
        'xl/workbook.xml',
        'xl/_rels/workbook.xml.rels',
        'xl/styles.xml',
        'xl/worksheets/sheet1.xml',
      ]) {
        expect(parts.containsKey(required), isTrue, reason: 'ناقص $required');
      }
      // UTF-8 صريح في الإعلان، والعربي مكتوب زي ما هو.
      expect(
        utf8.decode(utf8.encode(parts['xl/worksheets/sheet1.xml']!)),
        contains('أ'),
      );
    });
  });

  group('الفترات', () {
    test('الفترات الجاهزة بتحسب صح', () {
      final DateTime now = oraTestNow();
      expect(
        oraPeriodFor(OraPeriodPreset.thisMonth, now).labelAr,
        'من 1 ديسمبر 2026 إلى 31 ديسمبر 2026',
      );
      expect(
        oraPeriodFor(OraPeriodPreset.lastMonth, now).labelAr,
        'من 1 نوفمبر 2026 إلى 30 نوفمبر 2026',
      );
      expect(oraPeriodFor(OraPeriodPreset.last30Days, now).dayCount, 30);
      expect(
        oraPeriodFor(OraPeriodPreset.thisYear, now).start,
        DateTime(2026, 1, 1),
      );
      expect(
        oraPeriodFor(OraPeriodPreset.lastYear, now).endExclusive,
        DateTime(2026, 1, 1),
      );
    });

    test('فترة «كل الحركات» بتغطي من أول حركة لآخرها', () {
      final List<DateTime> stamps = <DateTime>[
        DateTime(2026, 11, 20, 13),
        DateTime(2026, 12, 15, 8),
        DateTime(2026, 12, 2, 10),
      ];
      final OraPeriod all = oraAllTimePeriod(stamps, oraTestNow());
      expect(all.start, DateTime(2026, 11, 20));
      expect(all.contains(DateTime(2026, 12, 15, 8)), isTrue);
      expect(all.contains(DateTime(2026, 12, 16)), isFalse);
    });

    test('فترة اليوم داخلة وخارجة صح عند نص الليل', () {
      final OraPeriod day = OraPeriod.day(DateTime(2026, 12, 17, 15));
      expect(day.contains(DateTime(2026, 12, 17, 0, 0)), isTrue);
      expect(day.contains(DateTime(2026, 12, 17, 23, 59, 59)), isTrue);
      expect(day.contains(DateTime(2026, 12, 18, 0, 0)), isFalse);
      expect(day.contains(DateTime(2026, 12, 16, 23, 59)), isFalse);
    });
  });
}
