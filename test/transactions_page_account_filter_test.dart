// فلتر «الحساب» في شاشة «كل العمليات».
//
// الشاشة دي كان فيها فلتر للشهر والنوع والترتيب بس، ومجموعة «الحساب» كانت في
// تصفية الرئيسية لوحدها. الاختبارات هنا بتحرس التلات حالات اللي المجموعة
// بتوعد بيهم، وكلها بتتقري من القاعدة بنفس شرط `_txSearchWhere`:
// - «من غير حساب» بيسيب المعاملات اللي مالها حساب بس.
// - حساب بعينه بيقصّ القايمة على معاملاته هو.
// - «كل الحسابات» بيرجّع القايمة كاملة.
//
// والاختيار بيفضل بعد ما الشيت يتقفل، زي باقي الفلاتر: بيتحفظ في
// `TransactionsFilter` اللي الشاشة بتبعته للقاعدة.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/main.dart' as app;
import 'package:smart_bank_tracker_egypt/transactions_page.dart';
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

Future<void> _insertTx(
  app.DatabaseService db, {
  required String title,
  required double amount,
  required DateTime at,
  int? accountId,
  String type = 'debit',
}) async {
  final Database raw = await db.database;
  await raw.insert('transactions', <String, Object?>{
    'account_id': accountId,
    'title': title,
    'type': type,
    'amount': amount,
    'category': 'other',
    'raw_sms': 'رسالة تجريبية: $title',
    'source_sender': 'CIB',
    'received_at': at.toIso8601String(),
    'dedupe_key': 'tx-$title-${at.toIso8601String()}',
    'created_at': at.toIso8601String(),
  });
}

Widget _harness(app.DatabaseService db, List<Map<String, dynamic>> accounts) {
  return MaterialApp(
    theme: harnessTheme(Brightness.dark),
    home: Directionality(
      textDirection: TextDirection.rtl,
      child: TransactionsPage(
        load: (TransactionsFilter filter, int limit, int offset) =>
            db.transactionsSearch(
          query: filter.query,
          type: filter.type,
          month: filter.month,
          billsOnly: filter.billsOnly,
          accountId: filter.accountId,
          unlinkedOnly: filter.unlinkedOnly,
          sort: filter.sort,
          limit: limit,
          offset: offset,
        ),
        count: (TransactionsFilter filter) => db.transactionsSearchCount(
          query: filter.query,
          type: filter.type,
          month: filter.month,
          billsOnly: filter.billsOnly,
          accountId: filter.accountId,
          unlinkedOnly: filter.unlinkedOnly,
        ),
        totals: (TransactionsFilter filter) => db.transactionsSearchTotals(
          query: filter.query,
          type: filter.type,
          month: filter.month,
          billsOnly: filter.billsOnly,
          accountId: filter.accountId,
          unlinkedOnly: filter.unlinkedOnly,
        ),
        months: () => db.transactionMonths(),
        accounts: accounts,
        onOpen: (Map<String, dynamic> _) {},
      ),
    ),
  );
}

