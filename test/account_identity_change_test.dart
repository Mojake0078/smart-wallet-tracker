// قرار صاحب المشروع: تغيير أرقام تعريف الحساب = نقفل القديم ونفتح واحد جديد.
// الاختبارات دي بتثبت إن المعاملات القديمة ما بتتنقلش ولا بتتمس، وإن الرصيد
// الإجمالي ما بيتضاعفش، وإن الترقية من إصدار 2 لقاعدة البيانات بتضيف العمود
// الجديد من غير ما تفقد حاجة.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:smart_bank_tracker_egypt/main.dart' as app;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'db_isolation.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(isolateTestDatabases);
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  final db = app.DatabaseService.instance;

  Future<String> freshDatabasePath() async {
    await app.DatabaseService.closeSingletonForTesting();
    final String path = p.join(
      await getDatabasesPath(),
      'smart_wallet_egypt_approved.db',
    );
    final File file = File(path);
    if (await file.exists()) await file.delete();
    return path;
  }

  setUp(() async {
    await freshDatabasePath();
  });

  test(
    'changing the digits closes the old account and opens a new one',
    () async {
      await db.addAccount(
        bankName: 'CIB',
        accountType: 'debit_card',
        last4: '6520',
        initialBalance: 10000,
      );
      await db.processIncomingSms(
        'CIB',
        'Your Card ending with 6520 has been used at CARREFOUR for EGP 250.00 on 10-DEC-2026. Available balance is EGP 9,750.00.',
      );

      final old = (await db.getAccounts()).single;
      final oldBalance = (old['balance'] as num).toDouble();
      final oldTxCount = await db.countTransactionsForAccount(old['id'] as int);
      expect(oldTxCount, 1);

      final newId = await db.replaceAccountWithNewIdentity(
        accountId: old['id'] as int,
        bankName: 'CIB',
        accountType: 'debit_card',
        last4: '1234',
        balance: oldBalance,
      );

      final accounts = await db.getAccounts();
      expect(accounts.length, 2, reason: 'القديم بيفضل موجود كحساب مقفول');

      final closed = accounts.firstWhere((a) => a['id'] == old['id']);
      expect(closed['closed_at'], isNotNull);
      expect(closed['last4'], '6520');

      final opened = accounts.firstWhere((a) => a['id'] == newId);
      expect(opened['last4'], '1234');
      expect(opened['closed_at'], isNull);
      expect((opened['balance'] as num).toDouble(), oldBalance);

      // المعاملات القديمة فضلت على الحساب القديم، وما انتقلتش للجديد.
      expect(await db.countTransactionsForAccount(old['id'] as int), 1);
      expect(await db.countTransactionsForAccount(newId), 0);
    },
  );

  test('the closed account does not double the total balance', () async {
    await db.addAccount(
      bankName: 'CIB',
      accountType: 'debit_card',
      last4: '6520',
      initialBalance: 10000,
    );
    final old = (await db.getAccounts()).single;
    await db.replaceAccountWithNewIdentity(
      accountId: old['id'] as int,
      bankName: 'CIB',
      accountType: 'debit_card',
      last4: '1234',
      balance: 10000,
    );

    final accounts = await db.getAccounts();
    expect(
      app.calculateCashBalance(accounts),
      10000,
      reason: 'الرصيد اتنقل للحساب الجديد، فالمجموع يفضل 10000 مش 20000',
    );
  });

  test('same digits update in place without creating an account', () async {
    await db.addAccount(
      bankName: 'CIB',
      accountType: 'debit_card',
      last4: '6520',
      initialBalance: 10000,
    );
    final acc = (await db.getAccounts()).single;

    await db.updateAccountDetails(
      accountId: acc['id'] as int,
      bankName: 'CIB',
      balance: 12500,
    );

    final accounts = await db.getAccounts();
    expect(accounts.length, 1);
    expect((accounts.single['balance'] as num).toDouble(), 12500);
    expect(accounts.single['closed_at'], isNull);
  });

  test(
    'upgrading a version 2 database adds closed_at and keeps the data',
    () async {
      final String path = await freshDatabasePath();
      final Database v2 = await databaseFactory.openDatabase(
        path,
        options: OpenDatabaseOptions(
          version: 2,
          onCreate: (db, version) async {
            await db.execute('''
            CREATE TABLE accounts (
              id INTEGER PRIMARY KEY AUTOINCREMENT,
              bank_name TEXT NOT NULL,
              account_type TEXT NOT NULL,
              last4 TEXT NOT NULL,
              balance REAL NOT NULL
            )
          ''');
            await db.execute('''
            CREATE TABLE transactions (
              id INTEGER PRIMARY KEY AUTOINCREMENT,
              account_id INTEGER,
              title TEXT NOT NULL,
              type TEXT NOT NULL,
              amount REAL NOT NULL,
              category TEXT NOT NULL,
              raw_sms TEXT NOT NULL,
              source_sender TEXT,
              received_at TEXT,
              dedupe_key TEXT UNIQUE,
              created_at TEXT NOT NULL
            )
          ''');
            await db.insert('accounts', {
              'bank_name': 'NBE',
              'account_type': 'debit_card',
              'last4': '4512',
              'balance': 5000,
            });
          },
        ),
      );
      await v2.close();

      // أول قراءة بتفتح القاعدة وترقّيها لـ3.
      final accounts = await db.getAccounts();
      expect(accounts.length, 1);
      expect(accounts.single['last4'], '4512');
      expect(
        accounts.single['closed_at'],
        isNull,
        reason: 'العمود الجديد بيتضاف بقيمة فاضية للحسابات القديمة',
      );
      expect(app.calculateCashBalance(accounts), 5000);
    },
  );
}
