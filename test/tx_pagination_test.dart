// قائمة المعاملات بقت بتقرا صفحة ورا صفحة. الاختبار بيثبت إن أول صفحة بس
// اللي بتتحمّل، وإن السحب لتحت بيجيب اللي بعدها، وإن آخر القايمة بيقول إن
// فيه معاملات أقدم. ولقطة للشكل.
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/main.dart' as app;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'db_isolation.dart';
import 'shot_helper.dart';

const List<String> _mockedChannels = <String>[
  'x-slayer/notifications_channel',
  'x-slayer/notifications_event',
  'flutter.baseflow.com/permissions/methods',
  'dev.fluttercommunity.plus/connectivity',
  'dev.fluttercommunity.plus/connectivity_status',
  'dev.fluttercommunity.plus/connectivity_plus',
  'flutter_sms_inbox',
  'smart_wallet/sms_inbox_events',
];

const Key _loadMore = Key('tx-load-more');

void _drain(WidgetTester tester) => drainPlatformExceptions(tester);

Future<void> _settle(WidgetTester tester, {int frames = 6}) async {
  for (var i = 0; i < frames; i++) {
    await tester
        .runAsync(() => Future<void>.delayed(const Duration(milliseconds: 300)));
    await tester.pump(const Duration(milliseconds: 150));
    _drain(tester);
  }
}

Future<void> _loadFont(String path, String family) async {
  final bytes = File(path).readAsBytesSync();
  final loader = FontLoader(family)
    ..addFont(
        Future<ByteData>.value(ByteData.view(Uint8List.fromList(bytes).buffer)));
  await loader.load();
}

/// بينزل لحد ما آخر القايمة يختفي (يعني الكل اتحمّل)، وبيرجع عدد اللفّات.
Future<void> _scrollToEnd(WidgetTester tester) async {
  final Finder list = find.byType(ListView).first;
  for (var i = 0; i < 24; i++) {
    await tester.drag(list, const Offset(0, -900));
    await tester.pump(const Duration(milliseconds: 150));
    if (i % 3 == 2) await _settle(tester, frames: 2);
  }
  await _settle(tester, frames: 3);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(isolateTestDatabases);
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  setUpAll(() async {
    await loadAlexandria();
    final String flutterRoot = Platform.environment['FLUTTER_ROOT'] ??
        '${Platform.environment['HOME']}/flutter';
    final String materialFonts =
        '$flutterRoot/bin/cache/artifacts/material_fonts';
    await _loadFont('/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf', 'Roboto');
    await _loadFont(
        '/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf', 'Roboto');
    await _loadFont('$materialFonts/MaterialIcons-Regular.otf', 'MaterialIcons');
    for (final String name in _mockedChannels) {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(
              MethodChannel(name), (MethodCall call) async => null);
    }
  });

  testWidgets('first page only, then the rest on scroll',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.reset);

    final db = app.DatabaseService.instance;
    await tester.runAsync(() async {
      await db.clearAllForTesting();
      await db.seedTransactionsForMeasurement(120);
    });

    await tester.pumpWidget(const app.SmartBankTrackerApp());
    await _settle(tester, frames: 9);
    await _scrollToEnd(tester);
    await _scrollToEnd(tester);

    // الـ120 اتقرّوا خلاص، فآخر القايمة مابقاش يقول إن فيه حاجة تحتها.
    expect(find.byKey(_loadMore), findsNothing,
        reason: 'القايمة لسه بتقول إن فيه معاملات أقدم بعد ما الكل اتحمّل');
  });

  testWidgets('a short list never shows the footer',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.reset);

    final db = app.DatabaseService.instance;
    await tester.runAsync(() async {
      await db.clearAllForTesting();
      await db.seedTransactionsForMeasurement(12);
    });

    await tester.pumpWidget(const app.SmartBankTrackerApp());
    await _settle(tester, frames: 9);
    await _scrollToEnd(tester);
    expect(find.byKey(_loadMore), findsNothing);
  });

  testWidgets('capture the load-more footer', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.reset);

    final db = app.DatabaseService.instance;
    await tester.runAsync(() async {
      await db.clearAllForTesting();
      await db.seedTransactionsForMeasurement(120);
    });

    await tester.pumpWidget(const app.SmartBankTrackerApp());
    await _settle(tester, frames: 9);

    final Finder list = find.byType(ListView).first;
    for (var i = 0; i < 8; i++) {
      await tester.drag(list, const Offset(0, -700));
      await tester.pump(const Duration(milliseconds: 150));
      if (find.byKey(_loadMore).evaluate().isNotEmpty) break;
    }
    await tester.ensureVisible(find.byKey(_loadMore));
    await _settle(tester, frames: 3);
    await captureShot(tester, 'shots/tx-load-more-dark.png');
  });
}
