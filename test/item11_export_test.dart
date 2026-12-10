// Item 11 numbers: CSV and XLSX export of a 1000-row statement. The files are
// written to /tmp/export_out so an outside reader (python: csv, openpyxl) can
// open them; this test only proves the bytes and the timing.
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/export_csv.dart';
import 'package:smart_bank_tracker_egypt/export_xlsx.dart';

List<ExportRow> _rows(int n) => <ExportRow>[
      for (var i = 0; i < n; i++)
        ExportRow(
          date: DateTime(2026, 1 + (i % 12), 1 + (i % 28), i % 24, i % 60, (i * 7) % 60),
          title: i % 7 == 0 ? 'مطعم "البركة", القاهرة' : 'MERCHANT $i',
          type: i % 5 == 0 ? 'credit' : 'debit',
          amount: 10.0 + i * 3.25,
          category: i % 2 == 0 ? 'طعام وبقالة' : 'مصاريف عامة',
          account: 'NBE ***4512',
          rawSms: 'تم خصم مبلغ ${(10.0 + i * 3.25).toStringAsFixed(2)} جم من بطاقتك ***4512.\nسطر تاني',
        ),
    ];

void main() {
  test('CSV and XLSX for 1000 transactions', () {
    final rows = _rows(1000);
    final out = Directory('/tmp/export_out')..createSync(recursive: true);

    final csvWatch = Stopwatch()..start();
    final csv = CsvExport.build(rows);
    final csvMs = csvWatch.elapsedMilliseconds;
    File('${out.path}/statement.csv').writeAsStringSync(csv);

    final xlsxWatch = Stopwatch()..start();
    final xlsx = XlsxExport.build(rows);
    final xlsxMs = xlsxWatch.elapsedMilliseconds;
    File('${out.path}/statement.xlsx').writeAsBytesSync(xlsx);

    debugPrint('CSV rows=1000 bytes=${csv.length} ms=$csvMs bom=${csv.codeUnitAt(0) == 0xFEFF} '
        'crlf=${csv.contains('\r\n')}');
    debugPrint('XLSX rows=1000 bytes=${xlsx.length} ms=$xlsxMs '
        'zip=${xlsx[0] == 0x50 && xlsx[1] == 0x4B}');

    expect(csv.codeUnitAt(0), 0xFEFF, reason: 'Excel on Arabic Windows needs the BOM');
    expect(csv.contains('\r\n'), isTrue);
    expect(csvMs, lessThan(2000));
    expect(xlsxMs, lessThan(2000));
    expect(xlsx[0], 0x50);
    expect(xlsx[1], 0x4B);
  });

  test('CSV quoting survives commas, quotes and newlines', () {
    final csv = CsvExport.build(<ExportRow>[
      ExportRow(
        date: DateTime(2026, 12, 10, 18, 20, 5),
        title: 'مطعم "البركة", القاهرة',
        type: 'debit',
        amount: 1234.5,
        category: 'طعام وبقالة',
        account: 'CIB ***4456',
        rawSms: 'سطر أول\nسطر تاني, بفاصلة',
      ),
    ]);
    debugPrint('CSV_QUOTE ${csv.split('\r\n')[1]}');
    expect(csv.contains('"مطعم ""البركة"", القاهرة"'), isTrue);
    expect(csv.contains('"سطر أول\nسطر تاني, بفاصلة"'), isTrue);
    expect(csv.contains('2026-12-10'), isTrue);
    expect(csv.contains('1234.50'), isTrue, reason: 'a dot decimal, no grouping');
  });
}
