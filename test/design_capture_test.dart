// Pixel capture harness for محفظتي الذكية.
//
// Renders the app's own widget tree (lib/main.dart, unchanged) with the real
// Skia renderer and writes PNGs of what it actually drew. No device and no
// emulator are involved: this is a headless render of the same widgets.
//
// sqflite has no Linux implementation, so the test swaps in the FFI factory
// before the app boots. That is a test-only change; lib/main.dart is untouched.
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/commitments.dart'
    show forecastClock;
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

Future<void> _loadFont(String path, String family) async {
  final bytes = File(path).readAsBytesSync();
  final loader = FontLoader(family)
    ..addFont(Future<ByteData>.value(ByteData.view(Uint8List.fromList(bytes).buffer)));
  await loader.load();
}

Future<void> _settle(WidgetTester tester, {int frames = 14}) async {
  for (var i = 0; i < frames; i++) {
    await tester.pump(const Duration(milliseconds: 150));
    _drain(tester);
  }
}

// His code calls the Android-only notification API from initState. On a host
// that is not Android that throws; those channel errors are the only ones
// ignored. Anything else, a golden mismatch included, fails the capture.
void _drain(WidgetTester tester) => drainPlatformExceptions(tester);

// زي أي لقطة تانية: موجودة بتتقارن، غايبة بتترسم وتتكتب في test/failures
// والاختبار بيفشل باسمها. الأربعة دول كانوا بيتخطّوا دايمًا لأن صورهم
// المرجعية عمرها ما اتكومّتت.
Future<void> _expectGoldenIfAvailable(WidgetTester tester, String path) =>
    captureShot(tester, path);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;
  setUpAll(isolateTestDatabases);
  // التوقع بيتحسب من تاريخ اليوم، فلقطة مرجعية من غير تاريخ مثبّت بتبقى
  // غلط بكرة. بنثبّت الساعة على يوم التقاط اللقطات.
  setUpAll(() => forecastClock = () => DateTime(2026, 12, 16, 12));
  tearDownAll(() => forecastClock = DateTime.now);

  setUpAll(() async {
    await loadAlexandria();
    for (final name in _mockedChannels) {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(MethodChannel(name), (MethodCall call) async => null);
    }
    const noto = '/usr/share/fonts/truetype/noto';
    final flutterRoot = Platform.environment['FLUTTER_ROOT'] ?? '${Platform.environment['HOME']}/flutter';
    final materialFonts = '$flutterRoot/bin/cache/artifacts/material_fonts';
    // One family has to carry both scripts: Flutter does not fall back to a
    // second font registered under the same family. DejaVu Sans has Arabic
    // plus the ASCII punctuation the screens use (* + % /).
    await _loadFont('/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf', 'Roboto');
    await _loadFont('/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf', 'Roboto');
    await _loadFont('$materialFonts/MaterialIcons-Regular.otf', 'MaterialIcons');
  });

  testWidgets('capture dashboard and cards', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2400); // 411 x 914 logical @2.625x
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.reset);

    final db = app.DatabaseService.instance;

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
    // Real file I/O has to run outside the fake-async zone.
    await tester.runAsync(() async {
      await db.clearAllForTesting();
      await db.addAccount(bankName: 'CIB', accountType: 'credit_card', last4: '6520', initialBalance: 48759.50);
      await db.addAccount(bankName: 'NBE الأهلي', accountType: 'debit_card', last4: '4512', initialBalance: 18450.00);
      await db.addAccount(bankName: 'بنك مصر', accountType: 'credit_card', last4: '3091', initialBalance: 13560.00);
      await db.addAccount(bankName: 'QNB', accountType: 'debit_card', last4: '3321', initialBalance: 11360.00);
      await db.addAccount(bankName: 'فودافون كاش', accountType: 'wallet', last4: '0101', initialBalance: 2699.00);
      var saved = 0;
      for (final m in messages) {
        if (await db.processIncomingSms(m[0], m[1])) saved++;
      }
      final rows = await db.getTransactions();
      final accounts = await db.getAccounts();
      debugPrint('CAPTURE_SEED saved=$saved/${messages.length} db_rows=${rows.length} accounts=${accounts.length}');
    });

    // التواريخ بتتثبّت قبل ما الواجهة تتفتح، عشان اللقطة متبقاش مرتبطة باليوم.
    await tester.runAsync(() => pinRowDates(db));
    await tester.pumpWidget(const app.SmartBankTrackerApp());
    // Let the screen's own initState DB reads finish in real time.
    for (var i = 0; i < 6; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 500)));
      await _settle(tester, frames: 4);
    }
    debugPrint('CAPTURE_TEXT_HOME >>> ${_texts(tester).join(' || ')}');
    await _expectGoldenIfAvailable(tester, 'shots/01-home-dark.png');

    await tester.tap(find.text('التحليلات').last);
    await _settle(tester, frames: 4);
    await pumpRealTime(tester);
    await _settle(tester);
    debugPrint('CAPTURE_TEXT_WALLET >>> ${_texts(tester).join(' || ')}');
    await _expectGoldenIfAvailable(tester, 'shots/02-analytics-dark.png');

    await tester.tap(find.byTooltip('تبديل الوضع الليلي والنهاري').first);
    await _settle(tester);
    await _expectGoldenIfAvailable(tester, 'shots/03-analytics-light.png');

    await tester.tap(find.text('الرئيسية').last);
    await _settle(tester);
    await _expectGoldenIfAvailable(tester, 'shots/04-home-light.png');
  });
}

List<String> _texts(WidgetTester tester) {
  final out = <String>[];
  for (final w in tester.widgetList<Text>(find.byType(Text))) {
    final d = w.data;
    if (d != null && d.trim().isNotEmpty) out.add(d.trim());
  }
  return out;
}
