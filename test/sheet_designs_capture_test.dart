// لقطات تلات اتجاهات تصميم ورقة تفاصيل المعاملة، 411x914، من نفس شجرة
// الويدجت (مكوّنات التطبيق الحقيقية) — مش رسومات.
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/sheet_designs.dart';
import 'shot_helper.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'db_isolation.dart';

Future<void> _loadFont(String path, String family) async {
  final bytes = File(path).readAsBytesSync();
  final loader = FontLoader(family)
    ..addFont(
        Future<ByteData>.value(ByteData.view(Uint8List.fromList(bytes).buffer)));
  await loader.load();
}

Future<void> _shot(WidgetTester tester, String path) => captureShot(tester, path);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  // قاعدة بيانات الملف ده لوحده: الاختبارات بتشتغل مع بعض في نفس
  // العملية، وأي ملف تاني بيمسح بياناته كان بيمسح اللي هنا كمان.
  setUpAll(isolateTestDatabases);

  setUpAll(() async {
    await loadAlexandria();
    final String flutterRoot = Platform.environment['FLUTTER_ROOT'] ??
        '${Platform.environment['HOME']}/flutter';
    await _loadFont(
        '/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf', 'Roboto');
    await _loadFont(
        '/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf', 'Roboto');
    await _loadFont(
        '$flutterRoot/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
        'MaterialIcons');
  });

  Future<void> pumpSheet(WidgetTester tester, Widget sheet,
      {bool light = false}) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: light
            ? ThemeData(brightness: Brightness.light,
                scaffoldBackgroundColor: const Color(0xFFEFF1F5))
            : ThemeData(brightness: Brightness.dark,
                scaffoldBackgroundColor: const Color(0xFF0B0F10),
                cardColor: const Color(0xFF16202A)),
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: Scaffold(
            body: Align(
              alignment: Alignment.bottomCenter,
              child: SingleChildScrollView(child: sheet),
            ),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 200));
  }

  testWidgets('direction A', (WidgetTester tester) async {
    await pumpSheet(tester, const SheetDesignA(), light: true);
    await _shot(tester, 'shots/design-A-ora.png');
  });

  testWidgets('direction B', (WidgetTester tester) async {
    await pumpSheet(tester, const SheetDesignB());
    await _shot(tester, 'shots/design-B-grouped.png');
  });

  testWidgets('direction C', (WidgetTester tester) async {
    await pumpSheet(tester, const SheetDesignC());
    await _shot(tester, 'shots/design-C-card.png');
  });
}
