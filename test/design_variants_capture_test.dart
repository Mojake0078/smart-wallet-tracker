// لقطات النسخ التلاتة للتصميم: الرئيسية و«كل العمليات» في كل نسخة، من نفس
// البيانات، على نفس المقاس، وبنفس الحالة.
//
// الشاشات دي في lib/design_variants: شجرة ويدجت جديدة بتقرا نفس قاعدة
// التطبيق بعد ما الرسايل الحقيقية تتقري بالـparser، وبتستخدم نفس الخط ونفس
// دوال الفلوس ونفس تعريفات كروت البنوك والتصنيفات. اللي بيتغيّر بين النسخ
// هو الترتيب واللوحة، وده المقصود من المقارنة.
//
// الأسماء: shots/design-v{1,2,3}-{home,tx}.png، وshots/design-v{1,2,3}-home-dark.png.
//
// أول تشغيل على جهاز جديد بيرسم اللقطات ويحطها في test/failures كـ
// <الاسم>_newBaseline.png والاختبار بيفشل باسمها — ده مقصود في الهارنس ده:
// الأساس بيتاخد من رندر الجهاز اللي بيشغّل، مش من رندر حد تاني.
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/design_variants/v1_ora_structure_green.dart';
import 'package:smart_bank_tracker_egypt/design_variants/v2_ora_structure_blue.dart';
import 'package:smart_bank_tracker_egypt/design_variants/v3_own_design.dart';
import 'package:smart_bank_tracker_egypt/design_variants/variant_data.dart';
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
  'smart_wallet/sms_inbox',
];

void _drain(WidgetTester tester) => drainPlatformExceptions(tester);

Future<void> _loadFont(String path, String family) async {
  final Uint8List bytes = File(path).readAsBytesSync();
  final FontLoader loader = FontLoader(family)
    ..addFont(Future<ByteData>.value(ByteData.view(bytes.buffer)));
  await loader.load();
}

/// الساعة اللي الشاشات بتتقري عليها. مثبّتة، عشان الأرقام ما تتحركش مع
/// اليوم اللي بيتشغّل فيه الاختبار.
final DateTime _now = DateTime(2026, 12, 16, 13, 40);

Future<void> _insertTx(
  app.DatabaseService db, {
  required String title,
  required String type,
  required double amount,
  required String category,
  required DateTime at,
  int? accountId,
  String sender = 'CIB',
}) async {
  final Database raw = await db.database;
  await raw.insert('transactions', <String, Object?>{
    'account_id': accountId,
    'title': title,
    'type': type,
    'amount': amount,
    'category': category,
    'raw_sms': 'رسالة تجريبية: $title',
    'source_sender': sender,
    'received_at': at.toIso8601String(),
    'dedupe_key': 'design-$title-${at.toIso8601String()}',
    'created_at': at.toIso8601String(),
  });
}