/// الشيب اللي بيفتح شيت الحساب، والخيار اللي جواه.
Future<void> _tap(WidgetTester tester, Key key) async {
  final Finder target = find.byKey(key);
  await tester.ensureVisible(target);
  await tester.pump(const Duration(milliseconds: 300));
  await tester.tap(target);
  // الشيت بياخد أنيميشن الفتح، والقايمة بتحتاج زمن حقيقي تقرا من القاعدة.
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(isolateTestDatabases);
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  setUpAll(() {
    for (final String name in _mockedChannels) {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(
              MethodChannel(name), (MethodCall call) async => null);
    }
  });

  late app.DatabaseService db;
  late List<Map<String, dynamic>> accounts;
  late int cib;
  late int nbe;

  setUp(() async {
    db = app.DatabaseService.instance;
    await db.clearAllForTesting();
    await db.addAccount(
        bankName: 'البنك التجاري الدولي - CIB',
        accountType: 'credit_card',
        last4: '6520',
        initialBalance: 47700);
    await db.addAccount(
        bankName: 'البنك الأهلي المصري - NBE',
        accountType: 'debit_card',
        last4: '4512',
        initialBalance: 33450);
    accounts = await db.getAccounts();
    cib = accounts.firstWhere((Map<String, dynamic> a) => a['last4'] == '6520')['id']
        as int;
    nbe = accounts.firstWhere((Map<String, dynamic> a) => a['last4'] == '4512')['id']
        as int;

    final DateTime at = DateTime(2026, 12, 14, 18, 20);
    await _insertTx(db,
        title: 'CARREFOUR EGYPT', amount: 1240.50, at: at, accountId: cib);
    await _insertTx(db,
        title: 'AMAZON EG',
        amount: 800,
        at: at.add(const Duration(hours: 1)),
        accountId: nbe);
    // مرسل مالوش حساب عند المستخدم، فالمعاملة بتتسجل من غير حساب.
    await _insertTx(db,
        title: 'UBER EGYPT',
        amount: 120,
        at: at.add(const Duration(hours: 2)));
  });

  Future<void> pumpPage(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(_harness(db, accounts));
    await _settle(tester);
  }

  testWidgets('«من غير حساب» بيسيب المعاملات اللي مالها حساب بس',
      (WidgetTester tester) async {
    await pumpPage(tester);

    // التلاتة ظاهرين قبل أي تصفية.
    expect(find.text('CARREFOUR EGYPT'), findsOneWidget);
    expect(find.text('AMAZON EG'), findsOneWidget);
    expect(find.text('UBER EGYPT'), findsOneWidget);

    await _tap(tester, const Key('tx-chip-account'));
    await _tap(tester, const Key('tx-account-unlinked'));
    await _settle(tester, frames: 4);

    // الشيت اتقفل والاختيار فضل: القايمة اتقصّت على اللي مالوش حساب.
    expect(find.text('UBER EGYPT'), findsOneWidget);
    expect(find.text('CARREFOUR EGYPT'), findsNothing);
    expect(find.text('AMAZON EG'), findsNothing);
    expect(find.text('1 معاملة'), findsOneWidget);
    expect(find.text('120.00 ج.م'), findsOneWidget);
    // اسم الاختيار على الشيب، زي باقي الفلاتر.
    expect(find.text('من غير حساب'), findsOneWidget);
  });

  testWidgets('اختيار حساب بيقصّ القايمة على معاملاته هو بس',
      (WidgetTester tester) async {
    await pumpPage(tester);

    await _tap(tester, const Key('tx-chip-account'));
    await _tap(tester, Key('tx-account-$nbe'));
    await _settle(tester, frames: 4);

    expect(find.text('AMAZON EG'), findsOneWidget);
    expect(find.text('CARREFOUR EGYPT'), findsNothing);
    expect(find.text('UBER EGYPT'), findsNothing);
    expect(find.text('1 معاملة'), findsOneWidget);
    // الإجمالي إجمالي المطابق، مش إجمالي الشاشة كلها.
    expect(find.text('800.00 ج.م'), findsOneWidget);
    expect(find.textContaining('4512'), findsWidgets);
  });

  testWidgets('«كل الحسابات» بيرجّع القايمة كاملة', (WidgetTester tester) async {
    await pumpPage(tester);

    await _tap(tester, const Key('tx-chip-account'));
    await _tap(tester, Key('tx-account-$cib'));
    await _settle(tester, frames: 4);
    expect(find.text('AMAZON EG'), findsNothing);

    await _tap(tester, const Key('tx-chip-account'));
    await _tap(tester, const Key('tx-account-all'));
    await _settle(tester, frames: 4);

    expect(find.text('CARREFOUR EGYPT'), findsOneWidget);
    expect(find.text('AMAZON EG'), findsOneWidget);
    expect(find.text('UBER EGYPT'), findsOneWidget);
    expect(find.text('3 معاملة'), findsOneWidget);
    // الشيب رجع لاسم المجموعة لما الاختيار بقى «الكل».
    expect(find.text('الحساب'), findsOneWidget);
  });

  testWidgets('الحساب بيتجمع مع باقي الفلاتر بدل ما يلغيها',
      (WidgetTester tester) async {
    await pumpPage(tester);

    // نوع + حساب مع بعض: دخل الحساب ده بس.
    await tester.tap(find.text('دخل'));
    await _settle(tester, frames: 3);
    await _tap(tester, const Key('tx-chip-account'));
    await _tap(tester, Key('tx-account-$cib'));
    await _settle(tester, frames: 4);
    expect(find.text('CARREFOUR EGYPT'), findsNothing);
    expect(find.text('مفيش معاملات تطابق البحث أو الفلتر ده.'), findsOneWidget);

    // و«الكل» في النوع ما بيمسحش الحساب: القايمة بترجع لمعاملات الحساب بس.
    await tester.tap(find.text('الكل').first);
    await _settle(tester, frames: 4);
    expect(find.text('CARREFOUR EGYPT'), findsOneWidget);
    expect(find.text('AMAZON EG'), findsNothing);
    expect(find.text('UBER EGYPT'), findsNothing);
  });
}
