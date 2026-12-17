// Exercises a real file beginning with the v7 schema, not a current database
// altered backwards. The schema below matches cf53756:lib/main.dart at v7.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/main.dart';
import 'package:sqflite/sqflite.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

Future<Database> _createV7(String path) => openDatabase(
  path,
  version: 7,
  onCreate: (db, _) async {
    await db.execute('''
      CREATE TABLE accounts (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        bank_name TEXT NOT NULL,
        account_type TEXT NOT NULL,
        last4 TEXT NOT NULL,
        balance REAL NOT NULL,
        closed_at TEXT
      )
    ''');
    await db.execute('''
      CREATE TABLE custom_categories (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL UNIQUE,
        icon_code INTEGER,
        parent TEXT,
        created_at TEXT NOT NULL
      )
    ''');
    await db.execute('''
      CREATE TABLE app_meta (key TEXT PRIMARY KEY, value TEXT NOT NULL)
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
        created_at TEXT NOT NULL,
        manual_account_choice INTEGER NOT NULL DEFAULT 0,
        sync_balance_excluded INTEGER NOT NULL DEFAULT 0
      )
    ''');
  },
);

Future<void> _seedV7(Database db) async {
  final credit = await db.insert('accounts', {
    'bank_name': 'CIB',
    'account_type': 'credit_card',
    'last4': '6520',
    'balance': 48759.50,
  });
  final debit = await db.insert('accounts', {
    'bank_name': 'NBE الأهلي',
    'account_type': 'debit_card',
    'last4': '4512',
    'balance': 15950.0,
  });
  for (final row in [
    (account: credit, title: 'CARREFOUR', amount: 1240.50, sender: 'cib'),
    (account: debit, title: 'سحب ATM', amount: 2500.0, sender: 'nbe'),
  ]) {
    await db.insert('transactions', {
      'account_id': row.account,
      'title': row.title,
      'type': 'debit',
      'amount': row.amount,
      'category': 'مصاريف عامة',
      'raw_sms': 'synthetic v7 transaction ${row.title}',
      'source_sender': row.sender,
      'received_at': '2026-12-10T18:20:00.000',
      'dedupe_key': 'v7-${row.sender}',
      'created_at': '2026-12-10T18:21:00.000',
    });
  }
}

Future<List<String>> _columns(Database db, String table) async =>
    (await db.rawQuery(
      'PRAGMA table_info($table)',
    )).map((row) => row['name']! as String).toList();

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  for (final hasStaleView in [false, true]) {
    test(
      hasStaleView
          ? 'v7 upgrade replaces a stale view before any ALTER'
          : 'genuine v7 file upgrades to current with balances and a working real ledger',
      () async {
        final folder = await Directory.systemTemp.createTemp('wallet_v7_');
        addTearDown(() => folder.delete(recursive: true));
        final path = '${folder.path}/old-wallet.sqlite';
        final old = await _createV7(path);
        await _seedV7(old);
        expect(await old.getVersion(), 7);
        expect(
          await old
              .query(
                'sqlite_master',
                columns: ['name'],
                where: 'type = ? AND name NOT LIKE ?',
                whereArgs: ['table', 'sqlite_%'],
              )
              .then((rows) => rows.map((r) => r['name'])),
          unorderedEquals([
            'accounts',
            'custom_categories',
            'app_meta',
            'transactions',
          ]),
        );
        expect(
          await old.query(
            'sqlite_master',
            where: 'type = ?',
            whereArgs: ['view'],
          ),
          isEmpty,
        );
        final expectedRows = await old.query(
          'transactions',
          orderBy: 'id DESC',
        );
        final accountColumns = await _columns(old, 'accounts');
        if (hasStaleView) {
          // A restored schema can retain a dangling derived view. It is stale
          // because v7 has neither simulator provenance nor the category rule.
          await old.execute('''
            CREATE VIEW real_transactions AS
            SELECT t.category_rule FROM transactions t
            JOIN simulator_transactions s ON s.transaction_id = t.id
          ''');
          await expectLater(
            old.query('real_transactions'),
            throwsA(isA<DatabaseException>()),
          );
        }
        await old.close();

        final app = await DatabaseService.openForTesting(path: path);
        addTearDown(app.closeForTesting);
        final upgraded = await app.database;
        expect(await upgraded.getVersion(), 19);
        expect(await upgraded.query('sms_review_queue'), isEmpty);
        expect(await app.pendingReviewCount(), 0);
        expect(await upgraded.query('simulator_transactions'), isEmpty);
        expect((await app.previewSimulatorCleanup()).ids, isEmpty);
        expect(
          await _columns(upgraded, 'accounts'),
          containsAll([...accountColumns, 'wallet_number']),
        );
        expect(
          await _columns(upgraded, 'transactions'),
          containsAll([
            'category_rule',
            'account_tail',
            'counterparty',
            'reference',
            'keyword_word',
          ]),
        );
        expect(
          await _columns(upgraded, 'subscriptions'),
          containsAll(['reminder_enabled', 'reminder_days_before']),
        );
        expect(await upgraded.query('subscription_charges'), isEmpty);
        expect(
          (await app.getAccounts()).map((r) => r['balance']),
          unorderedEquals([48759.50, 15950.0]),
        );

        final ledger = await upgraded.query(
          'real_transactions',
          orderBy: 'id DESC',
        );
        expect(
          ledger.map(
            (r) => {for (final key in expectedRows.first.keys) key: r[key]},
          ),
          expectedRows,
        );
        expect(await app.getTransactions(), ledger);
        // Confirm we did not merely recreate a readable but unfiltered view.
        final id = ledger.first['id'];
        await upgraded.insert('simulator_transactions', {
          'transaction_id': id,
          'ever_linked': 1,
        });
        expect((await app.getTransactions()).single['id'], isNot(id));
        expect((await app.reviewSimulatedTransactions()).rows.single.id, id);
        expect(await upgraded.query('transactions'), hasLength(2));
      },
    );
  }
}