/// نفس الحركات اللي شاشة «كل العمليات» بتتصوّر بيها، وزيادتها حركات
/// النهاردة (١٦ ديسمبر) عشان بلوك «تقدر تصرف النهاردة» يبقى له رقم حقيقي.
Future<void> _seed(app.DatabaseService db) async {
  await db.clearAllForTesting();
  await db.addAccount(
      bankName: 'البنك التجاري الدولي - CIB',
      accountType: 'debit_card',
      last4: '5207',
      initialBalance: 24667);
  await db.addAccount(
      bankName: 'البنك الأهلي المصري - NBE',
      accountType: 'credit_card',
      last4: '4512',
      initialBalance: 33450);
  await db.addAccount(
      bankName: 'بنك مصر - Banque Misr',
      accountType: 'debit_card',
      last4: '3091',
      initialBalance: 14200);
  await db.addAccount(
      bankName: 'فودافون كاش - Vodafone Cash',
      accountType: 'wallet',
      last4: '0101',
      initialBalance: 1499);
  final List<Map<String, dynamic>> accounts = await db.getAccounts();
  int idOf(String last4) => accounts
      .firstWhere((Map<String, dynamic> a) => a['last4'] == last4)['id'] as int;

  final DateTime monday = DateTime(2026, 12, 14, 11, 5);
  await _insertTx(db,
      title: 'رسوم التحويل',
      type: 'debit',
      amount: 0.75,
      category: 'bank_fees',
      at: monday,
      accountId: idOf('5207'));
  await _insertTx(db,
      title: 'إنستاباي',
      type: 'debit',
      amount: 750.75,
      category: 'transfers',
      at: monday.add(const Duration(minutes: 1)),
      accountId: idOf('5207'));
  await _insertTx(db,
      title: 'CARREFOUR EGYPT',
      type: 'debit',
      amount: 1240.50,
      category: 'food',
      at: monday.add(const Duration(hours: 3)),
      accountId: idOf('4512'));
  await _insertTx(db,
      title: 'TALABAT EGYPT',
      type: 'debit',
      amount: 350,
      category: 'restaurants',
      at: monday.add(const Duration(hours: 9)),
      accountId: idOf('4512'));

  final DateTime sunday = DateTime(2026, 12, 13, 10, 30);
  await _insertTx(db,
      title: 'AMAZON.EG',
      type: 'debit',
      amount: 800,
      category: 'shopping',
      at: sunday,
      accountId: idOf('3091'),
      sender: 'BM');
  await _insertTx(db,
      title: 'فاتورة كهرباء جنوب القاهرة',
      type: 'debit',
      amount: 640,
      category: 'utilities',
      at: sunday.add(const Duration(hours: 4)),
      accountId: idOf('3091'),
      sender: 'BM');
  await _insertTx(db,
      title: 'راتب الشركة',
      type: 'credit',
      amount: 15000,
      category: 'salary',
      at: sunday.add(const Duration(hours: 6)),
      accountId: idOf('4512'),
      sender: 'NBE');

  final DateTime saturday = DateTime(2026, 12, 12, 9, 15);
  await _insertTx(db,
      title: 'UBER EGYPT',
      type: 'debit',
      amount: 120,
      category: 'transport',
      at: saturday,
      accountId: idOf('4512'));
  await _insertTx(db,
      title: 'VODAFONE',
      type: 'debit',
      amount: 250,
      category: 'internet_mobile',
      at: saturday.add(const Duration(hours: 5)),
      accountId: idOf('5207'));

  // النهاردة: ١٦ ديسمبر.
  final DateTime today = DateTime(2026, 12, 16, 9, 20);
  await _insertTx(db,
      title: 'TALABAT EGYPT',
      type: 'debit',
      amount: 185,
      category: 'restaurants',
      at: today,
      accountId: idOf('4512'));
  await _insertTx(db,
      title: 'UBER EGYPT',
      type: 'debit',
      amount: 62,
      category: 'transport',
      at: today.add(const Duration(hours: 2)),
      accountId: idOf('5207'));
  await _insertTx(db,
      title: 'VODAFONE',
      type: 'debit',
      amount: 250,
      category: 'internet_mobile',
      at: today.add(const Duration(hours: 3, minutes: 20)),
      accountId: idOf('3091'),
      sender: 'BM');
}

Future<void> _pump(WidgetTester tester, Widget screen) async {
  await tester.pumpWidget(MaterialApp(
    debugShowCheckedModeBanner: false,
    locale: const Locale('ar'),
    supportedLocales: const <Locale>[Locale('ar'), Locale('en')],
    localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
      GlobalMaterialLocalizations.delegate,
      GlobalWidgetsLocalizations.delegate,
      GlobalCupertinoLocalizations.delegate,
    ],
    home: screen,
  ));
  for (var i = 0; i < 3; i++) {
    await tester.pump(const Duration(milliseconds: 250));
    _drain(tester);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;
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

  testWidgets('design variants: home and all transactions',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.reset);

    final app.DatabaseService db = app.DatabaseService.instance;
    late VariantData data;
    await tester.runAsync(() async {
      await _seed(db);
      data = await VariantData.load(now: _now);
      debugPrint('CAPTURE_VARIANTS rows=${data.rows.length} '
          'accounts=${data.accounts.length} today=${data.todaySpend} '
          'monthSpend=${data.monthSpend} income=${data.monthIncome} '
          'remaining=${data.remaining} daily=${data.dailyAllowance} '
          'daysLeft=${data.daysLeft}');
    });

    // النسخة ١: هوية محمد الخضرا + هيكل ORA.
    await _pump(tester, Variant1Home(data: data, dark: false));
    await captureShot(tester, 'shots/design-v1-home.png');
    await _pump(tester, Variant1Transactions(data: data, dark: false));
    await captureShot(tester, 'shots/design-v1-tx.png');
    await _pump(tester, Variant1Home(data: data, dark: true));
    await captureShot(tester, 'shots/design-v1-home-dark.png');

    // النسخة ٢: نفس الهيكل بلوحة زرقا.
    await _pump(tester, Variant2Home(data: data, dark: false));
    await captureShot(tester, 'shots/design-v2-home.png');
    await _pump(tester, Variant2Transactions(data: data, dark: false));
    await captureShot(tester, 'shots/design-v2-tx.png');
    await _pump(tester, Variant2Home(data: data, dark: true));
    await captureShot(tester, 'shots/design-v2-home-dark.png');

    // النسخة ٣: تصميمي أنا.
    await _pump(tester, Variant3Home(data: data, dark: false));
    await captureShot(tester, 'shots/design-v3-home.png');
    await _pump(tester, Variant3Transactions(data: data, dark: false));
    await captureShot(tester, 'shots/design-v3-tx.png');
    await _pump(tester, Variant3Home(data: data, dark: true));
    await captureShot(tester, 'shots/design-v3-home-dark.png');
  });
}
