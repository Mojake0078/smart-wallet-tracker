// رسالة تحويل داخلة حقيقية على حساب مقنّع: «878XXX86XXX07».
//
// ١٧ ديسمبر ٢٠٢٦: «ليه الرسالة مش بتدخل علي الحساب». السبب كان إن الذيل المقنّع
// كان بيرجع null لما اللي بعد القناع أقل من تلات أرقام، فالحركة كانت بتتسجل من
// غير حساب ورصيد الحساب ما بيتحركش. الاختبار ده بيمشي على مسار الاستيراد نفسه
// اللي التطبيق بيستخدمه (`importSms`)، مش على المحلّل لوحده.
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/main.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'db_isolation.dart';

/// الرسالة زي ما البنك بعتها بالحرف.
const String kCibRemittance =
    'Inward Remittance of EGP 24,667.00 has been credited to your account '
    '878XXX86XXX07 on 1/12/2026';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(isolateTestDatabases);
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  test('التحويل الداخل بينزل على الحساب اللي آخره XX07', () async {
    final DatabaseService db = await DatabaseService.openForTesting();
    await db.addAccount(
      bankName: 'CIB',
      accountType: 'bank_account',
      last4: 'XX07',
      initialBalance: 1000,
      tails: <String>['XX07'],
    );
    final int accountId = (await db.getAccounts()).single['id'] as int;

    final bool saved = await db.processIncomingSms('CIB', kCibRemittance);
    expect(saved, isTrue, reason: 'الرسالة اتقبلت كحركة');

    final Map<String, dynamic> tx = (await db.getTransactions()).single;
    expect(tx['account_id'], accountId,
        reason: 'الحركة على الحساب، مش من غير حساب');
    expect((tx['amount'] as num).toDouble(), 24667.0,
        reason: 'الفاصلة والكسور في «EGP 24,667.00» اتقروا صح');
    expect(tx['type'], 'credit', reason: '«credited» دخل');

    final Map<String, dynamic> account = (await db.getAccounts()).single;
    expect((account['balance'] as num).toDouble(), 25667.0,
        reason: 'الرصيد اتحرك بالمبلغ');

    final List<Map<String, dynamic>> unlinked = await db.transactionsPage(
        unlinkedOnly: true, limit: 10, offset: 0);
    expect(unlinked, isEmpty,
        reason: 'مفيش صف في «معاملات من غير حساب»');
    await db.closeForTesting();
  });

  test('لو الذيل طابق أكتر من حساب، الحركة بتفضل من غير حساب', () async {
    final DatabaseService db = await DatabaseService.openForTesting();
    // حسابين على نفس البنك، وكتابتين الاتنين بيطابقوا «XX07»: القناع بيقف مكان
    // أي خانة، فالرقم ده ما بيحسمش لوحده.
    await db.addAccount(
      bankName: 'CIB',
      accountType: 'bank_account',
      last4: 'XX07',
      initialBalance: 1000,
      tails: <String>['XX07'],
    );
    await db.addAccount(
      bankName: 'CIB',
      accountType: 'bank_account',
      last4: 'X707',
      initialBalance: 2000,
      tails: <String>['X707'],
    );

    await db.processIncomingSms('CIB', kCibRemittance);

    final Map<String, dynamic> tx = (await db.getTransactions()).single;
    expect(tx['account_id'], isNull,
        reason: 'اتنين طابقوا: مفيش تخمين، والحركة بتفضل من غير حساب');

    final List<Map<String, dynamic>> accounts = await db.getAccounts();
    for (final Map<String, dynamic> account in accounts) {
      final double balance = (account['balance'] as num).toDouble();
      expect(balance, account['last4'] == 'XX07' ? 1000 : 2000,
          reason: 'ولا حساب رصيده اتحرك');
    }
    await db.closeForTesting();
  });
}
