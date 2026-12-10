// Item 19: does the generated PDF hold real, extractable Arabic text?
// Writes the PDF only; the text is extracted outside with pdftotext.

import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/export_pdf_text.dart';

const String mode = String.fromEnvironment('mode', defaultValue: 'bidi');

const List<StatementRow> sample = <StatementRow>[
  StatementRow('2026-12-01', 'شراء من كاري فور', 'مصروف', '47,700.00 ج.م'),
  StatementRow('2026-12-02', 'راتب شهر ديسمبر', 'دخل', '12,500.00 ج.م'),
  StatementRow('2026-12-03', 'تحويل من محمد السيد', 'دخل', '1,000.00 ج.م'),
  StatementRow('2026-12-04', 'سداد فاتورة الكهرباء', 'مصروف', '320.50 ج.م'),
  StatementRow('2026-12-05', 'خصم من ماكرو', 'مصروف', '865.25 ج.م'),
];

void main() {
  test('build Arabic statement PDF', () async {
    final Uint8List regular =
        File('assets/fonts/NotoNaskhArabic-Regular.ttf').readAsBytesSync();
    final Uint8List fallback = File('assets/fonts/DejaVuSans.ttf').readAsBytesSync();
    final Uint8List bold =
        File('assets/fonts/NotoNaskhArabic-Bold.ttf').readAsBytesSync();
    final Stopwatch sw = Stopwatch()..start();
    final Uint8List bytes = await PdfTextExport.build(
      fontRegular: regular,
      fontBold: bold,
      fontFallback: fallback,
      rows: sample,
      subtitle: 'الفترة من 2026-12-01 إلى 2026-12-05 — 5 عمليات',
      totals: 'الإجمالي: 15,685.75 ج.م',
    );
    sw.stop();
    final Directory out = Directory('/tmp/export_out')..createSync(recursive: true);
    final File f = File('${out.path}/statement_text_$mode.pdf')
      ..writeAsBytesSync(bytes);
    // ignore: avoid_print
    print('PDF_TEXT mode=$mode bytes=${bytes.length} ms=${sw.elapsedMilliseconds} path=${f.path}');
  });
}
