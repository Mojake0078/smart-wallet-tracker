import 'dart:io';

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

  test(
    'v1 to v2 migration preserves records and initializes new metadata',
    () async {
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
    },
  );

  Future<Database> openV1(String path, {bool seed = true}) {
    return databaseFactory.openDatabase(
      path,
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
          if (seed) {
            await db.insert('accounts', {
              'id': 7,
              'bank_name': 'CIB',
              'account_type': 'bank_account',
              'last4': '6520',
              'balance': 1200.5,
            });
            await db.insert('transactions', {
              'id': 9,
              'account_id': 7,
              'title': 'TALABAT',
              'type': 'debit',
              'amount': 75.25,
              'category': 'طعام وبقالة',
              'raw_sms': 'تم خصم 75.25 جم',
              'created_at': '2026-12-02T09:15:00.000',
            });
          }
        },
      ),
    );
  }

  test(
    'an app upgrade from v1 fires onUpgrade and leaves a usable v2 schema',
    () async {
      final Directory dir = Directory.systemTemp.createTempSync(
        'wallet_migration_',
      );
      final String path = '${dir.path}/upgrade.db';
      addTearDown(() => dir.deleteSync(recursive: true));

      final Database before = await openV1(path);
      await before.close();

      final Database db = await databaseFactory.openDatabase(
        path,
        options: OpenDatabaseOptions(
          version: 2,
          onUpgrade: (db, oldVersion, newVersion) async {
            if (oldVersion < 2) await DatabaseService.migrateV1ToV2(db);
          },
        ),
      );
      addTearDown(db.close);

      expect(await db.getVersion(), 2);
      final List<String> columns = (await db.rawQuery(
        'PRAGMA table_info(transactions)',
      )).map((Map<String, Object?> row) => row['name'] as String).toList();
      expect(
        columns,
        containsAll(<String>['source_sender', 'received_at', 'dedupe_key']),
      );
      expect((await db.query('accounts')).single['balance'], 1200.5);
      expect((await db.query('transactions')).single['amount'], 75.25);

      // The UNIQUE constraint on dedupe_key is what stops a message being
      // imported twice after the upgrade; a rebuilt table must keep it.
      Map<String, Object?> tx(String dedupeKey) => <String, Object?>{
        'title': 'CARREFOUR',
        'type': 'debit',
        'amount': 10.0,
        'category': 'طعام وبقالة',
        'raw_sms': 'dedupe probe',
        'dedupe_key': dedupeKey,
        'created_at': '2026-12-02T10:00:00.000',
      };
      await db.insert('transactions', tx('cib|probe|1'));
      await expectLater(
        db.insert('transactions', tx('cib|probe|1')),
        throwsA(isA<DatabaseException>()),
      );
    },
  );

  test(
    'an empty v1 database upgrades without rows or leftover tables',
    () async {
      final Directory dir = Directory.systemTemp.createTempSync(
        'wallet_migration_empty_',
      );
      final String path = '${dir.path}/empty.db';
      addTearDown(() => dir.deleteSync(recursive: true));

      final Database before = await openV1(path, seed: false);
      await before.close();

      final Database db = await databaseFactory.openDatabase(
        path,
        options: OpenDatabaseOptions(
          version: 2,
          onUpgrade: (db, oldVersion, newVersion) async {
            if (oldVersion < 2) await DatabaseService.migrateV1ToV2(db);
          },
        ),
      );
      addTearDown(db.close);

      expect(await db.query('accounts'), isEmpty);
      expect(await db.query('transactions'), isEmpty);
      final Object? leftovers = await db.rawQuery(
        "SELECT name FROM sqlite_master WHERE type = 'table' AND name IN ('accounts_v1', 'transactions_v1')",
      );
      expect(leftovers, isEmpty);
    },
  );
}
