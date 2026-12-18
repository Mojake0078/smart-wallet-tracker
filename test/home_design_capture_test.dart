// قبل/بعد لسطح الرئيسية، غامق وفاتح، 411x914، من نفس شجرة الويدجت.
// الأسماء بتتغيّر من متغير البيئة SHOT_PREFIX عشان نفس الهارنس يطلع
// before-dark.png و after-dark.png.
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/commitments.dart' show forecastClock;
import 'package:smart_bank_tracker_egypt/main.dart' as app;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'shot_helper.dart';
import 'db_isolation.dart';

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

Future<void> _settle(WidgetTester tester, {int frames = 14}) async {
  for (var i = 0; i < frames; i++) {
    await tester.pump(const Duration(milliseconds: 150));
    _drain(tester);
  }
}

Future<void> _shot(WidgetTester tester, String path) => captureShot(tester, path);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  // ساعة مثبّتة: «باقي ١٥ يوم لآخر الشهر» بيتحسب من «النهاردة»، فلقطة بلا ساعة
  // مثبّتة بتتغيّر كل يوم مع تغيّر التاريخ (الرن اللي فشل: اللقطة فيها ١٥ والرسم ١٤).
  setUp(() => forecastClock = () => DateTime(2026, 12, 17));
  tearDown(() => forecastClock = DateTime.now);
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  // قاعدة بيانات الملف ده لوحده: الاختبارات بتشتغل مع بعض في نفس
  // العملية، وأي ملف تاني بيمسح بياناته كان بيمسح اللي هنا كمان.
  setUpAll(isolateTestDatabases);

  final String prefix =
      Platform.environment['SHOT_PREFIX'] ?? 'home';

  setUpAll(() async {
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

  testWidgets('home surface, dark and light', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.reset);

    final db = app.DatabaseService.instance;
    await tester.runAsync(() async {
      await db.clearAllForTesting();
      // نفس الحسابات اللي في المرجع: بطاقتين + تلات حسابات.
      await db.addAccount(
          bankName: 'البنك التجاري الدولي - CIB',
          accountType: 'credit_card',
          last4: '6520',
          initialBalance: 47700.00);
      await db.addAccount(
          bankName: 'البنك الأهلي المصري - NBE',
          accountType: 'credit_card',
          last4: '4410',
          initialBalance: 28450.00);
      await db.addAccount(
          bankName: 'بنك مصر - Banque Misr',
          accountType: 'debit_card',
          last4: '3091',
          initialBalance: 14200.00);
      await db.addAccount(
          bankName: 'فودافون كاش - Vodafone Cash',
          accountType: 'wallet',
          last4: '0101',
          initialBalance: 1499.00);
      await db.addAccount(
          bankName: 'إنستاباي - InstaPay',
          accountType: 'wallet',
          last4: '6850',
          initialBalance: 6850.00);
    });

    await tester.pumpWidget(const app.SmartBankTrackerApp());
    for (var i = 0; i < 6; i++) {
      await tester
          .runAsync(() => Future<void>.delayed(const Duration(milliseconds: 500)));
      await _settle(tester, frames: 4);
    }

    await _shot(tester, 'shots/$prefix-dark.png');

    // بدّل للفاتح من زرار الثيم في الشريط العلوي.
    await tester.tap(find.byTooltip('تبديل الوضع الليلي والنهاري').first);
    await _settle(tester, frames: 12);
    await _shot(tester, 'shots/$prefix-light.png');
  });
}
