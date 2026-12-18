// لقطات مراجعة الواجهة (بنود 44–61) من محاكي Android حقيقي.
//
// الملف ده مقصود يكون منفصل عن integration_test/app_test.dart: ده بياخد
// لقطات للواجهة بس (بدون اختبار 1000 رسالة) عشان تشغيله يبقى قصير.
//
// التشغيل من جهاز/CI فيه محاكي:
//   flutter drive --driver=test_driver/integration_test.dart \
//                 --target=integration_test/ui_capture_test.dart
// والصور بتنزل في shots/ على جهاز التشغيل.
//
// لكل عرض شاشة (320/360/411dp) بيتاخد: الرئيسية غامق، المعاملات غامق،
// المحفظة غامق، المحفظة فاتح، الرئيسية فاتح = 5 لقطات × 3 عروض.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:smart_bank_tracker_egypt/main.dart' as app;
import 'package:smart_bank_tracker_egypt/user_name.dart';

// pumpAndSettle بيستنى طابور الفريمات يفضى، والتطبيق فيه مؤشرات تحميل
// مستمرة، فبنعمل pump لعدد فريمات ثابت بدل ما نعلّق.
Future<void> settle(WidgetTester tester,
    {int frames = 10, Duration step = const Duration(milliseconds: 250)}) async {
  for (var i = 0; i < frames; i++) {
    await tester.pump(step);
  }
}

Future<void> pumpUntil(
  WidgetTester tester,
  bool Function() condition, {
  Duration timeout = const Duration(seconds: 120),
}) async {
  final end = DateTime.now().add(timeout);
  while (DateTime.now().isBefore(end)) {
    await tester.pump(const Duration(milliseconds: 200));
    if (condition()) return;
  }
  throw Exception('timed out waiting for condition');
}

Future<void> shot(IntegrationTestWidgetsFlutterBinding binding, String name) async {
  try {
    await binding.takeScreenshot(name);
    print('SHOT_OK $name');
  } catch (e) {
    print('SCREENSHOT_FAILED $name: $e');
  }
}

Future<void> seed() async {
  final db = app.DatabaseService.instance;
  await db.clearAllForTesting();
  // سؤال الاسم في أول فتح مش جزء من اللقطات: العلامة بتتسجّل قبل ما التطبيق
  // يفتح، وإلا الحوار بيقعد فوق أول لقطة بدل ما تبان الشاشة.
  await markUserNameAsked(db);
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
  print('CAPTURE_SEED saved=$saved/${messages.length}');
}

Future<void> startApp(WidgetTester tester) async {
  app.main();
  await settle(tester);
  await pumpUntil(
    tester,
    () => find.byTooltip('استيراد من الرسايل القديمة').evaluate().isNotEmpty,
    timeout: const Duration(seconds: 60),
  );
  // أول تحميل من قاعدة البيانات بيخلص في لحظة؛ بنستنى الشاشة تسيب حالة التحميل.
  await settle(tester);
}

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    try {
      await binding.convertFlutterSurfaceToImage();
    } catch (e) {
      print('CONVERT_SURFACE_FAILED: $e');
    }
  });

  for (final spec in <List<Object>>[
    <Object>['320', 320.0, 2.0],
    <Object>['360', 360.0, 2.0],
    <Object>['411', 411.0, 2.625],
  ]) {
    final tag = spec[0] as String;
    final width = spec[1] as double;
    final dpr = spec[2] as double;

    testWidgets('ui capture $tag dp', (tester) async {
      // تغيير مقاس العرض بيخلي التطبيق يتصمم على 320/360/411dp. لو الجهاز
      // رفض التغيير، بنكمل بعرض الجهاز نفسه بدل ما الاختبار كله يفشل.
      try {
        tester.view.physicalSize = Size(width * dpr, 900 * dpr);
        tester.view.devicePixelRatio = dpr;
        addTearDown(tester.view.reset);
      } catch (e) {
        print('RESIZE_UNSUPPORTED $tag: $e');
      }

      await seed();
      await startApp(tester);
      await shot(binding, 'ui-$tag-01-home-dark');

      await tester.drag(find.byType(ListView).first, const Offset(0, -520));
      await settle(tester);
      await shot(binding, 'ui-$tag-02-transactions-dark');

      await tester.tap(find.text('المحفظة').last);
      await settle(tester);
      await shot(binding, 'ui-$tag-03-wallet-dark');

      await tester.tap(find.byIcon(Icons.light_mode).first);
      await settle(tester);
      await shot(binding, 'ui-$tag-04-wallet-light');

      await tester.tap(find.text('الرئيسية').last);
      await settle(tester);
      await shot(binding, 'ui-$tag-05-home-light');

      await tester.tap(find.byIcon(Icons.dark_mode).first);
      await settle(tester);
    });
  }

  // لقطات مسارات ORA الاربعة من المحاكي: كل مسار بيتفتح من صف الاعدادات زي
  // المستخدم، واللقطة بتورّي الشاشة اللي وصلها.
  testWidgets('ora tracks from settings', (tester) async {
    final IntegrationTestWidgetsFlutterBinding binding =
        IntegrationTestWidgetsFlutterBinding.ensureInitialized();
    await seed();
    app.main();
    await pumpUntil(tester, () => find.text('الرئيسية').evaluate().isNotEmpty);

    await tester.tap(find.text('الإعدادات').last);
    await settle(tester);

    final List<List<String>> tracks = <List<String>>[
      <String>['ora-01-ingest-a', 'settings-ora-ingest-a'],
      <String>['ora-02-insight', 'insight-settings-row'],
      <String>['ora-03-data', 'settings-ora-data'],
      <String>['ora-04-obligations', 'settings-ora-obligations'],
    ];
    for (final List<String> t in tracks) {
      final Finder row = find.byKey(Key(t[1]));
      for (var i = 0; i < 20 && row.evaluate().isEmpty; i++) {
        await tester.drag(find.byType(ListView).first, const Offset(0, -320));
        await settle(tester, frames: 3);
      }
      expect(row, findsOneWidget, reason: 'row ${t[1]} is missing');
      await tester.ensureVisible(row);
      await settle(tester, frames: 2);
      await tester.tap(row);
      await settle(tester, frames: 8);
      await shot(binding, t[0]);
      await tester.pageBack();
      await settle(tester, frames: 6);
    }
  });

}
