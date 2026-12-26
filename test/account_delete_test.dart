// حذف حساب بيمسح الحساب هو بس: رسايله بتفضل محفوظة ومن غير حساب، ورسايل
// حساب تاني ماتتلمسش. الاختبار بيشتغل على قاعدة SQLite في الذاكرة عبر FFI.
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/main.dart' as app;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'db_isolation.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(isolateTestDatabases);
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  final db = app.DatabaseService.instance;

  setUp(() async {
    await db.clearAllForTesting();
  });

  test('deleteAccountCascade removes the account and only its links', () async {
    await db.addAccount(
      bankName: 'CIB',
      accountType: 'credit_card',
      last4: '6520',
      initialBalance: 50000,
    );
    await db.addAccount(
      bankName: 'NBE',
      accountType: 'debit_card',
      last4: '4512',
      initialBalance: 20000,
    );

    expect(
      await db.processIncomingSms(
        'CIB',
        'Your Credit Card ending with 6520 was used for EGP 1,240.50 at CARREFOUR EGYPT on 10-DEC-2026 18:20. Available credit limit is EGP 48,759.50.',
      ),
      isTrue,
    );
    expect(
      await db.processIncomingSms(
        'NBE',
        'تم خصم مبلغ 2,500.00 جم من حسابك رقم ***4512 بتاريخ 10/12/2026 الساعة 14:30 سحب نقدي من ماكينة ATM فرع الهرم. رصيدك المتاح هو 18,450.00 جم.',
      ),
      isTrue,
    );

    final accounts = await db.getAccounts();
    expect(accounts.length, 2);
    final cib = accounts.firstWhere((a) => a['last4'] == '6520');
    final nbe = accounts.firstWhere((a) => a['last4'] == '4512');

    // المعاملتين اتربطوا بحسابهم الصح قبل الحذف.
    expect(await db.countTransactionsForAccount(cib['id'] as int), 1);
    expect(await db.countTransactionsForAccount(nbe['id'] as int), 1);

    final deleted = await db.deleteAccountCascade(cib['id'] as int);
    expect(deleted, 1, reason: 'لازم يرجّع عدد المعاملات اللي اتفصلت');

    final remainingAccounts = await db.getAccounts();
    expect(remainingAccounts.length, 1);
    expect(remainingAccounts.single['last4'], '4512');

    final remainingTxs = await db.getTransactions();
    expect(
      remainingTxs.length,
      2,
      reason: 'رسالة الحساب المحذوف بتفضل محفوظة، مش بتتمسح معاه',
    );
    final orphan = remainingTxs.firstWhere(
      (t) => (t['raw_sms'] as String).contains('6520'),
    );
    expect(
      orphan['account_id'],
      isNull,
      reason: 'بتفصل عن الحساب وبتبقى «من غير حساب»',
    );
    final kept = remainingTxs.firstWhere(
      (t) => (t['raw_sms'] as String).contains('4512'),
    );
    expect(kept['account_id'], nbe['id']);
    expect(await db.countTransactionsForAccount(cib['id'] as int), 0);
    expect(await db.countTransactionsForAccount(nbe['id'] as int), 1);
  });

  test('deleting an account with no transactions reports zero', () async {
    await db.addAccount(
      bankName: 'QNB',
      accountType: 'debit_card',
      last4: '3321',
      initialBalance: 1000,
    );
    final accounts = await db.getAccounts();
    final qnb = accounts.single;

    expect(await db.countTransactionsForAccount(qnb['id'] as int), 0);
    expect(await db.deleteAccountCascade(qnb['id'] as int), 0);
    expect(await db.getAccounts(), isEmpty);
  });
}
