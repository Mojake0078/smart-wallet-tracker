// UI review capture harness for محفظتي الذكية (task: checklist items 44-61).
//
// Renders the app's own widget tree (lib/main.dart, untouched) with the real
// Skia renderer at three device widths (320 / 360 / 411 dp) in both themes and
// writes one PNG per state. No device or emulator is involved: this is a
// headless render of the same widgets, useful for layout review but NOT a
// substitute for an emulator screenshot.
//
// Run:  flutter test --update-goldens test/ui_capture_test.dart
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/main.dart' as app;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'db_isolation.dart';

const List<String> _mockedChannels = <String>[
  'x-slayer/notifications_channel',
  'x-slayer/notifications_event',
  'flutter.baseflow.com/permissions/methods',
  'dev.fluttercommunity.plus/connectivity',
  'dev.fluttercommunity.plus/connectivity_status',
  'dev.fluttercommunity.plus/connectivity_plus',
  'flutter_sms_inbox',
  'smart_wallet/sms_inbox',
];

Future<void> _loadFont(String path, String family) async {
  final bytes = File(path).readAsBytesSync();
  final loader = FontLoader(family)
    ..addFont(Future<ByteData>.value(
        ByteData.view(Uint8List.fromList(bytes).buffer)));
  await loader.load();
}

void _drain(WidgetTester tester) {
  for (var i = 0; i < 6; i++) {
    final Object? error = tester.takeException();
    if (error == null) return;
    debugPrint('CAPTURE_CAUGHT >>> $error');
  }
}

Future<void> _settle(WidgetTester tester, {int frames = 14}) async {
  for (var i = 0; i < frames; i++) {
    await tester.pump(const Duration(milliseconds: 150));
    _drain(tester);
  }
}

Future<void> _shot(WidgetTester tester, String name) async {
  await expectLater(
      find.byType(MaterialApp), matchesGoldenFile('shots/$name.png'));
}

Future<void> _seed() async {
  final db = app.DatabaseService.instance;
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
      bankName: 'QNB',
      accountType: 'debit_card',
      last4: '3321',
      initialBalance: 11360.00);
  await db.addAccount(
      bankName: 'فودافون كاش',
      accountType: 'wallet',
      last4: '0101',
      initialBalance: 2699.00);
  final messages = <List<String>>[
    <String>['NBE', 'تم خصم مبلغ 2,500.00 جم من حسابك رقم ***4512 بتاريخ 10/12/2026 الساعة 14:30 سحب نقدي من ماكينة ATM فرع الهرم. رصيدك المتاح هو 18,450.00 جم.'],
    <String>['CIB', 'Your Credit Card ending with 6520 was used for EGP 1,240.50 at CARREFOUR EGYPT on 10-DEC-2026 18:20. Available credit limit is EGP 48,759.50.'],
    <String>['QNB', 'تم خصم مبلغ 450.00 جم من بطاقة الخصم المباشر ***3321 مقابل عملية شراء عبر الإنترنت لدى AMAZON.EG بتاريخ 10/12/2026. رصيدك المتاح 11,360.00 جم.'],
    <String>['BM', 'تم خصم مبلغ 640.00 جنيه مصري من حسابك ***3091 سداد فاتورة كهرباء جنوب القاهرة بتاريخ 10/12/2026. رصيدك المتاح 13,560.00 جنيه مصري.'],
    <String>['QNB', 'Purchase of EGP 350.00 on card ***3321 at TALABAT EGYPT on 10/12/2026 21:05. Avl Bal: EGP 11,010.00.'],
    <String>['InstaPay', 'You have received an Instant Transfer of EGP 3,000.00 from sara.m@instapay to your account ***4512 on 10/12/2026. Ref: 610948990.'],
    <String>['VF-Cash', 'تم تحويل مبلغ 500 جنيه لرقم 01012345678 بنجاح، مصاريف الخدمة 1 جنيه. رصيدك الحالي في فودافون كاش هو 1,499 جنيه.'],
    <String>['NBE', 'تم إضافة مبلغ 15,000.00 جم إلى حسابك رقم ***4512 بتاريخ 10/12/2026 الساعة 09:15 (تحويل راتب). رصيدك الحالي هو 33,450.00 جم.'],
  ];
  var saved = 0;
  for (final m in messages) {
    if (await db.processIncomingSms(m[0], m[1])) saved++;
  }
  final rows = await db.getTransactions();
  debugPrint('CAPTURE_SEED saved=$saved/${messages.length} rows=${rows.length}');
}

Future<void> _boot(WidgetTester tester, double widthDp, double dpr) async {
  tester.view.physicalSize = Size(widthDp * dpr, 914 * dpr);
  tester.view.devicePixelRatio = dpr;
  addTearDown(tester.view.reset);
  await tester.runAsync(_seed);
  await tester.pumpWidget(const app.SmartBankTrackerApp());
  for (var i = 0; i < 6; i++) {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 500)));
    await _settle(tester, frames: 4);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;
  setUpAll(isolateTestDatabases);

  setUpAll(() async {
    for (final name in _mockedChannels) {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(
              MethodChannel(name), (MethodCall call) async => null);
    }
    final flutterRoot = Platform.environment['FLUTTER_ROOT'] ??
        '${Platform.environment['HOME']}/flutter';
    await _loadFont('/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf', 'Roboto');
    await _loadFont(
        '/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf', 'Roboto');
    await _loadFont(
        '$flutterRoot/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
        'MaterialIcons');
  });

  for (final spec in <List<Object>>[
    <Object>['320', 320.0, 2.0],
    <Object>['360', 360.0, 2.0],
    <Object>['411', 411.0, 2.625],
  ]) {
    final tag = spec[0] as String;
    final width = spec[1] as double;
    final dpr = spec[2] as double;

    testWidgets('capture $tag dp', (WidgetTester tester) async {
      await _boot(tester, width, dpr);
      await _shot(tester, 'home-$tag-dark');

      await tester.tap(find.text('المحفظة').last);
      await _settle(tester);
      await _shot(tester, 'wallet-$tag-dark');

      await tester.tap(find.byIcon(Icons.light_mode).first);
      await _settle(tester);
      await _shot(tester, 'wallet-$tag-light');

      await tester.tap(find.text('الرئيسية').last);
      await _settle(tester);
      await _shot(tester, 'home-$tag-light');
    });
  }
}
