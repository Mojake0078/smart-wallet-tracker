// لقطات تغيير الخط والأيقونات: الرئيسية، الإعدادات، ومنتقي التصنيفات —
// كل واحدة في الوضع الليلي والنهاري.
//
// الغرض مش بوابة على صورة واحدة: التغيير هنا في الشكل نفسه، فلازم يبان على
// الشاشة. الملف ده بيبني التطبيق الحقيقي ببيانات ثابتة وبيصوّر التلات شاشات،
// فتشغيله على الفرع قبل التغيير وبعده بيدّي «قبل» و«بعد» من نفس الشجرة
// ونفس البيانات، من غير محاكي.
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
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
  final File file = File(path);
  if (!file.existsSync()) return;
  final FontLoader loader = FontLoader(family)
    ..addFont(Future<ByteData>.value(
        ByteData.view(Uint8List.fromList(file.readAsBytesSync()).buffer)));
  await loader.load();
}

/// خطوط الأيقونات: Material لسه مستخدم في أجزاء مش داخلة في التغيير ده،
/// وPhosphor للأسطح التلاتة اللي اتغيّرت.
Future<void> _loadIconFonts() async {
  final String? flutterRoot = Platform.environment['FLUTTER_ROOT'] ??
      '${Platform.environment['HOME']}/flutter';
  await _loadFont(
      '$flutterRoot/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
      'MaterialIcons');
  await _loadFont('assets/fonts/phosphor/Phosphor-Regular.ttf', 'Phosphor');
  await _loadFont('assets/fonts/phosphor/Phosphor-Fill.ttf', 'PhosphorFill');
}

Future<void> _settle(WidgetTester tester, {int frames = 10}) async {
  for (var i = 0; i < frames; i++) {
    await tester
        .runAsync(() => Future<void>.delayed(const Duration(milliseconds: 300)));
    await tester.pump(const Duration(milliseconds: 150));
    drainPlatformExceptions(tester);
  }
}

Future<void> _toggleTheme(WidgetTester tester) async {
  await tester.tap(find.byTooltip('تبديل الوضع الليلي والنهاري'));
  await _settle(tester, frames: 6);
}

Future<void> _tapTab(WidgetTester tester, String label) async {
  await tester.tap(find.text(label).last);
  await _settle(tester);
}

/// بيلفّ لحد صفوف المعاملات في الرئيسية.
Future<void> _scrollToTransactions(WidgetTester tester) async {
  final Finder homeList = find.byType(ListView).first;
  for (var i = 0; i < 5; i++) {
    if (find.textContaining('CARREFOUR').evaluate().isNotEmpty) break;
    await tester.drag(homeList, const Offset(0, -260));
    await tester.pump(const Duration(milliseconds: 200));
  }
  // الصف بيفضل ملزوق في آخر الشاشة تحت شريط التبويبات، والضغط عليه هناك
  // بيروح للشريط. بنلف شوية كمان عشان يطلع فوقه.
  await tester.drag(homeList, const Offset(0, -220));
  await tester.pump(const Duration(milliseconds: 300));
  // السحب بيسيب سرعة، والسكرول بيكمل حركة بعد ما الصباع يتشال، فاللقطة بتقع
  // في نص الحركة دي: أي تغيير في تكلفة الفريم بيزحزحها ١-٢px من غير أي تغيير
  // في الشكل. الوقفة دي بتلغي الحركة، فاللقطة على موضع واحد دايمًا.
  final ScrollableState settle = tester.state<ScrollableState>(
      find.descendant(of: homeList, matching: find.byType(Scrollable)).first);
  settle.position.jumpTo(settle.position.pixels);
  await tester.pumpAndSettle();
  // الموضع اللي بيستقر عليه هو آخر القايمة، وده نفس الإطار اللي لقطة الوضع
  // النهاري (06) كانت متصوّرة بيه من الأول: تلميح «اضغط مطوّل على البطاقة…»
  // بيبان في أوله متقصّ من تحت الهيدر. ده سطر ثابت في الشاشة (home-card-hint
  // في lib/main.dart)، مش طبقة مؤقتة، فمفيش حاجة تنتظرها أو تتقفل.
}

/// ورق التفاصيل ← صف التصنيف ← المنتقي بكل أيقونات التصنيفات.
Future<void> _openCategoryPicker(WidgetTester tester) async {
  await tester.tap(find.textContaining('CARREFOUR').first);
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(const Key('tx-category-row')));
  await tester.pumpAndSettle();
  await _settle(tester, frames: 4);
}

