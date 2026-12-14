// لقطة صف «مسح كل الرسائل» في مكانه في الإعدادات، في الثيمين.
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/main.dart' as app;
import 'package:smart_bank_tracker_egypt/app_icons.dart';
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

void _drain(WidgetTester tester) => drainPlatformExceptions(tester);

Future<void> _settle(WidgetTester tester, {int frames = 9}) async {
  for (var i = 0; i < frames; i++) {
    await tester
        .runAsync(() => Future<void>.delayed(const Duration(milliseconds: 300)));
    await tester.pump(const Duration(milliseconds: 150));
    _drain(tester);
  }
}

Future<void> _toRow(WidgetTester tester) async {
  final Finder list = find.descendant(
      of: find.byType(SettingsPage), matching: find.byType(ListView));
  for (var i = 0; i < 12; i++) {
    if (find.byKey(const Key('settings-clear-messages')).evaluate().isNotEmpty) {
      break;
    }
    await tester.drag(list.first, const Offset(0, -220));
    await tester.pump(const Duration(milliseconds: 150));
  }
  await tester.ensureVisible(find.byKey(const Key('settings-clear-messages')));
  await _settle(tester, frames: 2);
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

  testWidgets('the clear-messages row, dark', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const app.SmartBankTrackerApp());
    await _settle(tester, frames: 10);
    await tester.tap(find.text('الإعدادات').last);
    await _settle(tester, frames: 3);
    await _toRow(tester);
    await captureShot(tester, 'shots/settings-clear-messages-dark.png');
  });

  testWidgets('the clear-messages row, light', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const app.SmartBankTrackerApp());
    await _settle(tester, frames: 10);
    await tester.tap(find.text('الإعدادات').last);
    await _settle(tester, frames: 3);
    await tester.tap(find.byIcon(AppIcons.sun).first);
    await _settle(tester, frames: 8);
    await _toRow(tester);
    await captureShot(tester, 'shots/settings-clear-messages-light.png');
  });
}
