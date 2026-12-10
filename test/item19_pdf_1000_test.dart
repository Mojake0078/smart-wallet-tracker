// Item 19: same statement shape at 1000 rows, for pages/size/time.

import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/export_pdf_text.dart';

void main() {
  test('build 1000-row Arabic statement PDF', () async {
    final Uint8List regular =
        File('assets/fonts/NotoNaskhArabic-Regular.ttf').readAsBytesSync();
    final Uint8List fallback = File('assets/fonts/DejaVuSans.ttf').readAsBytesSync();
    final Uint8List bold =
        File('assets/fonts/NotoNaskhArabic-Bold.ttf').readAsBytesSync();
    final List<StatementRow> rows = <StatementRow>[
      for (int i = 0; i < 1000; i++)
        StatementRow(
          '2026-12-${(i % 28 + 1).toString().padLeft(2, '0')}',
          'شراء من كاري فور فرع ${i % 7 + 1}',
          i.isEven ? 'مصروف' : 'دخل',
          '${(i * 37 + 100).toString()},00 ج.م',
        ),
    ];
    final Stopwatch sw = Stopwatch()..start();
    final Uint8List bytes = await PdfTextExport.build(
      fontRegular: regular,
      fontBold: bold,
      fontFallback: fallback,
      rows: rows,
      subtitle: 'الفترة من 2026-12-01 إلى 2026-12-28 — 1000 عمليات',
      totals: 'الإجمالي: 15,685.75 ج.م',
    );
    sw.stop();
    final Directory out = Directory('/tmp/export_out')..createSync(recursive: true);
    final File f = File('${out.path}/statement_text_1000.pdf')..writeAsBytesSync(bytes);
    // ignore: avoid_print
    print('PDF1000 bytes=${bytes.length} ms=${sw.elapsedMilliseconds} path=${f.path}');
  }, timeout: const Timeout(Duration(minutes: 5)));
}
