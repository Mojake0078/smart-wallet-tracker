// Preview renders of the analytics numbers, dark and light, at 360 wide, for
// Mohamed to look at. Headless widget render (DejaVu fonts, no status bar), not
// a device screenshot.
//
// The two charts are the real widgets. The merchant / delta / quality lines are
// plain text rows built here only so the numbers are visible; they are not a
// design proposal.
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/analytics.dart';
import 'package:smart_bank_tracker_egypt/analytics_charts.dart';

Future<void> _loadFont(String path, String family) async {
  final bytes = File(path).readAsBytesSync();
  final loader = FontLoader(family)
    ..addFont(Future<ByteData>.value(ByteData.view(Uint8List.fromList(bytes).buffer)));
  await loader.load();
}

Map<String, dynamic> _row(String created, String type, double amount, String category, String title) =>
    <String, dynamic>{
      'account_id': 1,
      'title': title,
      'type': type,
      'amount': amount,
      'category': category,
      'raw_sms': '$title $created',
      'created_at': created,
    };

String _fmt(double v) {
  final String s = v.abs().toStringAsFixed(2);
  final int dot = s.indexOf('.');
  final String whole = s.substring(0, dot);
  final StringBuffer out = StringBuffer();
  for (int i = 0; i < whole.length; i++) {
    if (i > 0 && (whole.length - i) % 3 == 0) out.write(',');
    out.write(whole[i]);
  }
  return '${v < 0 ? '-' : ''}$out${s.substring(dot)}';
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    // The app declares no font of its own, so on Android the Arabic is drawn by
    // the system UI font. Noto Sans Arabic UI is that font; DejaVu is loaded
    // only as a fallback for the punctuation Noto lacks.
    await _loadFont('/usr/share/fonts/truetype/noto/NotoSansArabicUI-Regular.ttf', 'Roboto');
    await _loadFont('/usr/share/fonts/truetype/noto/NotoSansArabicUI-Bold.ttf', 'Roboto');
    await _loadFont('/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf', 'Fallback');
  });

  final List<Map<String, dynamic>> rows = <Map<String, dynamic>>[];
  final List<double> spend = <double>[900, 1240, 700, 1580, 1120, 860, 1430, 990, 1710, 1250, 640, 1380];
  for (var i = 0; i < 12; i++) {
    final String m = (i + 1).toString().padLeft(2, '0');
    rows.add(_row('2026-$m-05T10:00:00', 'debit', spend[i] * 0.55, 'طعام وبقالة', 'CARREFOUR'));
    rows.add(_row('2026-$m-12T10:00:00', 'debit', spend[i] * 0.30, 'فواتير واتصالات', 'VODAFONE EGYPT'));
    rows.add(_row('2026-$m-20T10:00:00', 'debit', spend[i] * 0.15, 'مواصلات ووقود', 'UBER EGYPT'));
    rows.add(_row('2026-$m-25T10:00:00', 'credit', 15000, 'دخل', 'راتب'));
  }

  final Analytics analytics = Analytics(rows);
  final List<MonthSummary> series = analytics.lastMonths(DateTime(2026, 12), 12);
  final MonthSummary december = analytics.month(DateTime(2026, 12));
  final MonthDelta delta = analytics.compare(DateTime(2026, 12));
  final DataQuality quality = analytics.quality();

  Widget body({required bool dark}) {
    final Color bg = dark ? const Color(0xFF060B16) : const Color(0xFFF4F5F7);
    final Color fg = dark ? Colors.white : const Color(0xFF101820);
    final TextStyle head = TextStyle(color: fg, fontSize: 13, fontWeight: FontWeight.bold);
    final TextStyle mono = TextStyle(color: dark ? const Color(0xFF9FB3C8) : const Color(0xFF44515C), fontSize: 11);
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Container(
        color: bg,
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Text('MONTH — المصروف الصافي آخر ١٢ شهر', style: head),
            const SizedBox(height: 8),
            MonthlyExpenseBars(series: series),
            const SizedBox(height: 18),
            Text('DELTA — ديسمبر مقابل نوفمبر', style: head),
            const SizedBox(height: 6),
            Text('${_fmt(delta.current)} مقابل ${_fmt(delta.previous)}'
                ' • الفرق ${_fmt(delta.delta)}'
                ' • ${delta.percent == null ? '—' : '${delta.percent!.toStringAsFixed(1)}%'}', style: mono),
            const SizedBox(height: 18),
            Text('TOP — الفئات', style: head),
            const SizedBox(height: 8),
            CategoryBars(byCategory: december.byCategory),
            const SizedBox(height: 18),
            Text('TOP — التجار', style: head),
            const SizedBox(height: 6),
            for (final MerchantTotal m in december.topMerchants.take(4))
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Row(children: <Widget>[
                  Expanded(child: Text(m.name, style: mono)),
                  Text('${m.count} عملية', style: mono),
                  const SizedBox(width: 10),
                  Text(_fmt(m.amount), style: mono),
                ]),
              ),
            const SizedBox(height: 14),
            Text('QUALITY — جودة البيانات', style: head),
            const SizedBox(height: 6),
            Text('${quality.total} عملية • ${quality.noAccount} بدون حساب • '
                '${quality.unknownCategory} فئة غير معروفة • '
                '${quality.badAmount + quality.badDate + quality.duplicateSms} مشكلة',
                style: mono),
          ],
        ),
      ),
    );
  }

  for (final bool dark in <bool>[true, false]) {
    testWidgets('analytics preview ${dark ? 'dark' : 'light'}', (WidgetTester tester) async {
      tester.view.physicalSize = const Size(360, 760);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          fontFamily: 'Roboto',
          fontFamilyFallback: const <String>['Fallback'],
        ),
        home: Material(child: body(dark: dark)),
      ));
      await tester.pumpAndSettle();
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('shots/analytics-preview-${dark ? 'dark' : 'light'}-360.png'),
      );
      debugPrint('PREVIEW ${dark ? 'dark' : 'light'} delta=${delta.line} quality=${quality.line}');
    });
  }
}
