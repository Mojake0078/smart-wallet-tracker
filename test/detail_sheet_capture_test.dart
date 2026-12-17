// لقطة ورقة تفاصيل المعاملة: التحكم الأربعة (النوع، الحساب، اسم المتجر،
// التصنيف) ظاهرة تحت البطاقة، وبعدين الصف في القائمة بعد ما يتحول لتحويل.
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

/// الصفحة الفاضية مش تصميم: لو المعاملة اللي الورقة بتتكلم عنها مش على
/// الشاشة، الاختبار بيفشل ويقول كده بدل ما يقارن صورة فاضية بالـbaseline.
void _expectTransactionOnScreen() {
  expect(find.text('CARREFOUR EGYPT'), findsWidgets,
      reason: 'المعاملة مش على الشاشة: البيانات اختفت قبل اللقطة');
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
  // تانية تمسح صفوفها وهي شغالة، واللقطة بتصوّر بيانات حد تاني.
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

  testWidgets('detail sheet controls', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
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
      await db.processIncomingSms('CIB',
          'Your Credit Card ending with 6520 was used for EGP 1,240.50 at CARREFOUR EGYPT on 10-DEC-2026 18:20. Available credit limit is EGP 48,759.50.');
      await db.processIncomingSms('NBE',
          'تم خصم مبلغ 2,500.00 جم من حسابك رقم ***4512 بتاريخ 10/12/2026 الساعة 14:30 سحب نقدي من ماكينة ATM فرع الهرم. رصيدك المتاح هو 18,450.00 جم.');
      // «التاريخ المسجّل» في الورقة بياخد وقت التسجيل، والتسجيل بيحصل
      // بـDateTime.now(). لقطة فيها ساعة حقيقية بتتحرك كل تشغيل (14:19 في
      // تشغيل و14:39 في اللي بعده)، فمش baseline. بنثبّت الوقت على وقت
      // الرسالة نفسها قبل الالتقاط.
      final Database raw = await db.database;
      await raw.rawUpdate(
        'UPDATE transactions SET received_at = ?, created_at = ?',
        <Object?>['2026-12-10T18:20:00.000', '2026-12-10T18:20:00.000'],
      );
    });

    await tester.pumpWidget(const app.SmartBankTrackerApp());
    for (var i = 0; i < 6; i++) {
      await tester
          .runAsync(() => Future<void>.delayed(const Duration(milliseconds: 500)));
      await _settle(tester, frames: 4);
    }

    // افتح أول معاملة من القائمة. لازم نقرّبها الأول: الصف بيسقط تحت الشاشة
    // لما الخط يبقى أطول، والتاب على حتة بره الـviewport مابيوصلش للصف —
    // الورقة ما بتتفتحش والاختبار يعدّي لأن «CARREFOUR EGYPT» موجود كمان في
    // قائمة التحليلات، فتتسجّل لقطة لشاشة تانية باسم الورقة.
    // بننزل لحد ما الصف يتبني ويبان: القايمة lazy، و`ensureVisible` على صف
    // لسه ما اتبناش بيرمي «No element» بدل ما يودّي له.
    await tester.scrollUntilVisible(
      find.text('CARREFOUR EGYPT'),
      240,
      scrollable: find
          .descendant(
              of: find.byType(ListView).first,
              matching: find.byType(Scrollable))
          .first,
    );
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.text('CARREFOUR EGYPT').first);
    await _settle(tester, frames: 16);
    // والورقة نفسها لازم تكون مفتوحة فعلًا قبل أي لقطة.
    expect(find.text('تفاصيل المعاملة'), findsWidgets,
        reason: 'الورقة ما اتفتحتش: التاب مالقاش الصف');
    _expectTransactionOnScreen();
    await _shot(tester, 'shots/sheet-01-open.png');

    // حوّلها لتحويل: النوع بيتحفظ فوراً والبطاقة بتتغيّر. الكتابة في قاعدة
    // البيانات بتحصل في زمن حقيقي، فلازم runAsync.
    await tester.runAsync(() async {
      await tester.tap(find.byKey(const Key('tx-type-transfer')));
      await Future<void>.delayed(const Duration(milliseconds: 900));
    });
    await _settle(tester, frames: 16);
    _expectTransactionOnScreen();
    await _shot(tester, 'shots/sheet-02-transfer.png');

    // «تراجع»: بيرجّع النوع والمجاميع، مش الاسم بس.
    await tester.runAsync(() async {
      await tester.tap(find.text('تراجع'));
      await Future<void>.delayed(const Duration(milliseconds: 900));
    });
    await _settle(tester, frames: 12);
    _expectTransactionOnScreen();
    await _shot(tester, 'shots/sheet-04-undone.png');

    // الثيم الفاتح: نفس الورقة بنفس الجودة.
    await tester.tapAt(const Offset(200, 60));
    await _settle(tester, frames: 12);
    await tester.tap(find.byTooltip('تبديل الوضع الليلي والنهاري').first);
    await _settle(tester, frames: 12);
    await tester.tap(find.text('CARREFOUR EGYPT').first);
    await _settle(tester, frames: 16);
    _expectTransactionOnScreen();
    await _shot(tester, 'shots/sheet-05-light.png');
    await tester.tapAt(const Offset(200, 60));
    await _settle(tester, frames: 12);

    // اقفل الورقة وبص على الصف في القائمة.
    await tester.tapAt(const Offset(200, 60));
    await _settle(tester, frames: 16);
    _expectTransactionOnScreen();
    await _shot(tester, 'shots/sheet-03-row-after.png');

    // طابور الرسايل بيلف كل ٥ ثواني، وقراءة قاعدة شغّالة وقت ما الشجرة
    // بتتمسح بتحمل مؤقّت مهلة بتاعها، وflutter_test بيعدّه تسريب. بنستنى
    // اللي بدأ يخلص قبل ما الاختبار يقفل — زي اختبار شاشة القفل.
    await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 800)));
    await tester.pump();
  });
}
