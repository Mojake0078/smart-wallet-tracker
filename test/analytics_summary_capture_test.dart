// ملخص الشهر في صفحة التحليلات: كل رقم بيقرا من spending.dart.
// ANALYTICS_SHOT بيحدد اسم اللقطة.
//
// الحركات في الصورة بتغطي القاعدتين: تحويل بين حساباته (700) محايد ومش في
// الدخل ولا في المصروف، وتحويل لرقم تاني (500) مصروف حقيقي وبيظهر في الترتيب،
// والاسترداد (200) بيتخصم من المصروف مش بيتضاف للدخل.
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
  'smart_wallet/sms_inbox',
];

Future<void> _loadFont(String path, String family) async {
  final Uint8List bytes = File(path).readAsBytesSync();
  final FontLoader loader = FontLoader(family)
    ..addFont(Future<ByteData>.value(ByteData.view(bytes.buffer)));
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
    await _loadFont('/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf', 'Roboto');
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

  testWidgets('month summary card, before and after', (WidgetTester tester) async {
    final String shot =
        Platform.environment['ANALYTICS_SHOT'] ?? 'shots/summary-after.png';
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
      // مصاريف الشهر
      await db.processIncomingSms('CIB',
          'Your Credit Card ending with 6520 was used for EGP 1,240.50 at CARREFOUR on 10-DEC-2026 18:20. Available credit limit is EGP 47,519.00.');
      await db.processIncomingSms('CIB',
          'Your Credit Card ending with 6520 was used for EGP 640.00 at UBER TRIP on 09-DEC-2026 08:10. Available credit limit is EGP 46,879.00.');
      // استرداد: بيتخصم من المصروف، مش دخل
      await db.processIncomingSms('CIB',
          'Your Credit Card ending with 6520 was refunded EGP 200.00 from CARREFOUR on 11-DEC-2026 12:00. Available credit limit is EGP 47,079.00.');
      // راتب
      await db.processIncomingSms('CIB',
          'Your account was credited with EGP 3,000.00 salary on 12-DEC-2026 09:00. Available credit limit is EGP 50,079.00.');
      // تحويل بين حساباته: مش مصروف
      await db.addAccount(
          bankName: 'البنك الأهلي المصري - NBE',
          accountType: 'debit_card',
          last4: '4512',
          initialBalance: 18450.00);
      await db.processIncomingSms('NBE',
          'تم تحويل مبلغ 700.00 جم من حسابك رقم ***4512 إلى حسابك الآخر بتاريخ 11/12/2026. رصيدك المتاح 17,750.00 جم.');
      // تحويل لرقم حد تاني: نفس التصنيف، بس ده مصروف لأن الفلوس خرجت منه فعلًا
      await db.addAccount(
          bankName: 'فودافون كاش - VF-Cash',
          accountType: 'wallet',
          last4: '0000',
          initialBalance: 1999.00);
      await db.processIncomingSms('VF-Cash',
          'تم تحويل مبلغ 500 جنيه لرقم 01012345678 بنجاح، مصاريف الخدمة 1 جنيه. رصيدك الحالي في فودافون كاش هو 1,499 جنيه.');
    });

    // التواريخ بتتثبّت قبل ما الواجهة تتفتح، عشان اللقطة متبقاش مرتبطة باليوم.
    await tester.runAsync(() => pinRowDates(db));
    await tester.pumpWidget(const app.SmartBankTrackerApp());
    for (var i = 0; i < 6; i++) {
      await tester
          .runAsync(() => Future<void>.delayed(const Duration(milliseconds: 500)));
      await _settle(tester, frames: 4);
    }

    await tester.tap(find.text('التحليلات').last);
    await _settle(tester, frames: 4);
    await pumpRealTime(tester);
    await _settle(tester, frames: 12);
    // الصفحة الفاضية مش تصميم: لو البيانات اختفت قبل اللقطة، الاختبار بيفشل
    // ويقول كده بدل ما يقارن صورة فاضية بالـbaseline ويسكت.
    expect(find.textContaining('مفيش مصاريف متسجلة'), findsNothing,
        reason: 'الصفحة رجعت فاضية: بيانات التحليلات اختفت قبل اللقطة');
    await _shot(tester, shot);

    // كارت مقارنة الشهور تحت آخر الشاشة. لقطة تانية اختيارية بالنزول عليه،
    // عشان رقمه يبان كامل مع الصافي اللي فوق؛ مالهاش baseline في الريبو،
    // فبتتصوّر بس لما ANALYTICS_SHOT_BOTTOM يتحدد.
    final String? bottom = Platform.environment['ANALYTICS_SHOT_BOTTOM'];
    if (bottom != null) {
      await tester.drag(find.byType(ListView).last, const Offset(0, -700));
      await _settle(tester, frames: 10);
      await _shot(tester, bottom);
    }
  });
}
