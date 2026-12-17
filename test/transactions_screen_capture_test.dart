// لقطات شاشة «كل العمليات» من التطبيق الحقيقي: القايمة، والبحث شغّال،
// والفلتر شغّال، في الوضعين.
//
// الأسماء: shots/tx-all-dark.png، tx-all-search-dark.png، tx-all-filter-dark.png،
// tx-all-search-light.png، tx-all-filter-light.png، tx-all-load-more-dark.png.
import 'package:smart_bank_tracker_egypt/money_storage.dart';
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

void _drain(WidgetTester tester) => drainPlatformExceptions(tester);

Future<void> _settle(WidgetTester tester, {int frames = 6}) async {
  for (var i = 0; i < frames; i++) {
    await tester
        .runAsync(() => Future<void>.delayed(const Duration(milliseconds: 300)));
    await tester.pump(const Duration(milliseconds: 150));
    _drain(tester);
  }
}

Future<void> _loadFont(String path, String family) async {
  final bytes = File(path).readAsBytesSync();
  final loader = FontLoader(family)
    ..addFont(
        Future<ByteData>.value(ByteData.view(Uint8List.fromList(bytes).buffer)));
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
  await raw.insertPounds('transactions', <String, Object?>{
    'account_id': accountId,
    'title': title,
    'type': type,
    'amount': amount,
    'category': category,
    'raw_sms': 'رسالة تجريبية: $title',
    'source_sender': sender,
    'received_at': at.toIso8601String(),
    'dedupe_key': 'cap-$title-${at.toIso8601String()}',
    'created_at': at.toIso8601String(),
  });
}

/// بينزل في الرئيسية لحد زرار «الكل» وبيدوسه.
Future<void> _openAllTransactions(WidgetTester tester) async {
  final Finder home = find.byType(ListView).first;
  for (var i = 0; i < 10; i++) {
    if (find.byKey(const Key('tx-open-all')).evaluate().isNotEmpty) break;
    await tester.drag(home, const Offset(0, -320));
    await tester.pump(const Duration(milliseconds: 200));
  }
  final Finder button = find.byKey(const Key('tx-open-all'));
  await tester.ensureVisible(button);
  await tester.pumpAndSettle();
  await tester.tap(button);
  await _settle(tester, frames: 8);
}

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
  final List<Map<String, dynamic>> accounts = await db.getAccounts();
  int idOf(String last4) => accounts
      .firstWhere((Map<String, dynamic> a) => a['last4'] == last4)['id'] as int;

  final DateTime monday = DateTime(2026, 12, 14, 11, 5);
  // الإثنين ١٤ ديسمبر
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
  // الأحد ١٣ ديسمبر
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
  // السبت ١٢ ديسمبر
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
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(isolateTestDatabases);
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  setUpAll(() async {
    await loadAlexandria();
    final String flutterRoot = Platform.environment['FLUTTER_ROOT'] ??
        '${Platform.environment['HOME']}/flutter';
    final String materialFonts =
        '$flutterRoot/bin/cache/artifacts/material_fonts';
    await _loadFont('/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf', 'Roboto');
    await _loadFont(
        '/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf', 'Roboto');
    await _loadFont('$materialFonts/MaterialIcons-Regular.otf', 'MaterialIcons');
    for (final String name in _mockedChannels) {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(
              MethodChannel(name), (MethodCall call) async => null);
    }
  });

  testWidgets('لقطات الشاشة: القايمة والبحث والفلتر، غامق وفاتح',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.reset);

    final app.DatabaseService db = app.DatabaseService.instance;
    await tester.runAsync(() => _seed(db));

    await tester.pumpWidget(const app.SmartBankTrackerApp());
    await _settle(tester, frames: 9);
    await _openAllTransactions(tester);

    await captureShot(tester, 'shots/tx-all-dark.png');

    // البحث شغّال: كلمة من اسم المتجر.
    await tester.enterText(find.byKey(const Key('tx-search-field')), 'CARREFOUR');
    await _settle(tester, frames: 4);
    await captureShot(tester, 'shots/tx-all-search-dark.png');

    await tester.tap(find.byKey(const Key('tx-search-clear')));
    await _settle(tester, frames: 3);

    // فلتر شغّال: الدخل بس.
    await tester.tap(find.text('دخل'));
    await _settle(tester, frames: 4);
    await captureShot(tester, 'shots/tx-all-filter-dark.png');

    // سويتش الوضع في شريط الرئيسية، فبنرجع له ونبدّل وبعدها نفتح الشاشة
    // تاني — مش بنلمس حاجة في الشاشة نفسها.
    tester.state<NavigatorState>(find.byType(Navigator).first).pop();
    await _settle(tester, frames: 4);
    await tester.tap(find.byTooltip('تبديل الوضع الليلي والنهاري').first);
    await _settle(tester, frames: 8);
    await _openAllTransactions(tester);

    // نفس الفلتر في الوضع الفاتح.
    await tester.tap(find.text('دخل'));
    await _settle(tester, frames: 4);
    await captureShot(tester, 'shots/tx-all-filter-light.png');

    // والبحث شغّال في الفاتح.
    await tester.tap(find.text('الكل'));
    await _settle(tester, frames: 3);
    await tester.enterText(find.byKey(const Key('tx-search-field')), 'فواتير');
    await _settle(tester, frames: 4);
    await captureShot(tester, 'shots/tx-all-search-light.png');
  });

  testWidgets('لقطة زرار «حمّل معاملات أقدم»', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.reset);

    final app.DatabaseService db = app.DatabaseService.instance;
    await tester.runAsync(() async {
      await _seed(db);
      final DateTime base = DateTime(2026, 11, 1, 12);
      for (var i = 0; i < 60; i++) {
        await _insertTx(db,
            title: 'متجر ${i + 1}',
            type: 'debit',
            amount: (20 + i).toDouble(),
            category: i.isEven ? 'food' : 'shopping',
            at: base.add(Duration(hours: i)));
      }
    });

    await tester.pumpWidget(const app.SmartBankTrackerApp());
    await _settle(tester, frames: 9);
    await _openAllTransactions(tester);

    final Finder list = find.byKey(const Key('tx-list'));
    final Finder more = find.byKey(const Key('tx-load-older'));
    for (var i = 0; i < 40 && more.evaluate().isEmpty; i++) {
      await tester.drag(list, const Offset(0, -900));
      await tester.pump(const Duration(milliseconds: 120));
    }
    await tester.ensureVisible(more);
    await _settle(tester, frames: 3);
    await captureShot(tester, 'shots/tx-all-load-more-dark.png');
  });
}
