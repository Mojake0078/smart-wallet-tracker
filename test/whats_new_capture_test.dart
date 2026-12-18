// لقطات شاشة «الجديد»: غامق وفاتح، من نفس شجرة الويدجت اللي على الجهاز.
//
// الغامق بيتبني بسيناريو حقيقي: القاعدة بتقول إن آخر نسخة اتشافت 1.6.0،
// فالتطبيق بيفتح على 1.7.0 ويطلع الشاشة لوحده. الفاتح بيتفتح من الإعدادات ←
// «الجديد في هذا الإصدار»، وده نفس الويدجت بنفس الثيم.
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/app_info.dart';
import 'package:smart_bank_tracker_egypt/commitments.dart' show forecastClock;
import 'package:smart_bank_tracker_egypt/main.dart' as app;
import 'package:smart_bank_tracker_egypt/app_icons.dart';
import 'package:smart_bank_tracker_egypt/whats_new.dart';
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

Future<void> _settle(WidgetTester tester, {int rounds = 8}) async {
  for (var i = 0; i < rounds; i++) {
    await tester
        .runAsync(() => Future<void>.delayed(const Duration(milliseconds: 250)));
    await tester.pump(const Duration(milliseconds: 150));
    _drain(tester);
  }
}

Future<void> _shot(WidgetTester tester, String path) =>
    captureShot(tester, path);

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
    // نفس اللي التطبيق بيعمله في main(): سجل التغييرات من الملف.
    await loadAppChangelog();
    await loadAlexandria();
    for (final String name in _mockedChannels) {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(
              MethodChannel(name), (MethodCall call) async => null);
    }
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

  testWidgets('whats new sheet, dark after an update and light from settings',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.reset);

    final app.DatabaseService db = app.DatabaseService.instance;
    await tester.runAsync(() async {
      await db.clearAllForTesting();
      await db.writeMeta(WhatsNewStore.seenVersionKey, '1.6.0');
      await db.addAccount(
          bankName: 'البنك التجاري الدولي - CIB',
          accountType: 'credit_card',
          last4: '6520',
          initialBalance: 47700.00);
      await db.addAccount(
          bankName: 'فودافون كاش - Vodafone Cash',
          accountType: 'wallet',
          last4: '0101',
          initialBalance: 1499.00);
    });

    await tester.pumpWidget(const app.SmartBankTrackerApp());
    await _settle(tester, rounds: 10);

    expect(find.byKey(const Key('whats-new-sheet')), findsOneWidget);
    await _shot(tester, 'shots/wn-01-dark.png');

    // اقفل الشاشة، بدّل للفاتح، وافتحها من الإعدادات.
    await tester.tap(find.byKey(const Key('whats-new-dismiss')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    await tester.tap(find.byIcon(AppIcons.sun).first);
    await _settle(tester, rounds: 4);

    await tester.tap(find.byIcon(AppIcons.gearSix).last);
    await _settle(tester, rounds: 4);

    // الصف تحت في آخر الإعدادات، والقايمة بتبني اللي على الشاشة بس.
    final Finder row = find.byKey(const Key('settings-whats-new'));
    for (int i = 0; i < 8 && row.evaluate().isEmpty; i++) {
      await tester.drag(
          find.byKey(const Key('settings-list')), const Offset(0, -400));
      await _settle(tester, rounds: 2);
    }
    expect(row, findsOneWidget, reason: 'صف «الجديد في هذا الإصدار» لازم يبقى في الإعدادات');
    await tester.ensureVisible(row);
    await _settle(tester, rounds: 2);
    // صف «الجديد في هذا الإصدار» نفسه موجود في لقطة settings-bottom-light،
    // فمش بنكرر نفس الصورة هنا.
    await tester.tap(row);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.byKey(const Key('whats-new-sheet')), findsOneWidget);
    await _shot(tester, 'shots/wn-02-light.png');
  });
}
