// لقطات اسم المستخدم: أول فتح، والتحية فاضية، وباسم عربي، وباسم إنجليزي،
// وبعد المسح، وصف الإعدادات.
//
// الرسم من شجرة الواجهة الحقيقية (lib/main.dart) بمحرّك Skia، بمقاس الجهاز
// اللي التطبيق متظبط عليه: 1080×2400 (411×914 منطقي @2.625). مفيش جهاز ولا
// محاكي.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/commitments.dart' show forecastClock;
import 'package:smart_bank_tracker_egypt/main.dart' as app;
import 'package:smart_bank_tracker_egypt/user_name.dart';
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

Future<void> _settle(WidgetTester tester, {int frames = 8}) async {
  for (int i = 0; i < frames; i++) {
    await tester.pump(const Duration(milliseconds: 150));
    drainPlatformExceptions(tester);
  }
}

Future<void> _openTab(WidgetTester tester, String label) async {
  await tester.tap(find.descendant(
      of: find.byType(BottomNavigationBar), matching: find.text(label)));
  await _settle(tester, frames: 6);
  await pumpRealTime(tester, rounds: 3);
}

/// بيكتب الاسم من الحوار اللي فاتح دلوقتي ويحفظه.
Future<void> _saveName(WidgetTester tester, String name) async {
  await tester.enterText(find.byKey(const Key('user-name-field')), name);
  await _settle(tester, frames: 4);
  await tester.tap(find.byKey(const Key('user-name-save')));
  await _settle(tester, frames: 8);
  await pumpRealTime(tester, rounds: 3);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  // ساعة مثبّتة: «باقي ١٥ يوم لآخر الشهر» بيتحسب من «النهاردة»، فلقطة بلا ساعة
  // مثبّتة بتتغيّر كل يوم مع تغيّر التاريخ (الرن اللي فشل: اللقطة فيها ١٥ والرسم ١٤).
  setUp(() => forecastClock = () => DateTime(2026, 12, 17));
  tearDown(() => forecastClock = DateTime.now);
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;
  setUpAll(isolateTestDatabases);

  setUpAll(() async {
    await loadAlexandria();
    final String flutterRoot =
        Platform.environment['FLUTTER_ROOT'] ?? '${Platform.environment['HOME']}/flutter';
    final FontLoader roboto = FontLoader('Roboto')
      ..addFont(Future<ByteData>.value(ByteData.view(
          File('/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf')
              .readAsBytesSync()
              .buffer)));
    await roboto.load();
    final FontLoader icons = FontLoader('MaterialIcons')
      ..addFont(Future<ByteData>.value(ByteData.view(
          File('$flutterRoot/bin/cache/artifacts/material_fonts/'
                  'MaterialIcons-Regular.otf')
              .readAsBytesSync()
              .buffer)));
    await icons.load();
    for (final String name in _mockedChannels) {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(
              MethodChannel(name), (MethodCall call) async => null);
    }
  });

  testWidgets('اسم المستخدم: أول فتح، وباسم، وبعد المسح',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.reset);

    // أول تثبيت: مفيش اسم والعلامة ممسوحة، فالحوار بيظهر.
    await tester.runAsync(() async {
      await clearUserName(app.DatabaseService.instance);
      await app.DatabaseService.instance.writeMeta(kUserNameAskedKey, '');
    });

    await tester.pumpWidget(const app.SmartBankTrackerApp());
    await _settle(tester, frames: 6);
    await pumpRealTime(tester, rounds: 8);
    await _settle(tester, frames: 6);

    expect(find.byKey(const Key('user-name-dialog')), findsOneWidget);
    await captureShot(tester, 'shots/name-01-first-run-dialog.png');

    // تخطي: التحية «مرحباً» لوحدها.
    await tester.tap(find.byKey(const Key('user-name-skip')));
    await _settle(tester, frames: 10);
    await pumpRealTime(tester, rounds: 3);
    await captureShot(tester, 'shots/name-02-home-no-name.png');

    // صف الإعدادات قبل أي اسم.
    await _openTab(tester, 'الإعدادات');
    await captureShot(tester, 'shots/name-03-settings-no-name.png');

    // اسم عربي من الحوار نفسه.
    await tester.tap(find.byKey(const Key('settings-user-name')));
    await _settle(tester, frames: 8);
    await captureShot(tester, 'shots/name-04-settings-dialog.png');
    await _saveName(tester, 'محمد');
    await captureShot(tester, 'shots/name-05-settings-with-name.png');

    await _openTab(tester, 'الرئيسية');
    await captureShot(tester, 'shots/name-06-home-arabic-name.png');

    // اسم إنجليزي: نفس التحية العربية، والاسم بيتعرض في اتجاهه الصح.
    await _openTab(tester, 'الإعدادات');
    await tester.tap(find.byKey(const Key('settings-user-name')));
    await _settle(tester, frames: 8);
    await _saveName(tester, 'Mohamed Ali');
    await _openTab(tester, 'الرئيسية');
    await captureShot(tester, 'shots/name-07-home-latin-name.png');

    // ومسح الاسم من الإعدادات.
    await _openTab(tester, 'الإعدادات');
    await tester.tap(find.byKey(const Key('settings-user-name')));
    await _settle(tester, frames: 8);
    await tester.tap(find.byKey(const Key('user-name-clear')));
    await _settle(tester, frames: 8);
    await pumpRealTime(tester, rounds: 3);
    await _openTab(tester, 'الرئيسية');
    await captureShot(tester, 'shots/name-08-home-cleared.png');
  });
}
