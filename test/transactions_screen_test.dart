// شاشة «كل العمليات»: البحث والفلاتر والإجمالي والتحميل.
//
// اللي بيتحاسب هنا حاجات الشاشة بتوعد بيها:
// - البحث بيدوّر في المتجر والفئة والمبلغ، في القاعدة كلها مش في الصفحة.
// - الإجمالي اللي فوق هو إجمالي اللي الفلتر بيطابقه، وما بيتغيّرش لما
//   المستخدم ينزل صفحة تانية.
// - «حمّل معاملات أقدم» بتجيب اللي بعده، وآخر القايمة ما بتقولش إن فيه
//   صفحات وهي مفيش.
import 'package:smart_bank_tracker_egypt/money_storage.dart';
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
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 300)),
    );
    await tester.pump(const Duration(milliseconds: 150));
    _drain(tester);
  }
}

/// صف حقيقي الشكل في القاعدة: نفس الأعمدة اللي المحلّل بيكتبها، عشان الشاشة
/// تتجرّب على نفس الشكل اللي بتشوفه في التطبيق.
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
    'dedupe_key': 'tx-$title-${at.toIso8601String()}',
    'created_at': at.toIso8601String(),
  });
}

Widget _harness(
  app.DatabaseService db, {
  List<Map<String, dynamic>> accounts = const <Map<String, dynamic>>[],
}) {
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
          unlinkedOnly: filter.unlinkedOnly,
        ),
        totals: (TransactionsFilter filter) => db.transactionsSearchTotals(
          query: filter.query,
          type: filter.type,
          month: filter.month,
          billsOnly: filter.billsOnly,
          unlinkedOnly: filter.unlinkedOnly,
        ),
        months: () => db.transactionMonths(),
        accounts: accounts,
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
            MethodChannel(name),
            (MethodCall call) async => null,
          );
    }
  });

  group('البحث في القاعدة', () {
    late app.DatabaseService db;
    late int cib;

    setUp(() async {
      db = app.DatabaseService.instance;
      await db.clearAllForTesting();
      await db.addAccount(
        bankName: 'البنك التجاري الدولي - CIB',
        accountType: 'debit_card',
        last4: '5207',
        initialBalance: 40000,
      );
      cib =
          ((await db.getAccounts()).firstWhere(
                (Map<String, dynamic> a) => a['last4'] == '5207',
              )['id'])
              as int;
      final DateTime at = DateTime(2026, 12, 14, 18, 20);
      await _insertTx(
        db,
        title: 'CARREFOUR EGYPT',
        type: 'debit',
        amount: 1240.50,
        category: 'food',
        at: at,
        accountId: cib,
      );
      await _insertTx(
        db,
        title: 'TALABAT EGYPT',
        type: 'debit',
        amount: 350,
        category: 'restaurants',
        at: at.add(const Duration(hours: 1)),
        accountId: cib,
      );
      await _insertTx(
        db,
        title: 'راتب الشركة',
        type: 'credit',
        amount: 15000,
        category: 'salary',
        at: at.add(const Duration(hours: 2)),
        accountId: cib,
      );
    });

    test('بالاسم في المتجر', () async {
      final List<Map<String, dynamic>> rows = await db.transactionsSearch(
        query: 'talabat',
      );
      expect(rows.length, 1);
      expect(rows.single['title'], 'TALABAT EGYPT');
    });

    test('باسم الفئة العربي', () async {
      final List<Map<String, dynamic>> rows = await db.transactionsSearch(
        query: 'أكل',
      );
      expect(rows.length, 1);
      expect(rows.single['title'], 'CARREFOUR EGYPT');
    });

    test('بالمبلغ، بالفاصلة ومن غيرها', () async {
      expect((await db.transactionsSearch(query: '1,240.50')).length, 1);
      expect((await db.transactionsSearch(query: '1240.5')).length, 1);
      expect((await db.transactionsSearch(query: '350')).length, 1);
    });

    test('فلتر النوع بيفصل الدخل عن المصروف', () async {
      expect(
        (await db.transactionsSearch(type: 'credit')).single['title'],
        'راتب الشركة',
      );
      expect((await db.transactionsSearch(type: 'debit')).length, 2);
    });

    test('البحث بيغطي المخزّن كله مش الصفحة الأولى', () async {
      // ٦٠ صف أحدث منه، فالصف القديم بيقع بعد أول صفحة (٥٠).
      for (var i = 0; i < 60; i++) {
        await _insertTx(
          db,
          title: 'حديث $i',
          type: 'debit',
          amount: 5,
          category: 'other',
          at: DateTime(2026, 12, 1).add(Duration(minutes: i)),
        );
      }
      await _insertTx(
        db,
        title: 'متجر قديم جداً',
        type: 'debit',
        amount: 7,
        category: 'other',
        at: DateTime(2024, 1, 5, 12),
      );
      final List<Map<String, dynamic>> page = await db.transactionsSearch(
        limit: 50,
        offset: 0,
      );
      expect(
        page.any((Map<String, dynamic> r) => r['title'] == 'متجر قديم جداً'),
        isFalse,
        reason: 'الصف القديم المفروض يكون بعد الصفحة الأولى',
      );
      final List<Map<String, dynamic>> found = await db.transactionsSearch(
        query: 'متجر قديم',
        limit: 50,
        offset: 0,
      );
      expect(found.length, 1);
    });

    test('الإجمالي بيتحسب على كل المطابق مش على الصفحة', () async {
      for (var i = 0; i < 60; i++) {
        await _insertTx(
          db,
          title: 'متجر $i',
          type: 'debit',
          amount: 10,
          category: 'other',
          at: DateTime(2026, 11, 1).add(Duration(hours: i)),
        );
      }
      final Map<String, double> totals = await db.transactionsSearchTotals();
      // ١٢٤٠.٥٠ + ٣٥٠ + ٦٠ صف × ١٠
      expect(totals['debit'], closeTo(1240.5 + 350 + 600, 0.001));
      expect(totals['credit'], closeTo(15000, 0.001));
      // الصفحة الأولى ٥٠ صف بس، والإجمالي زي ما هو.
      expect((await db.transactionsSearch(limit: 50, offset: 0)).length, 50);
    });
  });

  group('الشاشة', () {
    late app.DatabaseService db;

    setUp(() async {
      db = app.DatabaseService.instance;
      await db.clearAllForTesting();
    });

    testWidgets('الكتابة في البحث بتقصّر القايمة والإجمالي معاها', (
      WidgetTester tester,
    ) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 2.625;
      addTearDown(tester.view.reset);

      await tester.runAsync(() async {
        await db.addAccount(
          bankName: 'البنك التجاري الدولي - CIB',
          accountType: 'debit_card',
          last4: '5207',
          initialBalance: 40000,
        );
        final int cib =
            ((await db.getAccounts()).firstWhere(
                  (Map<String, dynamic> a) => a['last4'] == '5207',
                )['id'])
                as int;
        await _insertTx(
          db,
          title: 'CARREFOUR EGYPT',
          type: 'debit',
          amount: 1240.50,
          category: 'food',
          at: DateTime(2026, 12, 14, 18, 20),
          accountId: cib,
        );
        await _insertTx(
          db,
          title: 'TALABAT EGYPT',
          type: 'debit',
          amount: 350,
          category: 'restaurants',
          at: DateTime(2026, 12, 14, 21, 5),
          accountId: cib,
        );
      });

      await tester.pumpWidget(_harness(db));
      await _settle(tester);

      expect(find.text('CARREFOUR EGYPT'), findsOneWidget);
      expect(find.text('TALABAT EGYPT'), findsOneWidget);

      await tester.enterText(
        find.byKey(const Key('tx-search-field')),
        'talabat',
      );
      await _settle(tester, frames: 4);

      expect(find.text('CARREFOUR EGYPT'), findsNothing);
      expect(find.text('TALABAT EGYPT'), findsOneWidget);
      // الإجمالي بقى إجمالي المطابق بس.
      expect(find.text('350.00 ج.م'), findsOneWidget);
      expect(find.text('1 معاملة'), findsOneWidget);
    });

    testWidgets('فلتر النوع بيفصل الدخل', (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 2.625;
      addTearDown(tester.view.reset);

      await tester.runAsync(() async {
        await _insertTx(
          db,
          title: 'CARREFOUR EGYPT',
          type: 'debit',
          amount: 1240.50,
          category: 'food',
          at: DateTime(2026, 12, 14, 18, 20),
        );
        await _insertTx(
          db,
          title: 'راتب الشركة',
          type: 'credit',
          amount: 15000,
          category: 'salary',
          at: DateTime(2026, 12, 14, 20),
        );
      });

      await tester.pumpWidget(_harness(db));
      await _settle(tester);

      await tester.tap(find.text('دخل'));
      await _settle(tester, frames: 4);

      expect(find.text('راتب الشركة'), findsOneWidget);
      expect(find.text('CARREFOUR EGYPT'), findsNothing);
      expect(find.text('إجمالي الدخل'), findsOneWidget);
      expect(find.text('15,000.00 ج.م'), findsOneWidget);
    });

    testWidgets('حمّل معاملات أقدم بتزيد القايمة والإجمالي ما بيتغيّرش', (
      WidgetTester tester,
    ) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 2.625;
      addTearDown(tester.view.reset);

      await tester.runAsync(() async {
        for (var i = 0; i < 120; i++) {
          await _insertTx(
            db,
            title: 'متجر $i',
            type: 'debit',
            amount: 10,
            category: 'other',
            at: DateTime(2026, 12, 1).add(Duration(hours: i)),
          );
        }
      });

      await tester.pumpWidget(_harness(db));
      await _settle(tester);

      expect(find.text('120 معاملة'), findsOneWidget);
      expect(find.text('1,200.00 ج.م'), findsOneWidget);

      // الزرار في آخر القايمة، والقايمة بتبني اللي على الشاشة بس، فبننزل له.
      final Finder list = find.byKey(const Key('tx-list'));
      final Finder more = find.byKey(const Key('tx-load-older'));
      for (var i = 0; i < 40 && more.evaluate().isEmpty; i++) {
        await tester.drag(list, const Offset(0, -900));
        await tester.pump(const Duration(milliseconds: 120));
      }
      await tester.ensureVisible(more);
      await tester.pumpAndSettle();
      expect(more, findsOneWidget);

      await tester.tap(more);
      await _settle(tester, frames: 4);

      // الإجمالي زي ما هو بعد ما الصفحة كبرت، والعدد زي ما هو.
      expect(find.text('120 معاملة'), findsOneWidget);
      expect(find.text('1,200.00 ج.م'), findsOneWidget);
    });

    testWidgets('قايمة قصيرة مالهاش زرار تحميل أقدم', (
      WidgetTester tester,
    ) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 2.625;
      addTearDown(tester.view.reset);

      await tester.runAsync(() async {
        await _insertTx(
          db,
          title: 'CARREFOUR EGYPT',
          type: 'debit',
          amount: 1240.50,
          category: 'food',
          at: DateTime(2026, 12, 14, 18, 20),
        );
      });

      await tester.pumpWidget(_harness(db));
      await _settle(tester);

      expect(find.byKey(const Key('tx-load-older')), findsNothing);
    });

    testWidgets('التجميع بالتاريخ بيعمل عنوان لكل يوم', (
      WidgetTester tester,
    ) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 2.625;
      addTearDown(tester.view.reset);

      await tester.runAsync(() async {
        await _insertTx(
          db,
          title: 'CARREFOUR EGYPT',
          type: 'debit',
          amount: 1240.50,
          category: 'food',
          at: DateTime(2026, 12, 14, 18, 20),
        );
        await _insertTx(
          db,
          title: 'TALABAT EGYPT',
          type: 'debit',
          amount: 350,
          category: 'restaurants',
          at: DateTime(2026, 12, 13, 21, 5),
        );
      });

      await tester.pumpWidget(_harness(db));
      await _settle(tester);

      expect(find.byKey(const Key('tx-day-2026-12-14')), findsOneWidget);
      expect(find.byKey(const Key('tx-day-2026-12-13')), findsOneWidget);
      // ١٤ ديسمبر ٢٠٢٦ يوم إثنين.
      expect(find.text('الإثنين 14 ديسمبر'), findsOneWidget);
    });
  });
}
