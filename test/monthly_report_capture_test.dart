// لقطات التقرير الشهري: الكارت اللي بيتشارك، في الثيمين وبالعربي والإنجليزي.
// الأرقام من رسايل بنك حقيقية الشكل، مش من صفوف مزروعة بإيد.
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/monthly_report_page.dart'
    show debugMonthlyReportNow;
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
    ..addFont(
        Future<ByteData>.value(ByteData.view(Uint8List.fromList(bytes).buffer)));
  await loader.load();
}

Future<void> _settle(WidgetTester tester, {int frames = 9}) async {
  for (var i = 0; i < frames; i++) {
    await tester
        .runAsync(() => Future<void>.delayed(const Duration(milliseconds: 300)));
    await tester.pump(const Duration(milliseconds: 150));
    drainPlatformExceptions(tester);
  }
}

Future<void> _seed() async {
  final app.DatabaseService db = app.DatabaseService.instance;
  await db.clearAllForTesting();
  await db.addAccount(
      bankName: 'البنك التجاري الدولي - CIB',
      accountType: 'bank_current',
      last4: '4512',
      initialBalance: 4200);
  final DateTime day = DateTime(2026, 12, 3, 10);
  await db.importSms(
      'CIB',
      'تم إيداع راتب بمبلغ 12,000.00 جم في حسابك ***4512 بتاريخ 01/12/2026.',
      receivedAt: day);
  await db.importSms(
      'CIB',
      'Purchase of EGP 1,240.50 on card ***4512 at CARREFOUR EGYPT on 02/12/2026 18:20.',
      receivedAt: day.add(const Duration(hours: 1)));
  await db.importSms(
      'CIB',
      'Purchase of EGP 800.00 on card ***4512 at AMAZON.EG on 04/12/2026 21:00.',
      receivedAt: day.add(const Duration(hours: 2)));
  await db.importSms(
      'CIB',
      'Purchase of EGP 300.00 on card ***4512 at UBER EGYPT on 05/12/2026 08:10.',
      receivedAt: day.add(const Duration(hours: 3)));
  await db.importSms(
      'CIB',
      'Purchase of EGP 200.00 on card ***4512 at UBER EGYPT on 07/12/2026 09:05.',
      receivedAt: day.add(const Duration(hours: 4)));
  await db.importSms(
      'CIB',
      'Purchase of EGP 150.00 on card ***4512 at NETFLIX on 09/12/2026 07:00.',
      receivedAt: day.add(const Duration(hours: 5)));
  await db.importSms(
      'CIB',
      'Purchase of EGP 90.00 on card ***4512 at SPOTIFY on 11/12/2026 07:30.',
      receivedAt: day.add(const Duration(hours: 6)));
  await db.importSms(
      'CIB',
      'Refund of EGP 120.00 to your card ending with 4512 on 12/12/2026.',
      receivedAt: day.add(const Duration(hours: 7)));
}

Future<void> _openReport(WidgetTester tester,
    {required bool light, double? widthDp}) async {
  // العرض الافتراضي زي ما كان بالظبط؛ widthDp بيتستعمل للحالة الضيقة بس.
  const double dpr = 2.625;
  tester.view.physicalSize =
      widthDp == null ? const Size(1080, 2400) : Size(widthDp * dpr, 2400);
  tester.view.devicePixelRatio = dpr;
  addTearDown(tester.view.reset);
  await tester.runAsync(_seed);
  // الثيم بيتحدد من البداية (`initialDarkMode`) بدل الدوس على زرار التبديل،
  // فاللقطة بتتعرض على نفس الثيم المطلوب من غير أي خطوة بتفشل في صمت.
  await tester.pumpWidget(app.SmartBankTrackerApp(initialDarkMode: !light));
  await _settle(tester, frames: 10);
  // الإعدادات ← التقرير الشهري.
  await tester.tap(find.text('الإعدادات').last);
  await _settle(tester, frames: 8);
  final Finder row = find.byKey(const Key('settings-monthly-report'));
  await tester.ensureVisible(row);
  await _settle(tester, frames: 4);
  await tester.tap(row);
  await _settle(tester, frames: 10);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  // ساعة مثبّتة: الشاشة بتختار الشهر من «النهاردة»، فلقطة بلا تثبيت بتتغيّر
  // أول الشهر (ديسمبر بيبقى يناير والأرقام معاه).
  setUp(() => debugMonthlyReportNow = DateTime(2026, 12, 16, 12));
  tearDown(() => debugMonthlyReportNow = null);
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

  testWidgets('dark', (WidgetTester tester) async {
    await _openReport(tester, light: false);
    await captureShot(tester, 'shots/report-01-dark-ar.png');
    await tester.tap(find.byKey(const Key('report-language-en')));
    await _settle(tester, frames: 6);
    await captureShot(tester, 'shots/report-02-dark-en.png');
  });

  testWidgets('light', (WidgetTester tester) async {
    await _openReport(tester, light: true);
    await captureShot(tester, 'shots/report-03-light-ar.png');
    await tester.tap(find.byKey(const Key('report-language-en')));
    await _settle(tester, frames: 6);
    await captureShot(tester, 'shots/report-04-light-en.png');
  });

  testWidgets('narrow 320 dark ar', (WidgetTester tester) async {
    // أضيق عرض بنشتغل عليه: عربي + نسبة + مبلغ في سطر واحد.
    await _openReport(tester, light: false, widthDp: 320);
    await captureShot(tester, 'shots/report-05-320-dark-ar.png');
  });
}
