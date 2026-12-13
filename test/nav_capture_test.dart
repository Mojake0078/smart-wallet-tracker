// لقطات الشاشات التلاتة الجديدة (الرئيسية / التحليلات / الإعدادات) + القائمة،
// من نفس شجرة الويدجت الحقيقية بـSkia headless — مفيش محاكي ولا جهاز.
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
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
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  // قاعدة بيانات الملف ده لوحده: الاختبارات بتشتغل مع بعض في نفس
  // العملية، وأي ملف تاني بيمسح بياناته كان بيمسح اللي هنا كمان.
  setUpAll(isolateTestDatabases);

  setUpAll(() async {
    await loadAlexandria();
    for (final name in _mockedChannels) {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(
              MethodChannel(name), (MethodCall call) async => null);
    }
    final flutterRoot = Platform.environment['FLUTTER_ROOT'] ??
        '${Platform.environment['HOME']}/flutter';
    final materialFonts = '$flutterRoot/bin/cache/artifacts/material_fonts';
    await _loadFont(
        '/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf', 'Roboto');
    await _loadFont(
        '/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf', 'Roboto');
    await _loadFont(
        '$materialFonts/MaterialIcons-Regular.otf', 'MaterialIcons');
  });

  testWidgets('capture the three destinations and the menu',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2400); // 411 x 914 @2.625
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.reset);

    final db = app.DatabaseService.instance;
    await tester.runAsync(() async {
      await db.clearAllForTesting();
      await db.addAccount(
          bankName: 'CIB',
          accountType: 'credit_card',
          last4: '6520',
          initialBalance: 48759.50);
      await db.addAccount(
          bankName: 'NBE الأهلي',
          accountType: 'debit_card',
          last4: '4512',
          initialBalance: 18450.00);
      await db.addAccount(
          bankName: 'بنك مصر',
          accountType: 'credit_card',
          last4: '3091',
          initialBalance: 13560.00);
      await db.addAccount(
          bankName: 'فودافون كاش',
          accountType: 'wallet',
          last4: '0101',
          initialBalance: 2699.00);
      for (final List<String> m in <List<String>>[
        <String>[
          'NBE',
          'تم خصم مبلغ 2,500.00 جم من حسابك رقم ***4512 بتاريخ 10/12/2026 الساعة 14:30 سحب نقدي من ماكينة ATM فرع الهرم. رصيدك المتاح هو 18,450.00 جم.'
        ],
        <String>[
          'CIB',
          'Your Credit Card ending with 6520 was used for EGP 1,240.50 at CARREFOUR EGYPT on 10-DEC-2026 18:20. Available credit limit is EGP 48,759.50.'
        ],
        <String>[
          'BM',
          'تم خصم مبلغ 640.00 جنيه مصري من حسابك ***3091 سداد فاتورة كهرباء جنوب القاهرة بتاريخ 10/12/2026. رصيدك المتاح 13,560.00 جنيه مصري.'
        ],
        <String>[
          'InstaPay',
          'You have received an Instant Transfer of EGP 3,000.00 from sara.m@instapay to your account ***4512 on 10/12/2026. Ref: 610948990.'
        ],
      ]) {
        await db.processIncomingSms(m[0], m[1]);
      }
    });

    // التواريخ بتتثبّت قبل ما الواجهة تتفتح، عشان اللقطة متبقاش مرتبطة باليوم.
    await tester.runAsync(() => pinRowDates(db));
    await tester.pumpWidget(const app.SmartBankTrackerApp());
    for (var i = 0; i < 6; i++) {
      await tester
          .runAsync(() => Future<void>.delayed(const Duration(milliseconds: 500)));
      await _settle(tester, frames: 4);
    }

    // 1. الرئيسية: كارت الإجمالي، البطاقات، الحسابات، والمعاملات.
    await _shot(tester, 'shots/nav-01-home.png');

    // 2. التحليلات.
    await tester.tap(find.text('التحليلات').last);
    await _settle(tester);
    await _shot(tester, 'shots/nav-02-analytics.png');

    // 3. الإعدادات.
    await tester.tap(find.text('الإعدادات').last);
    await _settle(tester);
    await _shot(tester, 'shots/nav-03-settings.png');

    // 4. القائمة من الشريط العلوي — «اتصل بينا» جواها.
    await tester.tap(find.byTooltip('القائمة').last);
    // القائمة بتتحرك في أول 200ms؛ اللقطة قبل كده بتطلع مطوية.
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 120));
    }
    _drain(tester);
    await _shot(tester, 'shots/nav-04-menu.png');

    // 5. شاشة اتصل بينا نفسها.
    await tester.tap(find.text('اتصل بينا').last, warnIfMissed: false);
    for (var i = 0; i < 16; i++) {
      await tester.pump(const Duration(milliseconds: 120));
    }
    _drain(tester);
    await _shot(tester, 'shots/nav-05-contact.png');
  });
}
