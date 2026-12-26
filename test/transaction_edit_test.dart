// تعديل معاملة من ورقة التفاصيل: النوع والحساب واسم المتجر والتصنيف لازم
// يتكتبوا في قاعدة البيانات، والحساب بيتغيّر كمان لما المحلل ملقاش آخر 4 أرقام.
import 'package:flutter/foundation.dart';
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

  Future<Map<String, dynamic>> firstTx() async {
    final List<Map<String, dynamic>> rows = await db.getTransactions();
    return rows.first;
  }

  test(
    'type change persists and a transfer stops counting as an expense',
    () async {
      await db.addAccount(
        bankName: 'CIB',
        accountType: 'credit_card',
        last4: '6520',
        initialBalance: 50000,
      );
      await db.processIncomingSms(
        'CIB',
        'Your Credit Card ending with 6520 was used for EGP 1,240.50 at CARREFOUR EGYPT on 10-DEC-2026 18:20. Available credit limit is EGP 48,759.50.',
      );

      final Map<String, dynamic> tx = await firstTx();
      expect(tx['type'], 'debit');
      debugPrint('TX_TITLE >>> ${tx['title']}');
      debugPrint('TX_CATEGORY >>> ${tx['category']}');

      await db.updateTransactionFields(tx['id'] as int, type: 'transfer');
      final Map<String, dynamic> after = await firstTx();
      expect(after['type'], 'transfer');

      // التحويل مش مصروف ولا دخل.
      await db.updateTransactionFields(tx['id'] as int, type: 'credit');
      expect((await firstTx())['type'], 'credit');
      await db.updateTransactionFields(tx['id'] as int, type: 'debit');
      expect((await firstTx())['type'], 'debit');
    },
  );

  test('a transaction the parser could not attach gets an account', () async {
    await db.addAccount(
      bankName: 'NBE',
      accountType: 'debit_card',
      last4: '4512',
      initialBalance: 20000,
    );
    // رسالة من غير آخر 4 أرقام: الحساب بيفضل null.
    await db.processIncomingSms(
      'BANK',
      'تم خصم مبلغ 300.00 جم مقابل عملية شراء بتاريخ 10/12/2026. رصيدك المتاح 9,700.00 جم.',
    );

    final Map<String, dynamic> tx = await firstTx();
    expect(tx['account_id'], isNull);

    final List<Map<String, dynamic>> accounts = await db.getAccounts();
    final int accountId = accounts.first['id'] as int;
    await db.updateTransactionFields(tx['id'] as int, accountId: accountId);
    expect((await firstTx())['account_id'], accountId);

    // والفصل كمان بيشتغل.
    await db.updateTransactionFields(tx['id'] as int, clearAccount: true);
    expect((await firstTx())['account_id'], isNull);
  });

  test(
    'merchant and category edits stick, and empty input changes nothing',
    () async {
      await db.addAccount(
        bankName: 'CIB',
        accountType: 'credit_card',
        last4: '6520',
        initialBalance: 50000,
      );
      await db.processIncomingSms(
        'CIB',
        'Your Credit Card ending with 6520 was used for EGP 240.00 at NOON.COM on 10-DEC-2026 12:00. Available credit limit is EGP 49,760.00.',
      );

      final Map<String, dynamic> tx = await firstTx();
      await db.updateTransactionFields(
        tx['id'] as int,
        title: 'نون — طلب ديسمبر',
        category: 'shopping',
      );
      final Map<String, dynamic> after = await firstTx();
      expect(after['title'], 'نون — طلب ديسمبر');
      expect(after['category'], 'shopping');

      // نص فاضي مش بيمسح الاسم المحفوظ.
      await db.updateTransactionFields(tx['id'] as int, title: '   ');
      expect((await firstTx())['title'], 'نون — طلب ديسمبر');
    },
  );

  test('editing one transaction leaves the others alone', () async {
    await db.addAccount(
      bankName: 'CIB',
      accountType: 'credit_card',
      last4: '6520',
      initialBalance: 50000,
    );
    await db.processIncomingSms(
      'CIB',
      'Your Credit Card ending with 6520 was used for EGP 100.00 at A on 10-DEC-2026 10:00. Available credit limit is EGP 49,900.00.',
    );
    await db.processIncomingSms(
      'CIB',
      'Your Credit Card ending with 6520 was used for EGP 200.00 at B on 10-DEC-2026 11:00. Available credit limit is EGP 49,700.00.',
    );

    final List<Map<String, dynamic>> rows = await db.getTransactions();
    expect(rows.length, 2);
    final Map<String, dynamic> target = rows[0];
    final Map<String, dynamic> other = rows[1];
    final Object? otherTitle = other['title'];

    await db.updateTransactionFields(
      target['id'] as int,
      title: 'اتعدّلت',
      type: 'transfer',
    );
    final List<Map<String, dynamic>> after = await db.getTransactions();
    final Map<String, dynamic> untouched = after.firstWhere(
      (Map<String, dynamic> r) => r['id'] == other['id'],
    );
    expect(untouched['title'], otherTitle);
    expect(untouched['type'], 'debit');
    expect(
      after.firstWhere((r) => r['id'] == target['id'])['title'],
      'اتعدّلت',
    );
  });
}
