// لقطات إذن قراءة الرسايل في الثيمين: حوار أول فتح، وصف الرئيسية في حالته
// العاديّة (الإذن ناقص) وفي حالة الرفض النهائي.
//
// اللقطات من التطبيق نفسه مش من ويدجت مزيّن: نفس الثيم، نفس الخط، نفس
// الشاشة اللي تحته.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:smart_bank_tracker_egypt/commitments.dart' show forecastClock;
import 'package:smart_bank_tracker_egypt/main.dart' as app;
import 'package:smart_bank_tracker_egypt/sms_permission.dart';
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
  'smart_wallet/sms_inbox',
  'smart_wallet/sms_inbox_events',
];

Future<void> _loadFont(String path, String family) async {
  final bytes = File(path).readAsBytesSync();
  final loader = FontLoader(family)
    ..addFont(
        Future<ByteData>.value(ByteData.view(Uint8List.fromList(bytes).buffer)));
  await loader.load();
}

Future<void> _settle(WidgetTester tester, {int frames = 12}) async {
  for (var i = 0; i < frames; i++) {
    await tester
        .runAsync(() => Future<void>.delayed(const Duration(milliseconds: 200)));
    await tester.pump(const Duration(milliseconds: 150));
    drainPlatformExceptions(tester);
  }
}

Future<void> _pumpApp(
  WidgetTester tester, {
  required SmsAccess access,
  required bool asked,
  bool dark = true,
}) async {
  SmsAccessGateway.status = () async {
    switch (access) {
      case SmsAccess.unknown:
        throw StateError('no permission channel');
      case SmsAccess.granted:
        return PermissionStatus.granted;
      case SmsAccess.denied:
        return PermissionStatus.denied;
      case SmsAccess.permanentlyDenied:
        return PermissionStatus.permanentlyDenied;
    }
  };
  SmsAccessGateway.request = () async => PermissionStatus.denied;
  SmsAccessGateway.openSettings = () async => true;
  await tester.runAsync(() async {
    await app.DatabaseService.useInMemoryDatabaseForTesting();
    if (asked) {
      await app.DatabaseService.instance.writeMeta(kSmsAccessAskedKey, '1');
    }
  });
  tester.view.physicalSize = const Size(1080, 2400);
  tester.view.devicePixelRatio = 2.625;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(app.SmartBankTrackerApp(initialDarkMode: dark));
  await _settle(tester);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  // ساعة مثبّتة: «باقي ١٥ يوم لآخر الشهر» بيتحسب من «النهاردة»، فلقطة بلا ساعة
  // مثبّتة بتتغيّر كل يوم مع تغيّر التاريخ (الرن اللي فشل: اللقطة فيها ١٥ والرسم ١٤).
  setUp(() => forecastClock = () => DateTime(2026, 12, 17));
  tearDown(() => forecastClock = DateTime.now);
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

  tearDown(SmsAccessGateway.reset);

  testWidgets('the first-launch permission prompt, dark',
      (WidgetTester tester) async {
    await _pumpApp(tester, access: SmsAccess.denied, asked: false);
    expect(find.byKey(const Key('sms-access-dialog')), findsOneWidget);
    await captureShot(tester, 'shots/sms-access-prompt-dark.png');
  });

  testWidgets('the first-launch permission prompt, light',
      (WidgetTester tester) async {
    await _pumpApp(tester,
        access: SmsAccess.denied, asked: false, dark: false);
    expect(find.byKey(const Key('sms-access-dialog')), findsOneWidget);
    await captureShot(tester, 'shots/sms-access-prompt-light.png');
  });

  testWidgets('the home row while the permission is missing, dark',
      (WidgetTester tester) async {
    await _pumpApp(tester, access: SmsAccess.denied, asked: true);
    expect(find.byKey(const Key('sms-access-row')), findsOneWidget);
    await captureShot(tester, 'shots/sms-access-row-dark.png');
  });

  testWidgets('the home row while the permission is missing, light',
      (WidgetTester tester) async {
    await _pumpApp(tester,
        access: SmsAccess.denied, asked: true, dark: false);
    expect(find.byKey(const Key('sms-access-row')), findsOneWidget);
    await captureShot(tester, 'shots/sms-access-row-light.png');
  });

  testWidgets('the home row when the permission is blocked for good, dark',
      (WidgetTester tester) async {
    await _pumpApp(tester, access: SmsAccess.permanentlyDenied, asked: true);
    expect(find.text(SmsAccessText.rowBodyBlocked), findsOneWidget);
    await captureShot(tester, 'shots/sms-access-blocked-dark.png');
  });

  testWidgets('the home row when the permission is blocked for good, light',
      (WidgetTester tester) async {
    await _pumpApp(tester,
        access: SmsAccess.permanentlyDenied, asked: true, dark: false);
    expect(find.text(SmsAccessText.rowBodyBlocked), findsOneWidget);
    await captureShot(tester, 'shots/sms-access-blocked-light.png');
  });
}
