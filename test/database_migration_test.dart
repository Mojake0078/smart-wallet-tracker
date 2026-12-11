import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/main.dart';
import 'package:sqflite/sqflite.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'db_isolation.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;
  setUpAll(isolateTestDatabases);

  test('v1 to v2 migration preserves records and initializes new metadata', () async {
    final db = await databaseFactory.openDatabase(
      inMemoryDatabasePath,
      options: OpenDatabaseOptions(
        version: 1,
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
              created_at TEXT NOT NULL
            )
          ''');
          await db.insert('accounts', {
            'id': 12,
            'bank_name': 'NBE',
            'account_type': 'bank_account',
            'last4': '1234',
            'balance': 4321.0,
          });
          await db.insert('transactions', {
            'id': 34,
            'account_id': 12,
            'title': 'CARREFOUR',
            'type': 'debit',
            'amount': 100.0,
            'category': 'طعام وبقالة',
            'raw_sms': 'legacy sms',
            'created_at': '2026-12-01T10:30:00.000',
          });
        },
      ),
    );

    addTearDown(db.close);
    await DatabaseService.migrateV1ToV2(db);

    final accounts = await db.query('accounts');
    final transactions = await db.query('transactions');
    expect(accounts, hasLength(1));
    expect(accounts.single['id'], 12);
    expect(accounts.single['balance'], 4321.0);
    expect(transactions, hasLength(1));
    expect(transactions.single['id'], 34);
    expect(transactions.single['account_id'], 12);
    expect(transactions.single['received_at'], '2026-12-01T10:30:00.000');
    expect(transactions.single['created_at'], '2026-12-01T10:30:00.000');
    expect(transactions.single['source_sender'], isNull);
    expect(transactions.single['dedupe_key'], isNull);

    final legacyTables = await db.rawQuery(
      "SELECT name FROM sqlite_master WHERE type = 'table' AND name IN ('accounts_v1', 'transactions_v1')",
    );
    expect(legacyTables, isEmpty);
  });
}
