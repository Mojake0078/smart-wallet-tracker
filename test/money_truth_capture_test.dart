// لقطات «تقدر تصرف النهاردة» ومسار الرصيد من التطبيق الحقيقي: الرئيسية في
// الثيمين، وشيت الشرح، وصفحة المسار.
//
// الساعة بتتثبّت على ١٧ ديسمبر ٢٠٢٦ قبل أي لقطة: الرقم بيتحسب من تاريخ
// النهاردة، فلقطة مبنية على تاريخ التشغيل بتبقى غلط بكرة والفشل بيبان كأن
// الشاشة اتغيرت وهي ما اتغيرتش.
import 'package:smart_bank_tracker_egypt/money_storage.dart';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/commitments.dart';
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

/// نفس داتا اللقطات في كل مرة: حسابين كاش، وبطاقة ائتمان (مش كاش)، وصرف
/// موزّع على نص ديسمبر، وقسط واشتراك جايين يوم ٢٠، ويوم مرتب ٢٥.
Future<void> _seed(app.DatabaseService db) async {
  await db.clearAllForTesting();
  await db.addAccount(
      bankName: 'CIB',
      accountType: 'bank_current',
      last4: '4512',
      initialBalance: 18450.00);
  await db.addAccount(
      bankName: 'فودافون كاش',
      accountType: 'wallet',
      last4: '0101',
      initialBalance: 2699.00);
  await db.addAccount(
      bankName: 'CIB',
      accountType: 'credit_card',
      last4: '6520',
      initialBalance: 48759.50);

  for (final List<String> m in <List<String>>[
    <String>[
      'NBE',
      'تم خصم مبلغ 1,250.00 جم من حسابك رقم ***4512 بتاريخ 02/12/2026 الساعة 09:10 مشتريات من CARREFOUR. رصيدك المتاح هو 18,450.00 جم.'
    ],
    <String>[
      'CIB',
      'تم خصم مبلغ 640.00 جنيه مصري من حسابك ***4512 سداد فاتورة كهرباء بتاريخ 05/12/2026. رصيدك المتاح 17,810.00 جنيه مصري.'
    ],
    <String>[
      'InstaPay',
      'You have received an Instant Transfer of EGP 3,000.00 from sara.m@instapay to your account ***4512 on 06/12/2026. Ref: 610948990.'
    ],
    <String>[
      'NBE',
      'تم خصم مبلغ 380.00 جم من حسابك رقم ***4512 بتاريخ 08/12/2026 الساعة 20:41 سحب نقدي من ماكينة ATM فرع الهرم. رصيدك المتاح هو 20,430.00 جم.'
    ],
    <String>[
      'BM',
      'تم خصم مبلغ 215.50 جنيه مصري من حسابك ***0101 بتاريخ 11/12/2026 دفع فاتورة موبايل. رصيدك المتاح 2,699.00 جنيه مصري.'
    ],
    <String>[
      'CIB',
      'تم خصم مبلغ 1,890.00 جنيه مصري من حسابك ***4512 بتاريخ 13/12/2026 مشتريات من AMAZON EG. رصيدك المتاح 16,340.00 جنيه مصري.'
    ],
    <String>[
      'NBE',
      'تم خصم مبلغ 460.00 جم من حسابك رقم ***4512 بتاريخ 15/12/2026 الساعة 13:05 مشتريات من PHARMACY. رصيدك المتاح هو 15,880.00 جم.'
    ],
    <String>[
      'NBE',
      'تم خصم مبلغ 725.00 جم من حسابك رقم ***4512 بتاريخ 16/12/2026 الساعة 19:22 مشتريات من SPINNEYS. رصيدك المتاح هو 15,155.00 جم.'
    ],
  ]) {
    await db.processIncomingSms(m[0], m[1]);
  }

  // قسط جاي يوم ٢٠: خطة ١٢ شهر × ٥٠٠ بتبدأ يوم ٢٠ ديسمبر.
  await db.addInstalmentPlan(
    providerName: 'فاليو',
    providerMark: 'V',
    monthlyAmount: 500,
    instalmentCount: 12,
    startDate: DateTime(2026, 12, 20),
  );

  // اشتراك مثبّت بيتخصم يوم ٢٠ كمان.
  final raw = await db.database;
  await raw.insertPounds('subscriptions', <String, Object?>{
    'label': 'NETFLIX',
    'amount': 250.0,
    'next_due_at': null,
    'billing_day': 20,
    'cadence_days': 30,
    'enabled': 1,
    'merchant_key': 'netflix',
    'created_at': '2026-12-01T00:00:00.000',
  });

  await db.writeMeta('payday_day', '25');
  // الاسم اتسأل عنه قبل كده، فحوار أول فتح مابيغطّيش الشاشة.
  await db.writeMeta('user_name', 'محمد');
  await db.writeMeta('user_name_asked', '1');
  await db.writeMeta('sms_access_asked', '1');
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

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

  testWidgets('capture spend-today, the sheet and the path',
      (WidgetTester tester) async {
    // الساعة المثبّتة: الرقم والمسار بيتحسبوا من «النهاردة».
    forecastClock = () => DateTime(2026, 12, 17);
    addTearDown(() => forecastClock = DateTime.now);

    tester.view.physicalSize = const Size(1080, 2400); // 411 x 914 @2.625
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.reset);

    final db = app.DatabaseService.instance;
    await tester.runAsync(() => _seed(db));

    // ---- الثيم الغامق ----
    await tester.pumpWidget(const app.SmartBankTrackerApp(initialDarkMode: true));
    for (var i = 0; i < 6; i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 500)));
      await _settle(tester, frames: 4);
    }

    // البلوك لازم يعرض رقم: لقطة ببلوك «مش عارف» بتوافق على نفسها.
    expect(find.byKey(const Key('spend-today-amount')), findsOneWidget,
        reason: 'الرقم مش ظاهر: داتا اللقطة ناقصة');
    await captureShot(tester, 'shots/money-01-home-dark.png');

    await tester.tap(find.byKey(const Key('spend-today-card')));
    await _settle(tester);
    expect(find.byKey(const Key('spend-sheet')), findsOneWidget);
    await captureShot(tester, 'shots/money-02-sheet-dark.png');

    await tester.tap(find.byKey(const Key('spend-sheet-open-path')));
    await _settle(tester);
    expect(find.byKey(const Key('balance-path-chart')), findsOneWidget);
    await captureShot(tester, 'shots/money-03-path-dark.png');

    // ---- الثيم الفاتح: نفس الشاشات من أول وجديد ----
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpWidget(const app.SmartBankTrackerApp(initialDarkMode: false));
    for (var i = 0; i < 6; i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 500)));
      await _settle(tester, frames: 4);
    }
    expect(find.byKey(const Key('spend-today-amount')), findsOneWidget);
    await captureShot(tester, 'shots/money-04-home-light.png');

    await tester.tap(find.byKey(const Key('spend-today-card')));
    await _settle(tester);
    await captureShot(tester, 'shots/money-05-sheet-light.png');

    await tester.tap(find.byKey(const Key('spend-sheet-open-path')));
    await _settle(tester);
    await captureShot(tester, 'shots/money-06-path-light.png');
  });
}
