// Render of the two analytics charts, at 360 logical width, so the shapes can be
// looked at. Headless widget render, not a device screenshot.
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

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    await _loadFont('/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf', 'Roboto');
    await _loadFont('/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf', 'Roboto');
  });

  testWidgets('analytics charts at 360 wide', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(360, 560);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final rows = <Map<String, dynamic>>[];
    final spend = <double>[900, 1240, 700, 1580, 1120, 860, 1430, 990, 1710, 1250, 640, 1380];
    for (var i = 0; i < 12; i++) {
      rows.add(_row('2026-${(i + 1).toString().padLeft(2, '0')}-05T10:00:00', 'debit', spend[i] * 0.55,
          'طعام وبقالة', 'CARREFOUR'));
      rows.add(_row('2026-${(i + 1).toString().padLeft(2, '0')}-12T10:00:00', 'debit', spend[i] * 0.3,
          'فواتير واتصالات', 'VODAFONE EGYPT'));
      rows.add(_row('2026-${(i + 1).toString().padLeft(2, '0')}-20T10:00:00', 'debit', spend[i] * 0.15,
          'مواصلات ووقود', 'UBER EGYPT'));
    }
    final analytics = Analytics(rows);
    final series = analytics.lastMonths(DateTime(2026, 12), 12);
    final december = analytics.month(DateTime(2026, 12));

    await tester.pumpWidget(MaterialApp(
      theme: ThemeData(fontFamily: 'Roboto'),
      debugShowCheckedModeBanner: false,
      home: Material(
        color: const Color(0xFF060B16),
        child: Directionality(
          textDirection: TextDirection.rtl,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                MonthlyExpenseBars(series: series),
                const SizedBox(height: 14),
                CategoryBars(byCategory: december.byCategory),
              ],
            ),
          ),
        ),
      ),
    ));
    await tester.pumpAndSettle();
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('shots/analytics-360.png'));
    debugPrint('CHART december=${december.line}');
  });
}
