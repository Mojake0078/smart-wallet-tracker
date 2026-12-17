// مجموعة «الحساب» لما مفيش حسابات مضافة.
//
// المشكلة اللي الاختبارات دي بتحرسها: المجموعة كانت بتختفي خالص لما `accounts`
// فاضية، فاللي بيدوّر على «من غير حساب» ما يلاقيش المجموعة ولا يعرف ليه.
// المطلوب في الشاشتين: العنوان يفضل ظاهر، وسطر واحد عربي يقول مفيش حسابات،
// والرئيسية كمان معاها طريق يضيف حساب.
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

Future<void> _insertTx(app.DatabaseService db,
    {required String title, required DateTime at}) async {
  final Database raw = await db.database;
  await raw.insert('transactions', <String, Object?>{
    'account_id': null,
    'title': title,
    'type': 'debit',
    'amount': 120,
    'category': 'other',
    'raw_sms': 'رسالة تجريبية: $title',
    'source_sender': 'CIB',
    'received_at': at.toIso8601String(),
    'dedupe_key': 'tx-$title-${at.toIso8601String()}',
    'created_at': at.toIso8601String(),
  });
}

Widget _harness(app.DatabaseService db) {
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
        accounts: const <Map<String, dynamic>>[],
        onOpen: (Map<String, dynamic> _) {},
      ),
    ),
  );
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

  testWidgets('شاشة كل العمليات: شيب الحساب بيفتح مجموعة فيها سطر مش فاضي',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.reset);

    final db = app.DatabaseService.instance;
    await tester.runAsync(() async {
      await db.clearAllForTesting();
      await _insertTx(db, title: 'UBER EGYPT', at: DateTime(2026, 12, 14, 18));
    });

    await tester.pumpWidget(_harness(db));
    await _settle(tester);

    // الشيب نفسه موجود رغم إن مفيش حسابات.
    expect(find.byKey(const Key('tx-chip-account')), findsOneWidget);
    expect(find.text('الحساب'), findsOneWidget);

    final Finder chip = find.byKey(const Key('tx-chip-account'));
    await tester.ensureVisible(chip);
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(chip);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    // المجموعة ظاهرة بعنوانها وسطرها.
    expect(find.text('الحساب'), findsWidgets);
    expect(find.byKey(const Key('tx-account-empty')), findsOneWidget);
    expect(find.text('مفيش حسابات مضافة لسه'), findsOneWidget);
    // ومفيش خيارات حساب لما مفيش حسابات.
    expect(find.byKey(const Key('tx-account-all')), findsNothing);
    expect(find.byKey(const Key('tx-account-unlinked')), findsNothing);
  });

  testWidgets('الرئيسية: مجموعة الحساب في شيت التصفية فيها سطر وزرار إضافة',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.reset);

    final db = app.DatabaseService.instance;
    await tester.runAsync(() async {
      await db.clearAllForTesting();
      await _insertTx(db, title: 'UBER EGYPT', at: DateTime(2026, 12, 14, 18));
    });

    await tester.pumpWidget(const app.SmartBankTrackerApp());
    await _settle(tester, frames: 8);

    // زرار التصفية تحت «أحدث المعاملات»؛ بننزل له زي ما المستخدم بيعمل.
    final Finder homeList = find.byType(ListView).first;
    for (var i = 0; i < 4; i++) {
      await tester.drag(homeList, const Offset(0, -260));
      await tester.pump(const Duration(milliseconds: 200));
      if (find.byKey(const Key('tx-filter-button')).evaluate().isNotEmpty) {
        break;
      }
    }
    final Finder filter = find.byKey(const Key('tx-filter-button'));
    await tester.ensureVisible(filter);
    await tester.pump(const Duration(milliseconds: 200));
    await tester.tap(filter);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    // العنوان ظاهر، والسطر بيقول مفيش حسابات، وجنبه طريق يضيف واحد.
    expect(find.text('الحساب'), findsOneWidget);
    expect(find.byKey(const Key('tx-account-empty')), findsOneWidget);
    expect(find.text('مفيش حسابات مضافة لسه'), findsOneWidget);
    expect(find.byKey(const Key('tx-account-add')), findsOneWidget);
    // ومفيش شيبس حساب لما مفيش حسابات.
    expect(find.byKey(const Key('tx-account-all')), findsNothing);
    expect(find.byKey(const Key('tx-account-unlinked')), findsNothing);

    // الزرار بيفتح شيت إضافة الحساب اللي في الرئيسية.
    await tester.tap(find.byKey(const Key('tx-account-add')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    // عنوان الشيت + الزرار اللي جواه، الاتنين بنفس النص.
    expect(find.text('إضافة حساب أو بطاقة بنكية'), findsWidgets);
  });
}
