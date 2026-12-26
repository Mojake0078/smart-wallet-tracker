// شحن المحفظة: حركة واحدة بين حسابين لما الحسابين موجودين، ومصروف على الكارت
// لما المحفظة مش متسجلة. ده قرار صاحب التطبيق يوم ١٥ ديسمبر.
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/main.dart' as app;
import 'package:smart_bank_tracker_egypt/spending.dart';
import 'package:smart_bank_tracker_egypt/transfer_rules.dart';
import 'package:smart_bank_tracker_egypt/wallet_topup.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'db_isolation.dart';

const String _topUp =
    'تم شحن محفظتك بمبلغ 500.00 جنيه من بطاقة ***7788. رصيدك الحالي في '
    'فودافون كاش هو 1,499.00 جنيه.';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(isolateTestDatabases);
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  test('بيتعرّف على رسالة الشحن ويطلّع الحساب المصدر', () {
    expect(parseWalletTopUp(_topUp)?.sourceTail, '7788');
    expect(
      parseWalletTopUp(
        'Wallet top-up of EGP 300.00 from card ending 6520. '
        'Your current balance is EGP 900.00.',
      )?.sourceTail,
      '6520',
    );
    expect(
      parseWalletTopUp('تم خصم مبلغ 250 جم من بطاقتك ***6520 لدى CARREFOUR'),
      isNull,
    );
  });

  test('الحسابين موجودين: صفين بنوع transfer، والمصروف مابيتحسبش', () async {
    final db = await app.DatabaseService.openForTesting();
    addTearDown(db.closeForTesting);
    await db.addAccount(
      bankName: 'CIB',
      accountType: 'debit_card',
      last4: '7788',
      initialBalance: 10000,
    );
    await db.addAccount(
      bankName: 'VF-Cash',
      accountType: 'wallet',
      last4: '5678',
      initialBalance: 1000,
    );

    final outcome = await db.importSms(
      'VF-Cash',
      _topUp,
      receivedAt: DateTime(2026, 12, 14, 10),
    );
    expect(outcome.toString(), contains('saved'));

    final raw = await db.database;
    final rows = await raw.query('transactions', orderBy: 'id');
    expect(rows.length, 2, reason: 'حركة واحدة بين حسابين = صفين');
    expect(rows.every((r) => r['type'] == 'transfer'), isTrue);
    expect(rows.map((r) => r['amount']).toSet(), {50000});

    final accounts = await raw.query('accounts', orderBy: 'id');
    final cib = accounts.firstWhere((a) => a['last4'] == '7788');
    final wallet = accounts.firstWhere((a) => a['last4'] == '5678');
    expect(cib['balance'], 950000, reason: 'ناقص ٥٠٠ من المصدر');

    // ولا صف واحد بيتحسب مصروف.
    final txs = await db.getTransactions();
    expect(sumExpense(txs), 0.0);
    expect(sumIncome(txs), 0.0);
    expect(wallet['balance'], isNotNull);
  });

  test('المحفظة مش متسجلة: مصروف على الكارت زي ما هو', () async {
    final db = await app.DatabaseService.openForTesting();
    addTearDown(db.closeForTesting);
    await db.addAccount(
      bankName: 'CIB',
      accountType: 'debit_card',
      last4: '7788',
      initialBalance: 10000,
    );

    await db.importSms(
      'VF-Cash',
      _topUp,
      receivedAt: DateTime(2026, 12, 14, 11),
    );

    final raw = await db.database;
    final rows = await raw.query('transactions');
    expect(rows.length, 1);
    expect(rows.first['type'], 'debit');
    expect(rows.first['amount'], 50000);
    final txs = await db.getTransactions();
    expect(sumExpense(txs), 500.0);
  });
}
