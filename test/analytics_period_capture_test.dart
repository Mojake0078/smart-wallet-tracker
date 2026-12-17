// لقطات شريط الفترة في التحليلات، في الوضعين، لثلاث فترات + القايمة + الفترة
// الفاضية.
//
// الساعة مثبّتة على 14 ديسمبر 2026 (الاثنين)، والصفوف متحطوطة على تواريخ
// ثابتة، فالصورة متتحركش لما الاختبار يشتغل يوم تاني. من غير التثبيت ده
// «هذا الأسبوع» بيتغيّر كل سبت والصورة المرجعية بتبقى بلا قيمة.
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/analytics_range.dart';
import 'package:smart_bank_tracker_egypt/commitments.dart';
import 'package:smart_bank_tracker_egypt/main.dart' as app;
import 'package:smart_bank_tracker_egypt/app_icons.dart';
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
  'smart_wallet/sms_inbox',
];

final DateTime _now = DateTime(2026, 12, 14, 18, 30);

/// اليوم اللي اللقطات اتولّدت فيه. توقع الرصيد بيتحسب من ساعة الجهاز مش من
/// الساعة المثبّتة، فاللقطة كانت بتتحرك مع كل يوم يعدّي.
final DateTime _goldenDay = DateTime(2026, 12, 16, 12);

void _drain(WidgetTester tester) => drainPlatformExceptions(tester);

Future<void> _loadFont(String path, String family) async {
  final Uint8List bytes = File(path).readAsBytesSync();
  final FontLoader loader = FontLoader(family)
    ..addFont(Future<ByteData>.value(ByteData.view(bytes.buffer)));
  await loader.load();
}

Future<void> _importAt(WidgetTester tester, app.DatabaseService db, String sms,
    DateTime when) async {
  await tester.runAsync(() async {
    expect(await db.processIncomingSms('CIB', sms), isTrue,
        reason: 'الرسالة مااتقريتش: $sms');
    final raw = await db.database;
    await raw.rawUpdate(
      'UPDATE transactions SET received_at = ?, created_at = ? '
      'WHERE id = (SELECT MAX(id) FROM transactions)',
      <Object?>[when.toIso8601String(), when.toIso8601String()],
    );
  });
}

String _debit(double amount, String merchant, String day, String time) =>
    'Your Credit Card ending with 6520 was used for EGP $amount at $merchant '
    'on $day $time. Available credit limit is EGP 50,000.00.';

/// نفس بيانات الاختبار الوظيفي، بمبالغ فيها كسور عشان شكل الأرقام الحقيقي.
Future<void> _seed(WidgetTester tester) async {
  final db = app.DatabaseService.instance;
  await tester
      .runAsync(() => app.DatabaseService.useInMemoryDatabaseForTesting());
  await tester.runAsync(() async {
    await db.clearAllForTesting();
    await db.addAccount(
        bankName: 'البنك التجاري الدولي - CIB',
        accountType: 'credit_card',
        last4: '6520',
        initialBalance: 48759.50);
  });
  // اليوم (14 ديسمبر): 1,240.50 + 64 مصروف، و3,000 راتب، و200 استرداد.
  await _importAt(tester, db, _debit(1240.50, 'CARREFOUR', '14-DEC-2026', '10:20'),
      DateTime(2026, 12, 14, 10, 20));
  await _importAt(tester, db, _debit(64, 'UBER TRIP', '14-DEC-2026', '08:10'),
      DateTime(2026, 12, 14, 8, 10));
  await _importAt(
      tester,
      db,
      'Your account was credited with EGP 3,000.00 salary on 14-DEC-2026 09:00. '
          'Available credit limit is EGP 50,079.00.',
      DateTime(2026, 12, 14, 9));
  await _importAt(
      tester,
      db,
      'Your Credit Card ending with 6520 was refunded EGP 200.00 from CARREFOUR '
          'on 14-DEC-2026 12:00. Available credit limit is EGP 50,279.00.',
      DateTime(2026, 12, 14, 12));
  // هذا الأسبوع (بيبدأ السبت 12)، وأمس (13) سايبينه فاضي عن قصد.
  await _importAt(tester, db, _debit(300, 'AMAZON', '12-DEC-2026', '09:00'),
      DateTime(2026, 12, 12, 9));
  // الشهور اللي فاتت، عشان كارت مقارنة الشهور يبقى له شكل.
  await _importAt(tester, db, _debit(900, 'IKEA', '20-NOV-2026', '09:00'),
      DateTime(2026, 11, 20, 9));
  await _importAt(tester, db, _debit(700, 'SHELL', '15-OCT-2026', '09:00'),
      DateTime(2026, 10, 15, 9));
}

