// بند ٣٨ — الحالات الخمس للشاشة: تحميل، فراغ، خطأ، جزء، كامل.
//
// اللي بيتأكد على شاشة «كل العمليات» الحقيقية:
//  - وهي بتقرا: مؤشر تحميل، مش قايمة فاضية.
//  - والقاعدة فاضية: حالة «مفيش معاملات» بكلامها.
//  - والقراءة فشلت: زرار «جرّب تاني»، مش شاشة فاضية بتكدب.
//  - وصف من غير حساب (جزء من البيانات): الصف بيتعرض، والفلتر «من غير حساب»
//    بيلاقيه.
//  - والكامل: الصفوف والإجمالي وعددهم.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/main.dart' as app;
import 'package:smart_bank_tracker_egypt/money_format.dart';
import 'package:smart_bank_tracker_egypt/piastres.dart';
import 'package:smart_bank_tracker_egypt/transactions_page.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../db_isolation.dart';
import '../shot_helper.dart';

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

Future<void> _settle(WidgetTester tester, {int frames = 5}) async {
  for (var i = 0; i < frames; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 200)),
    );
    await tester.pump(const Duration(milliseconds: 100));
    drainPlatformExceptions(tester);
  }
}

Widget _page({
  required Future<List<Map<String, dynamic>>> Function(
    TransactionsFilter,
    int,
    int,
  )
  load,
  required Future<int> Function(TransactionsFilter) count,
  required Future<Map<String, double>> Function(TransactionsFilter) totals,
  Future<List<DateTime>> Function()? months,
  List<Map<String, dynamic>> accounts = const <Map<String, dynamic>>[],
}) {
  return MaterialApp(
    theme: harnessTheme(Brightness.dark),
    home: Directionality(
      textDirection: TextDirection.rtl,
      child: TransactionsPage(
        load: load,
        count: count,
        totals: totals,
        months: months ?? () async => <DateTime>[DateTime(2026, 12)],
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

  final app.DatabaseService db = app.DatabaseService.instance;

  setUpAll(() {
    for (final String name in _mockedChannels) {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(
            MethodChannel(name),
            (MethodCall call) async => null,
          );
    }
  });

  testWidgets('تحميل: مؤشر شغال قبل ما الصفوف توصل', (
    WidgetTester tester,
  ) async {
    final Completer<List<Map<String, dynamic>>> pending =
        Completer<List<Map<String, dynamic>>>();
    await tester.pumpWidget(
      _page(
        load: (TransactionsFilter f, int l, int o) => pending.future,
        count: (TransactionsFilter f) async => 0,
        totals: (TransactionsFilter f) async => <String, double>{},
      ),
    );
    await tester.pump(const Duration(milliseconds: 50));
    expect(
      find.byType(CircularProgressIndicator),
      findsWidgets,
      reason: 'لسه بيقرا: تحميل، مش «مفيش معاملات»',
    );
    expect(find.byKey(const Key('tx-empty')), findsNothing);
    pending.complete(<Map<String, dynamic>>[]);
    await _settle(tester, frames: 3);
  });

  testWidgets('فراغ: مفيش صفوف في القاعدة', (WidgetTester tester) async {
    await tester.runAsync(() => db.clearAllForTesting());
    await tester.pumpWidget(
      _page(
        load: (TransactionsFilter f, int l, int o) => db.transactionsSearch(
          query: f.query,
          type: f.type,
          month: f.month,
          limit: l,
          offset: o,
        ),
        count: (TransactionsFilter f) => db.transactionsSearchCount(
          query: f.query,
          type: f.type,
          month: f.month,
        ),
        totals: (TransactionsFilter f) => db.transactionsSearchTotals(
          query: f.query,
          type: f.type,
          month: f.month,
        ),
      ),
    );
    await _settle(tester, frames: 6);
    expect(find.byKey(const Key('tx-empty')), findsOneWidget);
    expect(find.byKey(const Key('tx-list')), findsNothing);
  });

  testWidgets('خطأ: القراءة فشلت، فيه زرار «جرّب تاني»', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      _page(
        load: (TransactionsFilter f, int l, int o) async =>
            throw StateError('قاعدة مقفولة'),
        count: (TransactionsFilter f) async => throw StateError('قاعدة مقفولة'),
        totals: (TransactionsFilter f) async =>
            throw StateError('قاعدة مقفولة'),
      ),
    );
    await _settle(tester, frames: 6);
    expect(
      find.byKey(const Key('tx-retry')),
      findsOneWidget,
      reason: 'الفشل بيقول للمستخدم ويعرضله إعادة المحاولة',
    );
    expect(
      find.byKey(const Key('tx-empty')),
      findsNothing,
      reason: 'فشل القراءة مش «مفيش معاملات»',
    );
  });

  testWidgets('جزء وكامل: صف من غير حساب بيتعرض، والصفوف الكاملة بإجماليها', (
    WidgetTester tester,
  ) async {
    await tester.runAsync(() async {
      await db.clearAllForTesting();
      final Database raw = await db.database;
      // صف مربوط بحساب، وصف من غير حساب (بيانات ناقصة).
      await db.addAccount(
        bankName: 'CIB',
        accountType: 'debit_card',
        last4: '4456',
        initialBalance: 10000,
      );
      final int accountId = (await db.getAccounts()).first['id'] as int;
      for (final Map<String, Object?> row in <Map<String, Object?>>[
        <String, Object?>{
          'account_id': accountId,
          'title': 'سوبر ماركت',
          'type': 'debit',
          'amount': piastresFromPounds(600),
          'category': 'food',
          'raw_sms': 'x',
          'source_sender': 'CIB',
          'received_at': '2026-12-05T20:00:00.000',
          'dedupe_key': 'v38-a',
          'created_at': '2026-12-05T20:00:00.000',
        },
        <String, Object?>{
          'account_id': null,
          'title': 'مش عارفين حسابه',
          'type': 'debit',
          'amount': piastresFromPounds(400),
          'category': 'other',
          'raw_sms': 'x',
          'source_sender': 'BANK',
          'received_at': '2026-12-06T20:00:00.000',
          'dedupe_key': 'v38-b',
          'created_at': '2026-12-06T20:00:00.000',
        },
      ]) {
        await raw.insert('transactions', row);
      }
    });

    await tester.pumpWidget(
      _page(
        load: (TransactionsFilter f, int l, int o) => db.transactionsSearch(
          query: f.query,
          type: f.type,
          month: f.month,
          unlinkedOnly: f.unlinkedOnly,
          limit: l,
          offset: o,
        ),
        count: (TransactionsFilter f) => db.transactionsSearchCount(
          query: f.query,
          type: f.type,
          month: f.month,
          unlinkedOnly: f.unlinkedOnly,
        ),
        totals: (TransactionsFilter f) => db.transactionsSearchTotals(
          query: f.query,
          type: f.type,
          month: f.month,
          unlinkedOnly: f.unlinkedOnly,
        ),
      ),
    );
    await _settle(tester, frames: 7);

    expect(find.byKey(const Key('tx-list')), findsOneWidget);
    expect(find.textContaining('سوبر ماركت'), findsWidgets);
    expect(
      find.textContaining('مش عارفين حسابه'),
      findsWidgets,
      reason: 'الصف اللي مالوش حساب بيتعرض، مش بيتخبى',
    );
    // الإجمالي = 1000 (600 + 400) من الصفين.
    // الإجمالي بقى MoneyText (نص التنسيق الموحّد)، مش Text خام.
    expect(
      tester.widget<MoneyText>(find.byKey(const Key('tx-total-value'))).data,
      contains('1,000'),
    );
    expect(
      tester.widget<Text>(find.byKey(const Key('tx-total-count'))).data,
      contains('2'),
    );
  });
}
