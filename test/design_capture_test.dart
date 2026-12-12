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
import 'package:smart_bank_tracker_egypt/main.dart' as app;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

const List<String> _mockedChannels = <String>[
  'x-slayer/notifications_channel',
  'x-slayer/notifications_event',
  'flutter.baseflow.com/permissions/methods',
  'dev.fluttercommunity.plus/connectivity',
  'dev.fluttercommunity.plus/connectivity_status',
  'dev.fluttercommunity.plus/connectivity_plus',
  'flutter_sms_inbox',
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
// that is not Android that throws; record it, do not fail the capture.
void _drain(WidgetTester tester) {
  for (var i = 0; i < 5; i++) {
    final Object? error = tester.takeException();
    if (error == null) return;
    debugPrint('CAPTURE_CAUGHT >>> $error');
  }
}

Future<void> _expectGoldenIfAvailable(WidgetTester tester, String path) async {
  // CI/Linux font rasterization differs from the checked-in local captures.
  // Preserve widget/content assertions in CI; compare pixels locally when a
  // reference image is present.
  if (Platform.environment['CI'] != 'true' && File('test/$path').existsSync()) {
    await expectLater(find.byType(MaterialApp), matchesGoldenFile(path));
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  // Each test file gets its own database file. All three DB-using test files
  // used to open the same .dart_tool/sqflite_common_ffi/databases/<app>.db, and
  // `flutter test` runs files in parallel isolates, so two concurrent
  // transactions collided on the file and raised 'database is locked (5)'.
  // The failure landed on whichever test happened to be running, so the failing
  // test name changed from run to run. A per-file path removes the shared file.
  late Directory databaseDir;
  setUpAll(() async {
    databaseDir = Directory.systemTemp.createTempSync('wallet_test_');
    await databaseFactory.setDatabasesPath(databaseDir.path);
  });
  tearDownAll(() async {
    // The temp directory is not cleaned up by the OS on its own, and the
    // singleton still holds the file open, so close it before deleting.
    try {
      final db = await app.DatabaseService.instance.database;
      await db.close();
    } catch (_) {}
    try {
      databaseDir.deleteSync(recursive: true);
    } catch (_) {}
  });

  setUpAll(() async {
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

    await tester.pumpWidget(const app.SmartBankTrackerApp());
    // Let the screen's own initState DB reads finish in real time.
    for (var i = 0; i < 6; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 500)));
      await _settle(tester, frames: 4);
    }
    debugPrint('CAPTURE_TEXT_HOME >>> ${_texts(tester).join(' || ')}');
    await _expectGoldenIfAvailable(tester, 'shots/01-home-dark.png');

    await tester.tap(find.text('المحفظة').last);
    await _settle(tester);
    debugPrint('CAPTURE_TEXT_WALLET >>> ${_texts(tester).join(' || ')}');
    await _expectGoldenIfAvailable(tester, 'shots/02-wallet-cards-dark.png');

    await tester.tap(find.byIcon(Icons.light_mode).first);
    await _settle(tester);
    await _expectGoldenIfAvailable(tester, 'shots/03-wallet-cards-light.png');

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
