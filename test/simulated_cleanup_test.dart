// معاملات المحاكاة: الصفوف اللي زرعها الاختبار في السجل الحقيقي بتتشال كلها،
// أثرها على الرصيد بيرجع، والأربعة المزروعين بيتحذفوا بس لو ماعليهمش أي رسالة
// حقيقية. أي حساب بتاعه — أو واحد من الأربعة عليه رسالة حقيقية — بيفضل زي ما هو.
import 'package:smart_bank_tracker_egypt/money_storage.dart';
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
  final int id = await db.insertPounds('transactions', <String, Object?>{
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

  test('حساب عليه رسالة حقيقية بيفضل، والمحاكاة بتتشال', () async {
    final app.DatabaseService db = app.DatabaseService.instance;
    await db.clearAllForTesting();
    await db.addAccount(
      bankName: 'البنك الأهلي المصري - NBE',
      accountType: 'debit_card',
      last4: '4512',
      initialBalance: 1000,
    );
    final int accountId = (await db.getAccounts()).single['id'] as int;
    final Database raw = await db.database;
    await _insertTx(
      raw,
      title: 'UBER EGYPT',
      type: 'debit',
      amount: 120,
      accountId: accountId,
      simulated: true,
      key: 'a',
    );
    await _insertTx(
      raw,
      title: 'ZARA EGYPT',
      type: 'debit',
      amount: 50,
      simulated: true,
      key: 'b',
    );
    // رسالة حقيقية على نفس الحساب: مالهاش صف في جدول المحاكاة.
    await _insertTx(
      raw,
      title: 'CARREFOUR',
      type: 'debit',
      amount: 300,
      accountId: accountId,
      simulated: false,
      key: 'real',
    );
    // الرصيد بعد الـ120 (محاكاة) والـ300 (حقيقية).
    await raw.updatePounds(
      'accounts',
      <String, Object?>{'balance': 580.0},
      where: 'id = ?',
      whereArgs: <Object?>[accountId],
    );

    final SimulatedCleanupReview review = await db
        .reviewSimulatedTransactions();
    expect(review.total, 2);
    expect(review.accountsMoved, 1);
    // شكله من الأربعة، بس عليه رسالة حقيقية → مش هيتحذف.
    expect(review.removableAccounts, isEmpty);
    expect(review.keptAccounts.length, 1);
    expect(review.keptAccounts.single.reason, contains('1 رسالة حقيقية'));

    final SimulatedCleanupResult? result = await db
        .applySimulatedTransactionsCleanup(review);
    expect(result, isNotNull);
    expect(result!.removedRows, 2);
    expect(result.deletedAccounts, isEmpty);
    expect(result.keptAccounts.single.reason, contains('رسالة حقيقية'));

    final List<Map<String, dynamic>> left = await db.getTransactions();
    expect(left.length, 1, reason: 'الرسالة الحقيقية بس اللي تفضل');
    expect(left.single['title'], 'CARREFOUR');
    // 580 + 120: أثر صف المحاكاة بس اتشال.
    expect((await db.getAccounts()).single['balance'], 700);
    expect((await db.reviewSimulatedTransactions()).total, 0);
  });

  test('حساب مزروع ماعليهوش غير محاكاة بيتحذف، وحسابه هو مابيتلمسش', () async {
    final app.DatabaseService db = app.DatabaseService.instance;
    await db.clearAllForTesting();
    await db.addAccount(
      bankName: 'البنك التجاري الدولي - CIB',
      accountType: 'credit_card',
      last4: '6520',
      initialBalance: 47700,
    );
    await db.addAccount(
      bankName: 'بنك مصر - Banque Misr',
      accountType: 'bank_account',
      last4: '7788',
      initialBalance: 5000,
    );
    final List<Map<String, dynamic>> accounts = await db.getAccounts();
    final int seededId =
        accounts.firstWhere(
              (Map<String, dynamic> a) => a['last4'] == '6520',
            )['id']
            as int;
    final int mineId =
        accounts.firstWhere(
              (Map<String, dynamic> a) => a['last4'] == '7788',
            )['id']
            as int;
    final Database raw = await db.database;
    await _insertTx(
      raw,
      title: 'AMAZON.EG',
      type: 'debit',
      amount: 200,
      accountId: seededId,
      simulated: true,
      key: 'c',
    );
    await _insertTx(
      raw,
      title: 'CARREFOUR',
      type: 'debit',
      amount: 40,
      accountId: mineId,
      simulated: false,
      key: 'real2',
    );

    final SimulatedCleanupReview review = await db
        .reviewSimulatedTransactions();
    expect(review.removableAccounts.length, 1);
    expect(review.removableAccounts.single.id, seededId);

    final SimulatedCleanupResult? result = await db
        .applySimulatedTransactionsCleanup(review);
    expect(result!.removedRows, 1);
    expect(result.deletedAccounts.single.id, seededId);

    final List<Map<String, dynamic>> after = await db.getAccounts();
    expect(after.length, 1, reason: 'الحساب المزروع بس اللي اتحذف');
    expect(after.single['id'], mineId);
    expect((await db.getTransactions()).single['title'], 'CARREFOUR');
  });

  test('قايمة اتغيّرت بين المراجعة والتنفيذ: مفيش حذف', () async {
    final app.DatabaseService db = app.DatabaseService.instance;
    await db.clearAllForTesting();
    final Database raw = await db.database;
    await _insertTx(
      raw,
      title: 'UBER EGYPT',
      type: 'debit',
      amount: 120,
      simulated: true,
      key: 'a',
    );
    final SimulatedCleanupReview review = await db
        .reviewSimulatedTransactions();
    await _insertTx(
      raw,
      title: 'ZARA EGYPT',
      type: 'debit',
      amount: 50,
      simulated: true,
      key: 'c',
    );

    expect(await db.applySimulatedTransactionsCleanup(review), isNull);
    expect((await db.reviewSimulatedTransactions()).total, 2);
  });

  testWidgets('الصفحة بتوري العدد وتأكد قبل الحذف', (
    WidgetTester tester,
  ) async {
    var deleted = 0;
    const SimulatedCleanupReview review = SimulatedCleanupReview(
      rows: <SimulatedRow>[
        SimulatedRow(
          id: 1,
          title: 'UBER EGYPT',
          type: 'debit',
          amount: 120,
          accountLabel: 'البنك الأهلي المصري • 4512',
          accountId: 1,
        ),
        SimulatedRow(
          id: 2,
          title: 'ZARA EGYPT',
          type: 'debit',
          amount: 50,
          accountLabel: '',
        ),
      ],
      seededAccounts: <SeededAccountRow>[
        SeededAccountRow(
          id: 1,
          label: 'البنك الأهلي المصري • 4512',
          removable: false,
          reason: 'عليه 1 رسالة حقيقية — هيفضل زي ما هو',
        ),
      ],
    );
    await tester.pumpWidget(
      MaterialApp(
        home: SimulatedTransactionsPage(
          review: review,
          onDelete: () async {
            deleted = 2;
            return const SimulatedCleanupResult(
              removedRows: 2,
              accounts: <SeededAccountRow>[
                SeededAccountRow(
                  id: 1,
                  label: 'البنك الأهلي المصري • 4512',
                  removable: false,
                  reason: 'عليه 1 رسالة حقيقية — هيفضل زي ما هو',
                ),
              ],
            );
          },
        ),
      ),
    );
    expect(find.byKey(const Key('simulated-count')), findsOneWidget);
    expect(find.text('2 صف'), findsWidgets);
    expect(find.textContaining('1 حساب'), findsOneWidget);

    await tester.tap(find.byKey(const Key('simulated-delete-all')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('simulated-cleanup-dialog')), findsOneWidget);
    expect(find.textContaining('هيفضل زي ما هو'), findsOneWidget);
    await tester.tap(find.byKey(const Key('simulated-cleanup-confirm')));
    await tester.pumpAndSettle();
    expect(deleted, 2);
    expect(find.byKey(const Key('simulated-cleanup-summary')), findsOneWidget);
    await tester.tap(find.byKey(const Key('simulated-cleanup-done')));
    await tester.pumpAndSettle();
  });
}
