// Item 11, the PDF half: render a statement with the real Skia renderer, wrap
// those pixels in a PDF, and leave the file where an outside reader can open
// it. This is a headless render, not a device screenshot.
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'dart:ui' show ImageByteFormat;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/export_pdf.dart';

Future<void> _loadFont(String path, String family) async {
  final bytes = File(path).readAsBytesSync();
  final loader = FontLoader(family)
    ..addFont(Future<ByteData>.value(ByteData.view(Uint8List.fromList(bytes).buffer)));
  await loader.load();
}

Widget _statement() {
  final rows = <List<String>>[
    <String>['10/12/2026', 'سحب نقدي ATM فرع الهرم', 'خصم', '2,500.00'],
    <String>['10/12/2026', 'CARREFOUR EGYPT', 'خصم', '1,240.50'],
    <String>['10/12/2026', 'تحويل راتب', 'إضافة', '15,000.00'],
    <String>['09/12/2026', 'سداد فاتورة كهرباء', 'خصم', '640.00'],
    <String>['09/12/2026', 'InstaPay من sara.m', 'إضافة', '3,000.00'],
  ];
  return Directionality(
    textDirection: TextDirection.rtl,
    child: Container(
      color: const Color(0xFFFFFFFF),
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          const Text('محفظتي الذكية — كشف حساب',
              textAlign: TextAlign.right,
              style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: Color(0xFF111827))),
          const SizedBox(height: 6),
          const Text('من 01/12/2026 إلى 10/12/2026 — 5 معاملات',
              textAlign: TextAlign.right, style: TextStyle(fontSize: 13, color: Color(0xFF6B7280))),
          const SizedBox(height: 16),
          Container(height: 2, color: const Color(0xFF111827)),
          const SizedBox(height: 8),
          Row(children: const <Widget>[
            Expanded(flex: 3, child: Text('التاريخ', style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold))),
            Expanded(flex: 6, child: Text('الوصف', style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold))),
            Expanded(flex: 2, child: Text('النوع', style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold))),
            Expanded(flex: 3, child: Text('المبلغ', textAlign: TextAlign.left, style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold))),
          ]),
          const SizedBox(height: 8),
          for (final List<String> r in rows) ...<Widget>[
            Row(children: <Widget>[
              Expanded(flex: 3, child: Text(r[0], style: const TextStyle(fontSize: 13))),
              Expanded(flex: 6, child: Text(r[1], style: const TextStyle(fontSize: 13))),
              Expanded(flex: 2, child: Text(r[2], style: const TextStyle(fontSize: 13))),
              Expanded(flex: 3, child: Text(r[3], textAlign: TextAlign.left, style: const TextStyle(fontSize: 13))),
            ]),
            const SizedBox(height: 10),
            Container(height: 1, color: const Color(0xFFE5E7EB)),
            const SizedBox(height: 10),
          ],
          const SizedBox(height: 8),
          const Text('إجمالي الخصم 4,380.50 ج.م — إجمالي الإضافة 18,000.00 ج.م',
              textAlign: TextAlign.right, style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold)),
        ],
      ),
    ),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    await _loadFont('/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf', 'Roboto');
    await _loadFont('/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf', 'Roboto');
  });

  testWidgets('statement renders and becomes a valid PDF page', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1240, 1754); // A4 at 150 dpi
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final key = GlobalKey();
    // The default font in a widget test is a box-drawing test font, so the
    // family is set explicitly to the DejaVu face loaded above (it carries
    // Arabic). The boundary wraps the content only, so the PDF page is not
    // mostly empty.
    await tester.pumpWidget(MaterialApp(
      theme: ThemeData(fontFamily: 'Roboto'),
      // A Material ancestor is required: without it every Text gets Flutter's
      // debug style (red, underlined) instead of the theme's text style.
      home: Material(
        color: const Color(0xFFFFFFFF),
        child: Align(
        alignment: Alignment.topLeft,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            RepaintBoundary(
              key: key,
              // A4 proportion at 800 px wide, so the PDF maps the page 1:1.
              child: SizedBox(width: 800, height: 800 * 841.89 / 595.28, child: _statement()),
            ),
          ],
        ),
        ),
      ),
    ));
    await tester.pumpAndSettle();

    final boundary = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    Uint8List? rgba;
    await tester.runAsync(() async {
      final image = await boundary.toImage(pixelRatio: 2.0);
      final data = await image.toByteData(format: ImageByteFormat.rawRgba);
      rgba = data!.buffer.asUint8List();
      final rgb = PdfExport.rgbFromRgba(rgba!);
      final watch = Stopwatch()..start();
      final pdf = PdfExport.imagePage(
        width: image.width,
        height: image.height,
        rgb: rgb,
        title: 'كشف حساب',
      );
      final ms = watch.elapsedMilliseconds;
      final out = Directory('/tmp/export_out')..createSync(recursive: true);
      File('${out.path}/statement.pdf').writeAsBytesSync(pdf);
      debugPrint('PDF image=${image.width}x${image.height} rgb=${rgb.length} bytes=${pdf.length} ms=$ms '
          'head=${String.fromCharCodes(pdf.take(8))} eof=${String.fromCharCodes(pdf.skip(pdf.length - 6))}');
      expect(String.fromCharCodes(pdf.take(5)), '%PDF-');
      expect(String.fromCharCodes(pdf.skip(pdf.length - 6)).trim(), '%%EOF');
    });
    expect(rgba, isNotNull);
  });
}