/// بيقفل المنتقي والورقة بالضغط برّه (نفس اللي بيتعمل في اختبار الورقة).
Future<void> _closeSheets(WidgetTester tester) async {
  await tester.tapAt(const Offset(200, 60));
  await tester.pumpAndSettle();
  await tester.tapAt(const Offset(200, 60));
  await tester.pumpAndSettle();
  await _settle(tester, frames: 4);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  setUpAll(isolateTestDatabases);

  setUpAll(() async {
    await loadAlexandria();
    await _loadFont('/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf', 'Roboto');
    await _loadFont(
        '/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf', 'Roboto');
    await _loadIconFonts();
    for (final String name in _mockedChannels) {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(
              MethodChannel(name), (MethodCall call) async => null);
    }
  });

  testWidgets('لقطات الخط والأيقونات: الرئيسية والإعدادات والتصنيفات',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2400); // 411 x 914 @2.625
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
      await db.addAccount(
          bankName: 'فودافون كاش',
          accountType: 'wallet',
          last4: '0101',
          initialBalance: 2699.00);
      for (final List<String> m in <List<String>>[
        <String>[
          'CIB',
          'Your Credit Card ending with 6520 was used for EGP 1,240.50 at CARREFOUR EGYPT on 10-DEC-2026 18:20. Available credit limit is EGP 48,759.50.'
        ],
        <String>[
          'CIB',
          'Your Credit Card ending with 6520 was used for EGP 320.00 at MCDONALDS CITY STARS on 10-DEC-2026 20:05. Available credit limit is EGP 47,519.00.'
        ],
        <String>[
          'NBE',
          'تم خصم مبلغ 2,500.00 جم من حسابك رقم ***4512 بتاريخ 10/12/2026 الساعة 14:30 سحب نقدي من ماكينة ATM فرع الهرم. رصيدك المتاح هو 18,450.00 جم.'
        ],
        <String>[
          'NBE',
          'تم خصم مبلغ 640.00 جنيه مصري من حسابك ***4512 سداد فاتورة كهرباء جنوب القاهرة بتاريخ 10/12/2026. رصيدك المتاح 13,560.00 جنيه مصري.'
        ],
        <String>[
          'VodafoneCash',
          'تم تحويل 150.00 جنيه من محفظتك إلى 01012345678 بتاريخ 10/12/2026. رصيدك الحالي 2,549.00 جنيه.'
        ],
        <String>[
          'InstaPay',
          'You have received an Instant Transfer of EGP 3,000.00 from sara.m@instapay to your account ***4512 on 10/12/2026. Ref: 610948990.'
        ],
      ]) {
        await db.processIncomingSms(m[0], m[1]);
      }
    });
    await tester.runAsync(() => pinRowDates(db));

    await tester.pumpWidget(const app.SmartBankTrackerApp());
    for (var i = 0; i < 6; i++) {
      await tester
          .runAsync(() => Future<void>.delayed(const Duration(milliseconds: 400)));
      await _settle(tester, frames: 3);
    }

    // 1. الرئيسية — شريط التبويبات وأزرار الهيدر.
    await captureShot(tester, 'shots/icons/01-home-dark.png');

    // 2. نفس الشاشة في النهاري.
    await _toggleTheme(tester);
    await captureShot(tester, 'shots/icons/02-home-light.png');

    // 3. الإعدادات — كل صفوف الإعدادات.
    await _tapTab(tester, 'الإعدادات');
    await captureShot(tester, 'shots/icons/03-settings-light.png');

    // 4. الإعدادات في الليلي.
    await _toggleTheme(tester);
    await captureShot(tester, 'shots/icons/04-settings-dark.png');

    // 5 و6. قايمة المعاملات — أيقونات التصنيفات في صفوفها.
    await _tapTab(tester, 'الرئيسية');
    await _scrollToTransactions(tester);
    await captureShot(tester, 'shots/icons/05-transactions-dark.png');
    await _toggleTheme(tester);
    await captureShot(tester, 'shots/icons/06-transactions-light.png');

    // 7 و8. منتقي التصنيفات: الأيقونات كلها في شرايحها الملوّنة.
    await _openCategoryPicker(tester);
    await captureShot(tester, 'shots/icons/07-categories-light.png');
    await _closeSheets(tester);
    await _toggleTheme(tester);
    await _openCategoryPicker(tester);
    await captureShot(tester, 'shots/icons/08-categories-dark.png');
    await _closeSheets(tester);

    // طابور الرسايل بيلف كل ٥ ثواني، فبنسيبه يخلص قبل ما الاختبار يقفل.
    await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 800)));
    await tester.pump();
  });
}
