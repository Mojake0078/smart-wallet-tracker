// لقطات صفحة التحليلات (الحلقة + الترتيب) في الثيمين، ولقطة الورقة بعد
// التغيير عشان شريط «تراجع» المثبّت يبان.
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/analytics_range.dart';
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

/// الصفحة الفاضية مش تصميم: لو البيانات اختفت قبل اللقطة، الاختبار بيفشل
/// ويقول كده بدل ما يقارن صورة فاضية بالـbaseline ويسكت.
void _expectPageHasData() {
  expect(find.textContaining('مفيش مصاريف متسجلة'), findsNothing,
      reason: 'الصفحة رجعت فاضية: بيانات التحليلات اختفت قبل اللقطة');
}

Future<void> _shot(WidgetTester tester, String path) => captureShot(tester, path);

/// اللافتة بتتحوّل من العنوان الخام («ماكينة ATM فرع الهرم») لعنوان العملية
/// («سحب ATM») لما الـbackfill يخلص، والتصنيف بيتظبط معاها. الست لفات دي
/// انتظار على وقت، مش على حالة: تشغيل بيلقط قبل التحويل وتشغيل بعده، فنفس
/// الشاشة بتطلع صورتين. بنستنى الحالة نفسها في قاعدة البيانات، ولو ما جاتش
/// بنفشل بدل ما نصور حاجة مش عارفين هي أنهي واحدة.
Future<void> _waitForBackfill(WidgetTester tester) async {
  final db = app.DatabaseService.instance;
  for (var i = 0; i < 40; i++) {
    final List<Map<String, dynamic>> rows =
        await tester.runAsync(() => db.getTransactions()) ??
            <Map<String, dynamic>>[];
    if (rows.any((Map<String, dynamic> r) => r['title'] == 'سحب ATM')) {
      return;
    }
    await tester
        .runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
    await tester.pump(const Duration(milliseconds: 100));
  }
  fail('الـbackfill ما خلصش: مفيش صف عنوانه «سحب ATM» في قاعدة البيانات');
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  // قاعدة بيانات الملف ده لوحده: الاختبارات بتشتغل مع بعض في نفس
  // العملية، وأي ملف تاني بيمسح بياناته كان بيمسح اللي هنا كمان.
  setUpAll(isolateTestDatabases);

  // قاعدة السويت دي لوحدها في الذاكرة: الملف المشترك على القرص بيخلي سويت
  // تانية تمسح صفوفها وهي شغالة.
  setUpAll(() async {
    await app.DatabaseService.useInMemoryDatabaseForTesting();
  });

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


  // الساعة مثبّتة على يوم توليد اللقطات: صفحة التحليلات بتختار الفترة من
  // الساعة، وتوقع الرصيد بياخد `forecastClock` لما محدش يبعتله `now`. الاتنين
  // كانوا بيقروا ساعة الجهاز، فاللقطات كانت بتتحرك مع كل يوم.
  final DateTime goldenDay = DateTime(2026, 12, 16, 12);
  setUp(() {
    debugAnalyticsNow = goldenDay;
    forecastClock = () => goldenDay;
  });
  tearDown(() {
    debugAnalyticsNow = null;
    forecastClock = DateTime.now;
  });

  testWidgets('analytics ranking, dark and light', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.reset);

    final db = app.DatabaseService.instance;
    await tester.runAsync(() async {
      await db.clearAllForTesting();
      await db.addAccount(
          bankName: 'البنك التجاري الدولي - CIB',
          accountType: 'credit_card',
          last4: '6520',
          initialBalance: 48759.50);
      await db.addAccount(
          bankName: 'البنك الأهلي المصري - NBE',
          accountType: 'debit_card',
          last4: '4512',
          initialBalance: 18450.00);
      for (final List<String> m in <List<String>>[
        <String>[
          'CIB',
          'Your Credit Card ending with 6520 was used for EGP 1,240.50 at CARREFOUR EGYPT on 10-DEC-2026 18:20. Available credit limit is EGP 48,759.50.'
        ],
        <String>[
          'CIB',
          'Your Credit Card ending with 6520 was used for EGP 320.00 at TALABAT EGYPT on 10-DEC-2026 21:05. Available credit limit is EGP 48,439.50.'
        ],
        <String>[
          'NBE',
          'تم خصم مبلغ 2,500.00 جم من حسابك رقم ***4512 بتاريخ 10/12/2026 الساعة 14:30 سحب نقدي من ماكينة ATM فرع الهرم. رصيدك المتاح هو 18,450.00 جم.'
        ],
        <String>[
          'CIB',
          'Your Credit Card ending with 6520 was used for EGP 640.00 at UBER TRIP on 09-DEC-2026 08:10. Available credit limit is EGP 49,040.00.'
        ],
        <String>[
          'NBE',
          'تم خصم مبلغ 180.00 جم من حسابك رقم ***4512 بتاريخ 08/12/2026 مقابل فاتورة كهرباء. رصيدك المتاح 18,270.00 جم.'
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

    await _waitForBackfill(tester);
    await tester.tap(find.text('التحليلات').last);
    await _settle(tester, frames: 4);
    // قراءة التحليلات في زمن حقيقي، فبنمشي الساعة الحقيقية مش الوهمية.
    await pumpRealTime(tester);
    await _settle(tester, frames: 10);
    // انزل للترتيب.
    await tester.drag(find.byType(ListView).last, const Offset(0, -260));
    await _settle(tester, frames: 8);
    _expectPageHasData();
    await _shot(tester, 'shots/analytics-01-dark.png');

    // التجار.
    await tester.tap(find.byKey(const Key('breakdown-mode-merchants')));
    await _settle(tester, frames: 8);
    _expectPageHasData();
    await _shot(tester, 'shots/analytics-02-merchants-dark.png');

    // فاتح.
    await tester.tap(find.byTooltip('تبديل الوضع الليلي والنهاري').first);
    await _settle(tester, frames: 12);
    _expectPageHasData();
    await _shot(tester, 'shots/analytics-03-light.png');
  });
}
