// نسخة 1.15.1 (version 1.1.0: حسابات ومعاملات بس، من غير جداول النسخة
// الجديدة) لازم ترجع في 1.16.0. الملف في test/fixtures اتطلّع من كود
// 1.15.1 نفسه (a285c1d) — مش مكتوب بالإيد — عشان الاختبار يقيس اللي
// المستخدم عنده فعلًا مش اللي إحنا فاكرينه.
//
// ده اللي بيوقف النشر: لو الرجوع مش شغال، المستخدم بيشيل 1.15.1 ويركّب
// 1.16.0 ويلاقي نسخته مش راجعة.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/main.dart' as app;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'db_isolation.dart';

String _fixture() =>
    File('test/fixtures/backup-1.15.1.json').readAsStringSync();

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(isolateTestDatabases);
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  test('نسخة 1.15.1 بترجع كاملة في 1.16.0', () async {
    final app.DatabaseService db = app.DatabaseService.instance;
    await db.clearAllForTesting();

    final Map<String, dynamic> src =
        jsonDecode(_fixture()) as Map<String, dynamic>;
    expect(src['version'], '1.1.0');
    expect(src['tables'], isNull, reason: 'صيغة 1.15.1 مابتعرفش جداول');

    final int restored = await db.restoreBackupJson(_fixture());
    final accounts = await db.getAccounts();
    final txs = await db.getTransactions();

    expect(restored, 3);
    expect(accounts.length, 3);
    expect(txs.length, 3);

    Map<String, dynamic> acc(String last4) =>
        accounts.firstWhere((a) => a['last4'] == last4);
    // الحساب الجاري: 18,450 ناقص السحب 2,500.
    expect((acc('4512')['balance'] as num).toDouble(), 15950.0);
    // الكارت: الرصيد مديونية (card_balance_model=debt) والحد محفوظ زي ما هو.
    expect((acc('6520')['balance'] as num).toDouble(), 1240.5);
    expect((acc('6520')['credit_limit'] as num).toDouble(), 50000.0);
    expect(acc('6520')['legacy_available'], 0);
    expect((acc('0101')['balance'] as num).toDouble(), 1499.0);

    // كل معاملة راجعة ومربوطة بحسابها.
    expect(txs.every((t) => t['account_id'] != null), isTrue);
    expect(
      txs.map((t) => (t['amount'] as num).toDouble()).toSet(),
      containsAll(<double>[2500.0, 1240.5, 500.0]),
    );
  });

  test('نسخة 1.16.0 بترجع في 1.16.0 بنفس الحسابات والمعاملات', () async {
    final app.DatabaseService db = app.DatabaseService.instance;
    await db.clearAllForTesting();
    await db.addAccount(
      bankName: 'البنك التجاري الدولي - CIB',
      accountType: 'credit_card',
      last4: '6520',
      initialBalance: 1240.50,
    );
    await db.addAccount(
      bankName: 'فودافون كاش',
      accountType: 'wallet',
      last4: '0101',
      initialBalance: 1499,
    );
    final accs = await db.getAccounts();
    await db.saveAccountCreditLimit(
      accs.firstWhere((a) => a['account_type'] == 'credit_card')['id'] as int,
      50000,
    );
    await db.processIncomingSms(
      'CIB',
      'Your Credit Card ending with 6520 was used for EGP 1,240.50 at CARREFOUR EGYPT on 10-DEC-2026 18:20. Available credit limit is EGP 48,759.50.',
    );
    await db.processIncomingSms(
      'VF-Cash',
      'تم تحويل مبلغ 500 جنيه لرقم 01012345678 بنجاح، مصاريف الخدمة 1 جنيه. رصيدك الحالي في فودافون كاش هو 1,499 جنيه.',
    );

    final String json = await db.exportBackupJson();
    final Map<String, dynamic> map = jsonDecode(json) as Map<String, dynamic>;
    expect(map['version'], '2.1.0');
    expect((map['tables'] as Map).isNotEmpty, isTrue);
    final before = await db.getAccounts();
    final beforeTx = await db.getTransactions();

    await db.clearAllForTesting();
    final int restored = await db.restoreBackupJson(json);
    final after = await db.getAccounts();
    final afterTx = await db.getTransactions();

    expect(restored, before.length);
    expect(after.length, before.length);
    expect(afterTx.length, beforeTx.length);
    final card = after.firstWhere((a) => a['account_type'] == 'credit_card');
    expect((card['balance'] as num).toDouble(), 1240.5);
    expect((card['credit_limit'] as num).toDouble(), 50000.0);
  });
}
