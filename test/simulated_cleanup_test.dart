// معاملات المحاكاة: الصفوف اللي زرعها الاختبار في السجل الحقيقي بتتشال كلها،
// وأثرها على الرصيد بيترجع، والرسايل الحقيقية مابتتلمسش.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/main.dart' as app;
import 'package:smart_bank_tracker_egypt/simulated_transactions_page.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'db_isolation.dart';

Future<int> _insertTx(
  Database db, {
  required String title,
  required String type,
  required double amount,
  int? accountId,
  required bool simulated,
  required String key,
}) async {
  final int id = await db.insert('transactions', <String, Object?>{
    'account_id': accountId,
    'title': title,
    'type': type,
    'amount': amount,
    'category': 'مصاريف عامة',
    'raw_sms': 'نص $key',
    'source_sender': 'nbe',
    'received_at': '2026-12-10T22:00:00.000',
    'dedupe_key': simulated ? 'simulator|$key' : key,
    'created_at': '2026-12-10T22:00:00.000',
  });
  if (simulated) {
    await db.insert('simulator_transactions', <String, Object?>{
      'transaction_id': id,
      'ever_linked': accountId == null ? 0 : 1,
    });
  }
  return id;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(isolateTestDatabases);
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  test('بتحذف المحاكاة بس وترجّع الرصيد', () async {
    final app.DatabaseService db = app.DatabaseService.instance;
    await db.clearAllForTesting();
    await db.addAccount(
        bankName: 'البنك الأهلي المصري - NBE',
        accountType: 'debit_card',
        last4: '4512',
        initialBalance: 1000);
    final int accountId = (await db.getAccounts()).single['id'] as int;
    final Database raw = await db.database;
    await _insertTx(raw,
        title: 'UBER EGYPT',
        type: 'debit',
        amount: 120,
        accountId: accountId,
        simulated: true,
        key: 'a');
    await _insertTx(raw,
        title: 'ZARA EGYPT',
        type: 'debit',
        amount: 50,
        simulated: true,
        key: 'b');
    // رسالة حقيقية: مالهاش صف في جدول المحاكاة.
    await _insertTx(raw,
        title: 'CARREFOUR', type: 'debit', amount: 300, simulated: false, key: 'real');
    // الرصيد بعد ما الـ120 اللي على الحساب اتخصمت. الـ50 التانية من غير حساب،
    // فمالمستش أي رصيد.
    await raw.update('accounts', <String, Object?>{'balance': 880.0},
        where: 'id = ?', whereArgs: <Object?>[accountId]);

    final SimulatedCleanupReview review =
        await db.reviewSimulatedTransactions();
    expect(review.total, 2);
    expect(review.accountsMoved, 1);
    expect(review.rows.map((SimulatedRow r) => r.title).toList(),
        <String>['UBER EGYPT', 'ZARA EGYPT']);
    expect(review.rows.first.accountLabel, contains('4512'));

    expect(await db.applySimulatedTransactionsCleanup(review), 2);

    final List<Map<String, dynamic>> left = await db.getTransactions();
    expect(left.length, 1, reason: 'الرسالة الحقيقية بس اللي تفضل');
    expect(left.single['title'], 'CARREFOUR');
    // 880 + 120: أثر الصف اللي على الحساب اتشال.
    expect((await db.getAccounts()).single['balance'], 1000);
    // مفيش صفوف محاكاة فاضلة.
    expect((await db.reviewSimulatedTransactions()).total, 0);
  });

  test('قايمة اتغيّرت بين المراجعة والتنفيذ: مفيش حذف', () async {
    final app.DatabaseService db = app.DatabaseService.instance;
    await db.clearAllForTesting();
    final Database raw = await db.database;
    await _insertTx(raw,
        title: 'UBER EGYPT',
        type: 'debit',
        amount: 120,
        simulated: true,
        key: 'a');
    final SimulatedCleanupReview review =
        await db.reviewSimulatedTransactions();
    await _insertTx(raw,
        title: 'ZARA EGYPT',
        type: 'debit',
        amount: 50,
        simulated: true,
        key: 'c');

    expect(await db.applySimulatedTransactionsCleanup(review), isNull);
    expect((await db.reviewSimulatedTransactions()).total, 2);
  });

  testWidgets('الصفحة بتوري العدد وتأكد قبل الحذف', (WidgetTester tester) async {
    var deleted = 0;
    const SimulatedCleanupReview review = SimulatedCleanupReview(
      rows: <SimulatedRow>[
        SimulatedRow(
            id: 1,
            title: 'UBER EGYPT',
            type: 'debit',
            amount: 120,
            accountLabel: 'البنك الأهلي المصري • 4512',
            accountId: 1),
        SimulatedRow(
            id: 2,
            title: 'ZARA EGYPT',
            type: 'debit',
            amount: 50,
            accountLabel: ''),
      ],
    );
    await tester.pumpWidget(MaterialApp(
      home: SimulatedTransactionsPage(
        review: review,
        onDelete: () async {
          deleted = 2;
          return 2;
        },
      ),
    ));
    expect(find.byKey(const Key('simulated-count')), findsOneWidget);
    expect(find.text('2 صف'), findsWidgets);
    expect(find.textContaining('1 حساب'), findsOneWidget);

    await tester.tap(find.byKey(const Key('simulated-delete-all')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('simulated-cleanup-dialog')), findsOneWidget);
    await tester.tap(find.byKey(const Key('simulated-cleanup-confirm')));
    await tester.pumpAndSettle();
    expect(deleted, 2);
    expect(find.byKey(const Key('simulated-cleanup-result')), findsOneWidget);
    await tester.pump(const Duration(seconds: 5));
  });
}
