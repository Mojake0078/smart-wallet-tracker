// مراجعة التصميم: شاشات محمد على تلات عروض (٣٢٠ / ٣٦٠ / ٤١١) في الوضعين.
//
// البنود ٣٤ و٣٦ و٣٧: شاشة الحسابات، تباين الفاتح/الغامق، والتخطيط على
// أضيق وأعرض عرض موبايل. الاختبار بيصوّر الشاشات الأربعة في كل تركيبة،
// وبيفشل لو أي شاشة رمت خطأ في التخطيط (overflow) — يعني القطع بيبان هنا
// قبل ما يبان في صورة.
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/commitments.dart' show forecastClock;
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
    // piastres: العمود integer في المخطط الجديد، والقيمة اللي فوق بالجنيه.
    'amount': (amount * 100).round(),
    'category': category,
    'raw_sms': 'رسالة تجريبية: $title',
    'source_sender': sender,
    'received_at': at.toIso8601String(),
    'dedupe_key': 'rv-$title-${at.toIso8601String()}',
    'created_at': at.toIso8601String(),
  });
}

Future<void> _seed(app.DatabaseService db) async {
  await db.clearAllForTesting();
  await db.addAccount(
      bankName: 'البنك التجاري الدولي - CIB',
      accountType: 'credit_card',
      last4: '7733',
      initialBalance: 2677);
  await db.addAccount(
      bankName: 'البنك الأهلي المصري - NBE',
      accountType: 'debit_card',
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

  final Database raw = await db.database;
  for (final List<Object?> row in <List<Object?>>[
    <Object?>['food', 2500.0],
    <Object?>['restaurants', 900.0],
  ]) {
    await raw.insert(
      'category_budgets',
      <String, Object?>{
        'category_id': row[0],
        'monthly_limit': row[1],
        'updated_at': DateTime.now().toIso8601String(),
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  final DateTime today = DateTime(2026, 12, 17, 9, 20);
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
      at: today,
      accountId: idOf('4512'));
  await _insertTx(db,
      title: 'CARREFOUR EGYPT',
      type: 'debit',
      amount: 1240.50,
      category: 'food',
      at: today.subtract(const Duration(days: 1, hours: -3)),
      accountId: idOf('4512'));
  await _insertTx(db,
      title: 'راتب الشركة',
      type: 'credit',
      amount: 15000,
      category: 'salary',
      at: today.subtract(const Duration(days: 2)),
      accountId: idOf('4512'),
      sender: 'NBE');
  await _insertTx(db,
      title: 'VODAFONE',
      type: 'debit',
      amount: 250,
      category: 'internet_mobile',
      at: today.subtract(const Duration(days: 2, hours: -2)),
      accountId: idOf('3091'),
      sender: 'BM');
}

Future<void> _settle(WidgetTester tester, {int rounds = 5}) async {
  for (var i = 0; i < rounds; i++) {
    await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 350)));
    await tester.pump(const Duration(milliseconds: 150));
    _drain(tester);
  }
}

Future<void> _scrollTo(WidgetTester tester, Finder target,
    {int moves = 14}) async {
  for (var i = 0; i < moves; i++) {
    if (target.evaluate().isNotEmpty) {
      try {
        await tester.ensureVisible(target.first);
        await tester.pump(const Duration(milliseconds: 200));
      } catch (_) {
        // هدف جوه قايمة أفقية: مش محتاج ensureVisible.
      }
      return;
    }
    await tester.dragFrom(const Offset(160, 500), const Offset(0, -280));
    await tester.pump(const Duration(milliseconds: 200));
    _drain(tester);
  }
}

void main() {
  // ساعة مثبّتة على يوم توليد اللقطات: كارت «تقدير تصرف النهاردة» بيحسب
  // الأيام الباقية في الشهر من تاريخ النهاردة، فلقطة بلا ساعة ثابتة بتتغيّر
  // كل يوم لوحدها (كان بيبان كأن الشاشة اتغيّرت وهي ما اتغيّرتش). نفس
  // الطريقة اللي في account_sheet_closing_capture_test وanalytics_capture_test.
  setUp(() => forecastClock = () => DateTime(2026, 12, 18));
  tearDown(() => forecastClock = DateTime.now);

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

  // عروض الموبايل اللي بند ٣٧ بيسميهم، بارتفاع حقيقي لكل واحد.
  const Map<int, double> widths = <int, double>{
    320: 568,
    360: 640,
    411: 731,
  };

  testWidgets('٣ عروض × وضعين: الرئيسية والحسابات والعمليات والإعدادات',
      (WidgetTester tester) async {
    final app.DatabaseService db = app.DatabaseService.instance;
    await tester.runAsync(() async => _seed(db));

    for (final MapEntry<int, double> size in widths.entries) {
      tester.view.physicalSize = Size(size.key * 2.0, size.value * 2.0);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(tester.view.reset);

      for (final bool dark in <bool>[true, false]) {
        // مفتاح جديد لكل تركيبة: نفس الويدجت بمفتاح جديد = حالة جديدة من
        // الأول، فالسكرول ومسار الشاشة مايتوارثوش من التركيبة اللي قبلها.
        await tester.pumpWidget(app.SmartBankTrackerApp(
            key: ValueKey<String>('${size.key}-$dark')));
        await _settle(tester);
        if (!dark) {
          await tester
              .tap(find.byTooltip('تبديل الوضع الليلي والنهاري').first);
          await _settle(tester, rounds: 4);
        }
        final String theme = dark ? 'dark' : 'light';
        final String tag = 'rv-${size.key}-$theme';

        // الرئيسية: الكروت والحسابات (بند ٣٤).
        await captureShot(tester, 'shots/$tag-home.png');
        expect(tester.takeException(), isNull,
            reason: '$tag: الرئيسية رمت خطأ في التخطيط');
        await _scrollTo(tester, find.text('فودافون كاش'));
        await captureShot(tester, 'shots/$tag-accounts.png');
        expect(tester.takeException(), isNull,
            reason: '$tag: قايمة الحسابات رمت خطأ في التخطيط');

        // كل العمليات.
        final Finder openAll = find.byKey(const Key('tx-open-all'));
        await _scrollTo(tester, openAll);
        await tester.tap(openAll.first);
        await _settle(tester);
        await captureShot(tester, 'shots/$tag-tx.png');
        expect(tester.takeException(), isNull,
            reason: '$tag: كل العمليات رمت خطأ في التخطيط');
        await tester.binding.handlePopRoute();
        await _settle(tester, rounds: 3);

        // الإعدادات.
        await tester.tap(find.text('الإعدادات').last);
        await _settle(tester);
        await captureShot(tester, 'shots/$tag-settings.png');
        expect(tester.takeException(), isNull,
            reason: '$tag: الإعدادات رمت خطأ في التخطيط');
        await tester.binding.handlePopRoute();
        await _settle(tester, rounds: 3);

        if (!dark) {
          await tester
              .tap(find.byTooltip('تبديل الوضع الليلي والنهاري').first);
          await _settle(tester, rounds: 4);
        }
      }
    }
  });
}
