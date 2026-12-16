// إثبات إن موجة الضغط بتوصل للصف: بنمسك الصف من غير ما نسيب الإصبع
// (startGesture) عشان الموجة تبدأ من غير ما الصف ينفّذ حاجة، وبنصوّر
// فريم وهي شغالة.
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/main.dart' as app;
import 'package:smart_bank_tracker_egypt/settings_page.dart';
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

Future<void> _loadFont(String path, String family) async {
  final bytes = File(path).readAsBytesSync();
  final loader = FontLoader(family)
    ..addFont(
        Future<ByteData>.value(ByteData.view(Uint8List.fromList(bytes).buffer)));
  await loader.load();
}

Future<void> _settle(WidgetTester tester, {int frames = 8}) async {
  for (var i = 0; i < frames; i++) {
    await tester
        .runAsync(() => Future<void>.delayed(const Duration(milliseconds: 300)));
    await tester.pump(const Duration(milliseconds: 150));
    drainPlatformExceptions(tester);
  }
}

Future<void> _shot(WidgetTester tester, String name) async {
  final bool previous = autoUpdateGoldenFiles;
  autoUpdateGoldenFiles = true;
  try {
    await expectLater(
        find.byType(MaterialApp), matchesGoldenFile('shots/$name.png'));
  } finally {
    autoUpdateGoldenFiles = previous;
  }
}

Future<void> _openSettingsAndPress(WidgetTester tester, String name,
    {bool light = false}) async {
  FlutterError.onError = (FlutterErrorDetails d) {};
  tester.view.physicalSize = const Size(1080, 2400);
  tester.view.devicePixelRatio = 2.625;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(const app.SmartBankTrackerApp());
  await _settle(tester, frames: 10);
  await tester.tap(find.text('الإعدادات').last);
  await _settle(tester, frames: 3);
  if (light) {
    await tester.tap(find.byTooltip('تبديل الوضع الليلي والنهاري').first);
    await _settle(tester, frames: 8);
  }

  // صف «مسح كل الرسائل» — جوّه كارت _card.
  final Finder row = find.byKey(const Key('settings-clear-messages'));
  expect(row, findsOneWidget, reason: 'صف الإعدادات مش موجود');
  await tester.ensureVisible(row);
  await _settle(tester, frames: 2);

  final TestGesture g = await tester.startGesture(tester.getCenter(row));
  for (var i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 90));
  }
  await _shot(tester, name);
  await g.up();
  await _settle(tester, frames: 2);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(isolateTestDatabases);
  // النسخة اللي قبل الإصلاح بترمي تأكيد ListTile في الديبج أثناء البناء،
  // وده بيفشّل الاختبار قبل ما نلحق نصوّر. بنبلعه هنا بس عشان نلقط الفريم.
  final void Function(FlutterErrorDetails)? originalOnError = FlutterError.onError;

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

  testWidgets('settings row mid-tap, dark', (tester) async {
    await _openSettingsAndPress(tester, 'ink-tap-dark');
  });

  testWidgets('settings row mid-tap, light', (tester) async {
    await _openSettingsAndPress(tester, 'ink-tap-light', light: true);
  });
}
