// لقطات شاشات مسار الثروة: صافي الثروة (غامق وفاتح)، الزكاة، وفاتورة
// الصاغة (الفورم، وسؤال «الأرقام مش متسقة»).
//
// البيانات ثابتة والساعة مثبّتة، فالصورة مابتتحركش مع اليوم. والصور المرجعية
// بتتولد من الرندر نفسه (زي باقي لقطات المشروع): أول تشغيل بيكتبها في
// test/failures، ومسار الدمج بياخد نسخة الـCI.
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/instalments.dart';
import 'package:smart_bank_tracker_egypt/main.dart' as app;
import 'package:smart_bank_tracker_egypt/ora/wealth/gold_invoice_page.dart';
import 'package:smart_bank_tracker_egypt/ora/wealth/invoice_photo_store.dart';
import 'package:smart_bank_tracker_egypt/ora/wealth/wealth_page.dart';
import 'package:smart_bank_tracker_egypt/ora/wealth/wealth_store.dart';
import 'package:smart_bank_tracker_egypt/ora/wealth/zakat_page.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../db_isolation.dart';
import '../shot_helper.dart'
    show harnessTheme, loadAlexandria, pumpRealTime;
import 'wealth_test_support.dart';

/// الشريط اللي فوق (الساعة والشبكة) مش موجود في الاختبار، فبندّي نفس الحيز
/// اللي بياخده على الموبايل — من غيره شريط العنوان بيلزق في حد الشاشة.
Widget _withStatusBar(BuildContext context, Widget? child) {
  final MediaQueryData data = MediaQuery.of(context);
  return MediaQuery(
    data: data.copyWith(
      padding: const EdgeInsets.only(top: 28),
      viewPadding: const EdgeInsets.only(top: 28),
    ),
    child: child ?? const SizedBox.shrink(),
  );
}

Future<void> _loadFont(String path, String family) async {
  final Uint8List bytes = File(path).readAsBytesSync();
  final FontLoader loader = FontLoader(family)
    ..addFont(
        Future<ByteData>.value(ByteData.view(Uint8List.fromList(bytes).buffer)));
  await loader.load();
}

List<Map<String, dynamic>> get _accounts => <Map<String, dynamic>>[
      <String, dynamic>{
        'id': 1,
        'bank_name': 'البنك التجاري الدولي - CIB',
        'account_type': 'debit_card',
        'last4': '4512',
        'balance': 18619.44,
        'closed_at': null,
      },
      <String, dynamic>{
        'id': 2,
        'bank_name': 'البنك الأهلي المصري - NBE',
        'account_type': 'wallet',
        'last4': '0912',
        'balance': 3250.00,
        'closed_at': null,
      },
      <String, dynamic>{
        'id': 3,
        'bank_name': 'بنك مصر',
        'account_type': 'credit_card',
        'last4': '6520',
        'balance': 8420.00,
        'closed_at': null,
      },
    ];

List<InstalmentPlan> get _plans => <InstalmentPlan>[
      InstalmentPlan(
        id: 1,
        providerName: 'فاليو',
        providerMark: 'V',
        monthlyAmount: 1250,
        instalmentCount: 12,
        paidCount: 4,
        startDate: DateTime(2026, 8, 5),
        purchasePrice: 15000,
      ),
    ];

/// بيانات ثابتة للقطات: عقار وشهادة وذهب بالجرام.
Future<void> _seed(WealthStore store, DateTime now) async {
  await store.clearAllForTesting();
  await store.saveGoldRate(5820, now: now);
  await store.addAsset(
      kind: 'real_estate', name: 'شقة المعادي', valueEgp: 2400000, now: now);
  await store.addAsset(
      kind: 'certificates', name: 'شهادة البنك الأهلي', valueEgp: 150000, now: now);
  await store.addGold(karat: 21, grams: 42.5, now: now);
  await store.addGold(karat: 24, grams: 8, now: now);
}

