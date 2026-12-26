// رسالة بتطابق أكتر من حساب: المستخدم بيختار، والمبلغ بيتطبّق على كل حساب
// اختاره — بما فيهم اتنين.
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/main.dart';
import 'package:smart_bank_tracker_egypt/review_queue.dart';
import 'package:smart_bank_tracker_egypt/sms_inbox.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'db_isolation.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;
  setUpAll(isolateTestDatabases);

  Future<int> seedReviewMessage(
    DatabaseService db,
    String body, {
    String reference = '1',
  }) async {
    final int added = await db.quarantineRejectedMessages(<InboxSms>[
      InboxSms(
        sender: 'CIB',
        body: '$body المرجع $reference',
        receivedAt: '2026-12-10T18:20:00.000',
        parts: 1,
        source: 'sms_receiver',
      ),
    ]);
    expect(added, 1);
    final List<Map<String, Object?>> rows = await (await db.database).query(
      'sms_review_queue',
      orderBy: 'id',
    );
    return rows.last['id'] as int;
  }

  test('رسالة على حسابين: صف لكل حساب، والرصيد بيتحرك في الاتنين', () async {
    final db = DatabaseService.instance;
    await db.clearAllForTesting();
    await db.addAccount(
      bankName: 'CIB',
      accountType: 'credit_card',
      last4: '6520',
      initialBalance: 1000,
    );
    await db.addAccount(
      bankName: 'CIB',
      accountType: 'credit_card',
      last4: '4411',
      initialBalance: 2000,
    );
    final List<Map<String, dynamic>> accounts = await db.getAccounts();
    final int first = accounts[0]['id'] as int;
    final int second = accounts[1]['id'] as int;
    final int reviewId = await seedReviewMessage(
      db,
      'تم خصم 250.00 جم من بطاقتك رقم 6520 عند CARREFOUR يوم 10/12/2026.',
      reference: 'first',
    );

    final List<int> created = await db
        .createTransactionFromReviewMessageOnAccounts(
          reviewId: reviewId,
          accountIds: <int>[first, second],
          title: 'CARREFOUR',
          type: 'debit',
          amount: 250,
          category: 'other',
          date: DateTime(2026, 12, 10),
        );

    expect(created, hasLength(2));
    final List<Map<String, dynamic>> after = await db.getAccounts();
    // المبلغ بيتطبّق على كل حساب اختاره، زي ما هو قرر.
    expect((after[0]['balance'] as num).toDouble(), 750);
    expect((after[1]['balance'] as num).toDouble(), 1750);
    expect(await db.getTransactions(), hasLength(2));
    // الرسالة بتتقفل مرة واحدة، ومابتتسجلش تاني.
    final List<ReviewMessage> pending = await db.pendingReviewMessages();
    expect(pending.where((ReviewMessage m) => m.id == reviewId), isEmpty);
    await expectLater(
      db.createTransactionFromReviewMessageOnAccounts(
        reviewId: reviewId,
        accountIds: <int>[first],
        title: 'CARREFOUR',
        type: 'debit',
        amount: 250,
        category: 'other',
        date: DateTime(2026, 12, 10),
      ),
      throwsA(isA<StateError>()),
    );
  });

  test('حساب واحد من الاتنين: صف واحد بس والرصيد التاني مايتلمسش', () async {
    final db = DatabaseService.instance;
    await db.clearAllForTesting();
    await db.addAccount(
      bankName: 'CIB',
      accountType: 'credit_card',
      last4: '6520',
      initialBalance: 1000,
    );
    await db.addAccount(
      bankName: 'CIB',
      accountType: 'credit_card',
      last4: '4411',
      initialBalance: 2000,
    );
    final List<Map<String, dynamic>> accounts = await db.getAccounts();
    final int reviewId = await seedReviewMessage(
      db,
      'تم خصم 250.00 جم من بطاقتك رقم 6520 عند CARREFOUR يوم 10/12/2026.',
      reference: 'second',
    );

    await db.createTransactionFromReviewMessageOnAccounts(
      reviewId: reviewId,
      accountIds: <int>[accounts[0]['id'] as int],
      title: 'CARREFOUR',
      type: 'debit',
      amount: 250,
      category: 'other',
      date: DateTime(2026, 12, 10),
    );
    final List<Map<String, dynamic>> after = await db.getAccounts();
    expect((after[0]['balance'] as num).toDouble(), 750);
    expect((after[1]['balance'] as num).toDouble(), 2000);
  });
}
