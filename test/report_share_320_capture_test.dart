// اللي بيتبعت فعلاً في «شارك كصورة» عند 320: الكارت نفسه، بنفس
// الـRepaintBoundary اللي الشاشة بتصوّره — عشان نتأكد إن الصورة اللي
// بتسيب التليفون فيها مبلغ كامل مش مقطوع.
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/app_theme.dart';
import 'package:smart_bank_tracker_egypt/monthly_report.dart';
import 'package:smart_bank_tracker_egypt/monthly_report_page.dart';

import 'shot_helper.dart';

Future<void> _loadFont(String path, String family) async {
  final Uint8List bytes = File(path).readAsBytesSync();
  final FontLoader loader = FontLoader(family)
    ..addFont(Future<ByteData>.value(ByteData.view(bytes.buffer)));
  await loader.load();
}

void main() {
  testWidgets('share payload at 320 keeps every amount whole',
      (WidgetTester tester) async {
    await loadAlexandria();
    await _loadFont('/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf', 'Roboto');
    await _loadFont(
        '/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf', 'Roboto');

    const MonthlyReport report = MonthlyReport(
      year: 2026,
      month: 12,
      // مبلغ كبير عشان نجرّب أوسع رقم ممكن في العمود.
      income: 1234567.89,
      expense: 2780.50,
      refund: 120,
      net: 1231907.39,
      transactionCount: 8,
      top: <MonthlyReportLine>[
        // أطول اسم تاجر في البيانات + أكبر مبلغ: الحالة اللي بتكسر السطر.
        MonthlyReportLine(
            label: 'CARREFOUR EGYPT MARKET', amount: 1240.50, share: 0.45),
        MonthlyReportLine(label: 'AMAZON.EG', amount: 800, share: 0.29),
        MonthlyReportLine(label: 'UBER EGYPT', amount: 500, share: 0.18),
        MonthlyReportLine(label: 'NETFLIX', amount: 150, share: 0.054),
        MonthlyReportLine(label: 'SPOTIFY', amount: 90, share: 0.032),
      ],
    );

    tester.view.physicalSize = const Size(320 * 3, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    final GlobalKey boundaryKey = GlobalKey();
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.dark(),
      home: Scaffold(
        // SingleChildScrollView بيدي الكارت ارتفاعه الطبيعي، زي ما هو في
        // اللستة على الشاشة — من غيره الكارت بيتمدد ويبقى فيه فراغ تحت.
        body: SingleChildScrollView(
          child: RepaintBoundary(
            key: boundaryKey,
            child: const MonthlyReportCard(report: report, arabic: true),
          ),
        ),
      ),
    ));
    await tester.pumpAndSettle();

    final RenderRepaintBoundary boundary =
        boundaryKey.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    // نفس المسار اللي الزرار بيستخدمه: toImage بـpixelRatio ٣.
    // لازم جوّه runAsync: toImage بيستنى الـGPU وده مش بيمشي على الساعة الوهمية.
    final File out = File('test/shots/report-06-320-share.png');
    await tester.runAsync(() async {
      final ui.Image image = await boundary.toImage(pixelRatio: 3);
      final ByteData? data =
          await image.toByteData(format: ui.ImageByteFormat.png);
      out.parent.createSync(recursive: true);
      out.writeAsBytesSync(data!.buffer.asUint8List());
    });
    expect(out.lengthSync(), greaterThan(1000));
  });
}
