// Design for the balance_applied flag (schema v3).
//
// Not wired into the app: nothing calls applyUnappliedTransactions() until the
// product answer arrives, and no existing row is touched by the migration.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/main.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

Future<DatabaseService> freshDb() => DatabaseService.openForTesting();

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  test('a fresh insert records whether it moved money', () async {
    final db = await freshDb();
    addTearDown(db.closeForTesting);
    await db.createAccount(bankName: 'NBE', accountType: 'bank_account', last4: '1234', initialBalance: 1000);

    // Linked: the balance moves, so the row is marked applied.
    expect(await db.processIncomingSms('NBE', 'تم خصم مبلغ 100.00 جم من بطاقتك ***1234 لدى BIM'), isTrue);
    // No tail: nothing to apply.
    expect(await db.processIncomingSms('NBE', 'تم خصم مبلغ 50.00 جم لدى CARREFOUR'), isTrue);
    // Historical import: stored, balance untouched.
    expect(
      await db.processIncomingSms(
        'NBE',
        'تم خصم مبلغ 70.00 جم من بطاقتك ***1234 لدى UBER',
        receivedAt: DateTime.now().subtract(const Duration(days: 3)),
        isHistoricalImport: true,
      ),
      isTrue,
    );

    final rows = await db.getTransactions();
    final byAmount = <double, int>{
      for (final r in rows) (r['amount'] as num).toDouble(): (r['balance_applied'] as num).toInt(),
    };
    expect(byAmount[100.0], 1);
    expect(byAmount[50.0], 0);
    expect(byAmount[70.0], 0);
    expect((await db.getAccounts()).single['balance'], 900);
  });

  test('the apply pass moves each row once and is idempotent', () async {
    final db = await freshDb();
    addTearDown(db.closeForTesting);
    await db.createAccount(bankName: 'NBE', accountType: 'bank_account', last4: '1234', initialBalance: 1000);
    for (final amount in <int>[10, 20, 30]) {
      await db.processIncomingSms(
        'NBE',
        'تم خصم مبلغ $amount.00 جم من بطاقتك ***1234 لدى MERCHANT$amount',
        receivedAt: DateTime.utc(2026, 12, 10).add(Duration(minutes: amount)),
        isHistoricalImport: true,
      );
    }
    expect((await db.getAccounts()).single['balance'], 1000);

    expect(await db.applyUnappliedTransactions(), 3);
    expect((await db.getAccounts()).single['balance'], 940);
    expect(await db.applyUnappliedTransactions(), 0);
    expect((await db.getAccounts()).single['balance'], 940);
  });

  test('two apply passes racing do not apply the same row twice', () async {
    final db = await freshDb();
    addTearDown(db.closeForTesting);
    await db.createAccount(bankName: 'NBE', accountType: 'bank_account', last4: '1234', initialBalance: 1000);
    for (var i = 0; i < 40; i++) {
      await db.processIncomingSms(
        'NBE',
        'تم خصم مبلغ 5.00 جم من بطاقتك ***1234 لدى MERCHANT$i',
        receivedAt: DateTime.utc(2026, 12, 10).add(Duration(minutes: i)),
        isHistoricalImport: true,
      );
    }
    expect((await db.getAccounts()).single['balance'], 1000);

    final applied = await Future.wait(<Future<int>>[
      db.applyUnappliedTransactions(),
      db.applyUnappliedTransactions(),
    ]);
    expect(applied[0] + applied[1], 40);
    expect((await db.getAccounts()).single['balance'], 1000 - 200);
  });

  test('moving a row to another account moves the money, never doubles it', () async {
    final db = await freshDb();
    addTearDown(db.closeForTesting);
    await db.createAccount(bankName: 'NBE', accountType: 'bank_account', last4: '1234', initialBalance: 1000);
    await db.createAccount(bankName: 'CIB', accountType: 'bank_account', last4: '5678', initialBalance: 500);

    expect(await db.processIncomingSms('NBE', 'تم خصم مبلغ 100.00 جم من بطاقتك ***1234 لدى BIM'), isTrue);
    final row = (await db.getTransactions()).single;
    final cib = (await db.getAccounts()).singleWhere((a) => a['bank_name'] == 'CIB');

    expect(await db.reassignTransaction(row['id'] as int, cib['id'] as int), isTrue);
    final accounts = await db.getAccounts();
    expect((accounts.singleWhere((a) => a['bank_name'] == 'NBE')['balance'] as num).toDouble(), 1000);
    expect((accounts.singleWhere((a) => a['bank_name'] == 'CIB')['balance'] as num).toDouble(), 400);
    expect((await db.getTransactions()).single['balance_applied'], 1);

    // Back to unassigned: the money leaves CIB and the row is ready again.
    expect(await db.reassignTransaction(row['id'] as int, null), isTrue);
    final after = await db.getAccounts();
    expect((after.singleWhere((a) => a['bank_name'] == 'CIB')['balance'] as num).toDouble(), 500);
    expect((await db.getTransactions()).single['balance_applied'], 0);
  });

  test('a version 2 file upgrades to 3 without moving a balance', () async {
    final dir = Directory.systemTemp.createTempSync('sw_v3');
    addTearDown(() => dir.deleteSync(recursive: true));
    final path = '${dir.path}/smart_wallet_egypt_approved.db';

    final v2 = await databaseFactory.openDatabase(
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
          await db.insert('accounts', <String, dynamic>{
            'id': 1,
            'bank_name': 'NBE',
            'account_type': 'bank_account',
            'last4': '1234',
            'balance': 777.0,
          });
          await db.insert('transactions', <String, dynamic>{
            'id': 1,
            'account_id': 1,
            'title': 'CARREFOUR',
            'type': 'debit',
            'amount': 100.0,
            'category': 'طعام وبقالة',
            'raw_sms': 'old sms',
            'source_sender': 'nbe',
            'received_at': '2026-12-01T10:00:00.000',
            'dedupe_key': 'nbe|old sms|1',
            'created_at': '2026-12-01T10:00:00.000',
          });
        },
      ),
    );
    await v2.close();

    final db = await DatabaseService.openForTesting(path: path);
    addTearDown(db.closeForTesting);
    final rows = await db.getTransactions();
    expect(rows.single['balance_applied'], 0);
    expect((await db.getAccounts()).single['balance'], 777.0);
    // Nothing applies until someone asks for it.
    expect(await db.applyUnappliedTransactions(), 1);
    expect((await db.getAccounts()).single['balance'], 677.0);
  });

  test('a backup keeps the flag through export and restore', () async {
    final db = await freshDb();
    addTearDown(db.closeForTesting);
    await db.createAccount(bankName: 'NBE', accountType: 'bank_account', last4: '1234', initialBalance: 1000);
    await db.processIncomingSms('NBE', 'تم خصم مبلغ 100.00 جم من بطاقتك ***1234 لدى BIM');
    await db.processIncomingSms(
      'NBE',
      'تم خصم مبلغ 50.00 جم من بطاقتك ***1234 لدى UBER',
      receivedAt: DateTime.utc(2026, 12, 1),
      isHistoricalImport: true,
    );
    final backup = await db.exportBackupJson();

    final restored = await freshDb();
    addTearDown(restored.closeForTesting);
    expect(await restored.restoreBackupJson(backup), 2);
    final flags = (await restored.getTransactions())
        .map((r) => (r['balance_applied'] as num).toInt())
        .toSet();
    expect(flags, <int>{0, 1});
    // The backup carries the balance as exported (900 = 1000 - 100 already
    // applied), and restoring does not apply the stored row a second time.
    expect((await restored.getAccounts()).single['balance'], 900);
    expect(await restored.applyUnappliedTransactions(), 1);
    expect((await restored.getAccounts()).single['balance'], 850);
  });
}
