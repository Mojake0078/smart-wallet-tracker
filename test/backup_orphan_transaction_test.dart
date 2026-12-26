// استعادة نسخة فيها معاملة بتشاور على حساب مش موجود.
//
// قرار صاحب المشروع (١٩ ديسمبر ٢٠٢٦، الخيار ٢): المعاملة **بتتستورد** وتظهر في «من غير
// حساب»، والاستعادة كلها مابترميش. قبل كده الكود كان بيرمي FormatException
// ويرجّع كل النسخة — يعني صف واحد بايظ كان بيضيّع النسخة كلها.
//
// الحد اللي لازم يفضل: الرصيد مابيتحركش على أي حساب بسبب الصف ده. الاستعادة
// أصلاً مابتلمسش الأرصدة، والاختبار بيثبتها على الرقم اللي في الملف.
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/main.dart';
import 'package:smart_bank_tracker_egypt/unlinked_transactions.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'db_isolation.dart';

const String backup = '''
{
  "app": "SmartBankTrackerEgypt",
  "card_balance_model": "debt",
  "accounts": [
    {
      "id": 71,
      "bank_name": "NBE",
      "account_type": "bank_account",
      "last4": "7788",
      "balance": 1250.0
    }
  ],
  "transactions": [
    {
      "account_id": 999,
      "title": "Orphan transaction",
      "type": "debit",
      "amount": 100.0,
      "category": "مصاريف عامة",
      "raw_sms": "تم خصم مبلغ 100.00 جم من بطاقتك ***7788",
      "created_at": "2026-12-10T12:00:00.000"
    },
    {
      "account_id": 71,
      "title": "Linked transaction",
      "type": "debit",
      "amount": 50.0,
      "category": "مصاريف عامة",
      "raw_sms": "تم خصم مبلغ 50.00 جم من بطاقتك ***7788",
      "created_at": "2026-12-11T12:00:00.000"
    }
  ]
}
''';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(isolateTestDatabases);
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  late DatabaseService db;

  setUp(() async {
    db = await DatabaseService.openForTesting();
  });

  tearDown(() async {
    await db.closeForTesting();
  });

  test('الاستعادة بتنجح، والصف بيتستورد من غير حساب', () async {
    final int restored = await db.restoreBackupJson(backup);

    expect(restored, 2, reason: 'الصفين اتستوردوا، مفيش رفض');
    final List<Map<String, dynamic>> rows = await db.getTransactions();
    expect(rows, hasLength(2));

    final Map<String, dynamic> orphan = rows.singleWhere(
      (Map<String, dynamic> r) => '${r['title']}' == 'Orphan transaction',
    );
    expect(
      orphan['account_id'],
      isNull,
      reason: 'الحساب مش موجود في النسخة، فالصف من غير حساب',
    );

    final Map<String, dynamic> linked = rows.singleWhere(
      (Map<String, dynamic> r) => '${r['title']}' == 'Linked transaction',
    );
    expect(
      linked['account_id'],
      isNotNull,
      reason: 'الصف اللي حسابه موجود بيتربط عادي',
    );
  });

  test('الصف بيظهر في «من غير حساب»', () async {
    await db.restoreBackupJson(backup);
    final UnlinkedSnapshot snapshot = await db.loadUnlinkedTransactions();

    expect(snapshot.rows, hasLength(1));
    expect('${snapshot.rows.single['title']}', 'Orphan transaction');
  });

  test('الرصيد ما اتحركش على الحساب', () async {
    await db.restoreBackupJson(backup);
    final List<Map<String, dynamic>> accounts = await db.getAccounts();
    expect(accounts, hasLength(1));
    expect(
      (accounts.single['balance'] as num).toDouble(),
      1250.0,
      reason: 'الاستعادة بتكتب الرصيد اللي في الملف، مش بتطبّق الصفوف عليه',
    );
  });
}
