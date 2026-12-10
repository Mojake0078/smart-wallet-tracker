// The last4 migration, run against a real SQLite file.
//
// The SQL is copied verbatim from the diff for lib/main.dart (v1 -> v2 in
// DatabaseService). main.dart is not edited until the diff is approved, so this
// test proves the statements themselves: data survives, two banks can share the
// same last four digits, the same bank cannot, and the rollback restores v1.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

const String v1Accounts = '''
  CREATE TABLE accounts (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    bank_name TEXT NOT NULL,
    account_type TEXT NOT NULL,
    last4 TEXT NOT NULL UNIQUE,
    balance REAL NOT NULL
  )
''';

const String v2AccountsDirect = '''
  CREATE TABLE accounts (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    bank_name TEXT NOT NULL,
    account_type TEXT NOT NULL,
    last4 TEXT NOT NULL,
    balance REAL NOT NULL,
    UNIQUE(bank_name, last4)
  )
''';

const String v2Accounts = '''
  CREATE TABLE accounts_v2 (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    bank_name TEXT NOT NULL,
    account_type TEXT NOT NULL,
    last4 TEXT NOT NULL,
    balance REAL NOT NULL,
    UNIQUE(bank_name, last4)
  )
''';

Future<Database> openV1(String path) => databaseFactoryFfi.openDatabase(
      path,
      options: OpenDatabaseOptions(
        version: 1,
        onCreate: (Database db, int version) async {
          await db.execute(v1Accounts);
        },
      ),
    );

Future<void> upgradeToV2(Database db) async {
  await db.execute(v2Accounts);
  await db.execute('''
    INSERT OR REPLACE INTO accounts_v2 (id, bank_name, account_type, last4, balance)
    SELECT id, bank_name, account_type, last4, balance FROM accounts
  ''');
  await db.execute('DROP TABLE accounts');
  await db.execute('ALTER TABLE accounts_v2 RENAME TO accounts');
}

/// v2 -> v1. Collapses duplicates first, because v1 cannot hold them.
Future<void> rollbackToV1(Database db) async {
  await db.execute(
      'DELETE FROM accounts WHERE id NOT IN (SELECT MIN(id) FROM accounts GROUP BY last4)');
  await db.execute('''
    CREATE TABLE accounts_v1 (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      bank_name TEXT NOT NULL,
      account_type TEXT NOT NULL,
      last4 TEXT NOT NULL UNIQUE,
      balance REAL NOT NULL
    )
  ''');
  await db.execute('''
    INSERT OR REPLACE INTO accounts_v1 (id, bank_name, account_type, last4, balance)
    SELECT id, bank_name, account_type, last4, balance FROM accounts
  ''');
  await db.execute('DROP TABLE accounts');
  await db.execute('ALTER TABLE accounts_v1 RENAME TO accounts');
}

void main() {
  sqfliteFfiInit();
  late Directory dir;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('mig');
  });
  tearDown(() async {
    await dir.delete(recursive: true);
  });

  test('v1 refuses a second bank with the same last4, v2 allows it', () async {
    final String path = '${dir.path}/v1.db';
    Database db = await openV1(path);
    await db.insert('accounts', <String, Object?>{
      'bank_name': 'بنك مصر', 'account_type': 'card', 'last4': '1234', 'balance': 5000.0,
    });
    await expectLater(
      db.insert('accounts', <String, Object?>{
        'bank_name': 'البنك الأهلي', 'account_type': 'card', 'last4': '1234', 'balance': 900.0,
      }),
      throwsA(isA<DatabaseException>()),
    );
    await db.close();

    db = await databaseFactoryFfi.openDatabase(path);
    await upgradeToV2(db);
    final List<Map<String, Object?>> kept = await db.query('accounts');
    expect(kept.length, 1, reason: 'the v1 row must survive the rebuild');
    expect(kept.first['bank_name'], 'بنك مصر');
    expect(kept.first['balance'], 5000.0);

    await db.insert('accounts', <String, Object?>{
      'bank_name': 'البنك الأهلي', 'account_type': 'card', 'last4': '1234', 'balance': 900.0,
    });
    final List<Map<String, Object?>> both = await db.query('accounts', orderBy: 'id');
    expect(both.length, 2);
    expect(both.map((Map<String, Object?> r) => r['bank_name']).toList(),
        <String>['بنك مصر', 'البنك الأهلي']);

    await expectLater(
      db.insert('accounts', <String, Object?>{
        'bank_name': 'بنك مصر', 'account_type': 'card', 'last4': '1234', 'balance': 1.0,
      }),
      throwsA(isA<DatabaseException>()),
    );
    await db.close();
  });

  test('rollback collapses duplicates and restores the v1 constraint', () async {
    final String path = '${dir.path}/v2.db';
    final Database db = await databaseFactoryFfi.openDatabase(
      path,
      options: OpenDatabaseOptions(
        version: 2,
        onCreate: (Database db, int version) async {
          await db.execute(v2AccountsDirect);
        },
      ),
    );
    await db.insert('accounts', <String, Object?>{
      'bank_name': 'بنك مصر', 'account_type': 'card', 'last4': '1234', 'balance': 5000.0,
    });
    await db.insert('accounts', <String, Object?>{
      'bank_name': 'البنك الأهلي', 'account_type': 'card', 'last4': '1234', 'balance': 900.0,
    });
    await rollbackToV1(db);
    final List<Map<String, Object?>> rows = await db.query('accounts');
    expect(rows.length, 1, reason: 'v1 cannot hold two rows with last4=1234');
    expect(rows.first['bank_name'], 'بنك مصر', reason: 'keeps the lowest id');
    await expectLater(
      db.insert('accounts', <String, Object?>{
        'bank_name': 'بنك مصر', 'account_type': 'card', 'last4': '1234', 'balance': 1.0,
      }),
      throwsA(isA<DatabaseException>()),
    );
    await db.close();
  });
}
