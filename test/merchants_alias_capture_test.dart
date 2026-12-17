// لقطة قائمة التجار لنفس المحل بصيغ مختلفة: كارفور مكتوب تلات طرق.
// MERCHANT_SHOT بيحدد اسم الملف عشان نقدر نصوّر «قبل» و«بعد» من نفس الاختبار.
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

  testWidgets('the same shop under three spellings',
      (WidgetTester tester) async {
    final String shot = Platform.environment['MERCHANT_SHOT'] ??
        'shots/merchants-after.png';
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
      for (final List<String> m in <List<String>>[
        <String>[
          'CIB',
          'Your Credit Card ending with 6520 was used for EGP 1,240.50 at CARREFOUR on 10-DEC-2026 18:20. Available credit limit is EGP 47,519.00.'
        ],
        <String>[
          'CIB',
          'Your Credit Card ending with 6520 was used for EGP 380.00 at CARREFOUR EGYPT on 09-DEC-2026 19:05. Available credit limit is EGP 47,139.00.'
        ],
        <String>[
          'CIB',
          'Your Credit Card ending with 6520 was used for EGP 220.75 at Carrefour Egypt on 08-DEC-2026 12:40. Available credit limit is EGP 46,918.25.'
        ],
        <String>[
          'CIB',
          'Your Credit Card ending with 6520 was used for EGP 320.00 at TALABAT EGYPT on 10-DEC-2026 21:05. Available credit limit is EGP 46,598.25.'
        ],
        <String>[
          'CIB',
          'Your Credit Card ending with 6520 was used for EGP 640.00 at UBER TRIP on 09-DEC-2026 08:10. Available credit limit is EGP 45,958.25.'
        ],
      ]) {
        await db.processIncomingSms(m[0], m[1]);
      }
    });

    // قبل ما نرسم الواجهة: الصفوف اللي اتكتبت فعلاً في القاعدة اللي التطبيق
    // نفسه بيقرا منها. لو الصفر هنا، المشكلة في الاختبار مش في الصفحة.
    final List<Map<String, dynamic>>? seededRows =
        await tester.runAsync(() => db.getTransactions());
    final List<Map<String, dynamic>>? seededAccounts =
        await tester.runAsync(() => db.getAccounts());
    debugPrint('MERCHANTS_SEED rows=${seededRows?.length} '
        'accounts=${seededAccounts?.length}');
    expect(seededRows?.length, 5,
        reason: 'الرسايل الخمسة لازم تكون في القاعدة قبل ما الواجهة تتفتح');

    // التواريخ بتتثبّت قبل ما الواجهة تتفتح، عشان اللقطة متبقاش مرتبطة باليوم.
    await tester.runAsync(() => pinRowDates(db));
    await tester.pumpWidget(const app.SmartBankTrackerApp());
    for (var i = 0; i < 6; i++) {
      await tester
          .runAsync(() => Future<void>.delayed(const Duration(milliseconds: 500)));
      await _settle(tester, frames: 4);
    }

    await tester.tap(find.text('التحليلات').last);
    await _settle(tester, frames: 10);
    await tester.drag(find.byType(ListView).last, const Offset(0, -260));
    await _settle(tester, frames: 8);
    await tester.tap(find.byKey(const Key('breakdown-mode-merchants')));
    await _settle(tester, frames: 10);

    // الصفحة بتقرا من قاعدة البيانات في زمن حقيقي، فساعات كانت بتتصور وهي
    // لسه فاضية: #267 و#272 طلعوا صورة «مفيش بيانات»، و#270 طلع الصفوف. نفس
    // الكود ونفس الانتظار، فالفرق كان سرعة الجهاز مش سلوك التطبيق. بنستنى
    // الصف يظهر بنفسه قبل اللقطة، ولو ما ظهرش بنفشل بسبب واضح بدل ما ناخد
    // صورة للصفحة الفاضية ونسجّلها كمرجع.
    var waited = 0;
    while (find.text('CARREFOUR EGYPT').evaluate().isEmpty && waited < 40) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 250)));
      await _settle(tester, frames: 4);
      waited++;
    }
    expect(find.text('CARREFOUR EGYPT'), findsWidgets,
        reason: 'الصفحة ما وصلتش لبياناتها في ١٠ ثواني، فاللقطة كانت هتبقى '
            'للصفحة الفاضية بدل قائمة التجار');

    await _shot(tester, shot);
  });
}