/// لقطة واحدة في `test/shots`.
///
/// `matchesGoldenFile` بيحل المسار نسبة لمجلد ملف الاختبار، وده هنا
/// `test/ora`، فالـ`../shots` هو المجلد الصح. وبنكتب المرجع أول مرة لوحده
/// (الملف مش موجود)، وبعد كده بنقارن بيه.
Future<void> _shot(WidgetTester tester, String name) async {
  final File baseline = File('test/shots/$name.png');
  final bool previous = autoUpdateGoldenFiles;
  if (!baseline.existsSync()) autoUpdateGoldenFiles = true;
  try {
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('../shots/$name.png'),
    );
  } finally {
    autoUpdateGoldenFiles = previous;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  setUpAll(isolateTestDatabases);
  setUpAll(() async {
    await app.DatabaseService.useInMemoryDatabaseForTesting();
    await loadAlexandria();
    final String flutterRoot = Platform.environment['FLUTTER_ROOT'] ??
        '${Platform.environment['HOME']}/sdk/flutter';
    await _loadFont(
        '/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf', 'Roboto');
    await _loadFont(
        '$flutterRoot/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
        'MaterialIcons');
  });

  final DateTime goldenDay = DateTime(2026, 12, 17, 12);

  testWidgets('صافي الثروة — غامق وفاتح', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.reset);

    final WealthStore store = WealthStore();
    await tester.runAsync(() => _seed(store, goldenDay));

    await tester.pumpWidget(MaterialApp(
      theme: harnessTheme(Brightness.dark),
      debugShowCheckedModeBanner: false,
      builder: _withStatusBar,
      home: WealthPage(
        store: store,
        now: () => goldenDay,
        loadAccounts: () async => _accounts,
        loadPlans: () async => _plans,
      ),
    ));
    await pumpUntilFound(tester, find.byKey(const Key('wealth-net')));
    await tester.pumpAndSettle();
    await _shot(tester, 'ora-wealth-01-net-dark');

    await tester.pumpWidget(MaterialApp(
      theme: harnessTheme(Brightness.light),
      debugShowCheckedModeBanner: false,
      builder: _withStatusBar,
      home: WealthPage(
        store: store,
        now: () => goldenDay,
        loadAccounts: () async => _accounts,
        loadPlans: () async => _plans,
      ),
    ));
    await pumpUntilFound(tester, find.byKey(const Key('wealth-net')));
    await tester.pumpAndSettle();
    await _shot(tester, 'ora-wealth-02-net-light');
  });

  testWidgets('الزكاة — بالسعر اللي كتبه', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.reset);

    final WealthStore store = WealthStore();
    await tester.runAsync(() => _seed(store, goldenDay));

    await tester.pumpWidget(MaterialApp(
      theme: harnessTheme(Brightness.dark),
      debugShowCheckedModeBanner: false,
      builder: _withStatusBar,
      home: ZakatPage(
        store: store,
        now: () => goldenDay,
        loadAccounts: () async => _accounts,
        loadPlans: () async => _plans,
      ),
    ));
    await pumpUntilFound(tester, find.byKey(const Key('zakat-nisab')));
    await tester.pumpAndSettle();
    await _shot(tester, 'ora-wealth-03-zakat-dark');
  });

  testWidgets('فاتورة الصاغة — الفورم وسؤال الأرقام', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.reset);

    final Directory temp = Directory.systemTemp.createTempSync('ora_shot_');
    addTearDown(() => temp.deleteSync(recursive: true));

    final WealthStore store = WealthStore();
    await tester.runAsync(() => _seed(store, goldenDay));

    // صورة فاتورة شكلية: نفس أبعاد صورة من الكاميرا تقريبًا.
    final List<int> png =
        File('test/fixtures/ora-wealth-invoice.png').readAsBytesSync();

    await tester.pumpWidget(MaterialApp(
      theme: harnessTheme(Brightness.dark),
      debugShowCheckedModeBanner: false,
      builder: _withStatusBar,
      home: GoldInvoicePage(
        store: store,
        photoStore: InvoicePhotoStore(baseDirectory: temp.path),
        now: () => goldenDay,
        pickImage: () async => png,
      ),
    ));
    await pumpUntilFound(tester, find.byKey(const Key('invoice-save')));

    await tester.tap(find.byKey(const Key('invoice-pick-photo')));
    await pumpUntilFound(tester, find.byKey(const Key('invoice-photo-preview')));
    // الصورة بتتفك شغل حقيقي (فك ترميز الملف)، فبنستنى زمن حقيقي قبل اللقطة.
    await pumpRealTime(tester, rounds: 8);
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('invoice-amount')), '9000');
    await tester.enterText(find.byKey(const Key('invoice-grams')), '2');
    await tester.tap(find.byKey(const Key('invoice-karat-21')));
    await tester.pumpAndSettle();
    await _shot(tester, 'ora-wealth-04-invoice-dark');

    await tester.tap(find.byKey(const Key('invoice-save')));
    await pumpUntilFound(tester, find.byKey(const Key('invoice-issues-dialog')));
    await _shot(tester, 'ora-wealth-05-invoice-ask-dark');
  });
}