Future<void> _boot(WidgetTester tester) async {
  tester.view.physicalSize = const Size(1080, 2400);
  tester.view.devicePixelRatio = 2.625;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(const app.SmartBankTrackerApp());
  for (var i = 0; i < 9; i++) {
    await tester
        .runAsync(() => Future<void>.delayed(const Duration(milliseconds: 400)));
    await tester.pump(const Duration(milliseconds: 150));
    _drain(tester);
  }
}

Future<void> _openAnalytics(WidgetTester tester) async {
  await tester.tap(find.text('التحليلات').last);
  await pumpRealTime(tester);
  for (var i = 0; i < 10; i++) {
    await tester.pump(const Duration(milliseconds: 150));
    _drain(tester);
  }
}

Future<void> _pick(WidgetTester tester, AnalyticsRange range) async {
  await tester.tap(find.byKey(const Key('analytics-period-bar')));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
  await tester.tap(find.byKey(Key('analytics-period-${range.name}')));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
  await pumpRealTime(tester, rounds: 4);
  for (var i = 0; i < 8; i++) {
    await tester.pump(const Duration(milliseconds: 150));
    _drain(tester);
  }
}

/// لقطات الوضع الواحد. [theme] هو اللي بيتحط في اسم الملف.
Future<void> _shootTheme(WidgetTester tester, String theme) async {
  await _seed(tester);
  await _boot(tester);
  if (theme == 'light') {
    // التطبيق بيفتح غامق افتراضيًا، والزرار في الشريط بيقلبه.
    await tester.tap(find.byIcon(AppIcons.sun));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    _drain(tester);
  }
  await _openAnalytics(tester);
  expect(
      tester.widget<Text>(find.byKey(const Key('analytics-period-label'))).data,
      'هذا الشهر');
  await captureShot(tester, 'shots/period-$theme-month.png');

  await _pick(tester, AnalyticsRange.today);
  await captureShot(tester, 'shots/period-$theme-today.png');
  await _pick(tester, AnalyticsRange.thisWeek);
  await captureShot(tester, 'shots/period-$theme-week.png');
  await _pick(tester, AnalyticsRange.yesterday);
  await captureShot(tester, 'shots/period-$theme-empty.png');

  // القايمة مفتوحة: الست فترات وكل واحدة جنبها رقمها.
  await tester.tap(find.byKey(const Key('analytics-period-bar')));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
  _drain(tester);
  await captureShot(tester, 'shots/period-$theme-sheet.png');
  await tester.tapAt(const Offset(20, 20));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
  _drain(tester);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(isolateTestDatabases);
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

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
        '$flutterRoot/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
        'MaterialIcons');
    await _loadFont('/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf', 'Roboto');
    await _loadFont(
        '/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf', 'Roboto');
  });

  setUp(() {
    debugAnalyticsNow = _now;
    // ساعة تانية غير اللي فوق: توقع الرصيد بياخد `forecastClock` لما محدش
    // يبعتله `now`، وكانت لسه ساعة الجهاز — فاللقطة كانت بتتحرك مع اليوم.
    forecastClock = () => _goldenDay;
  });
  tearDown(() {
    debugAnalyticsNow = null;
    forecastClock = DateTime.now;
  });

  testWidgets('period screenshots, dark', (WidgetTester tester) async {
    await _shootTheme(tester, 'dark');
  });

  testWidgets('period screenshots, light', (WidgetTester tester) async {
    await _shootTheme(tester, 'light');
  });
}
