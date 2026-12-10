import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/main.dart';
import 'package:smart_bank_tracker_egypt/sms_inbox.dart';
import 'package:smart_bank_tracker_egypt/wallet_ingest.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;
  test('actual app upgrade keeps IDs and matches equal tails by bank',
      () async {
    final dir = await Directory.systemTemp.createTemp('wallet-wiring');
    await databaseFactory.setDatabasesPath(dir.path);
    final path = '${dir.path}/smart_wallet_egypt_approved.db';
    final old = await databaseFactory.openDatabase(path,
        options: OpenDatabaseOptions(
          version: 1,
          onCreate: (db, _) async {
            await db.execute(
                'CREATE TABLE accounts (id INTEGER PRIMARY KEY AUTOINCREMENT, bank_name TEXT NOT NULL, account_type TEXT NOT NULL, last4 TEXT NOT NULL UNIQUE, balance REAL NOT NULL)');
            await db.execute(
                'CREATE TABLE transactions (id INTEGER PRIMARY KEY AUTOINCREMENT, account_id INTEGER, title TEXT NOT NULL, type TEXT NOT NULL, amount REAL NOT NULL, category TEXT NOT NULL, raw_sms TEXT UNIQUE, created_at TEXT NOT NULL)');
          },
        ));
    await old.insert('accounts', {
      'id': 42,
      'bank_name': 'CIB',
      'account_type': 'credit_card',
      'last4': '6520',
      'balance': 1000.0
    });
    await old.insert('accounts', {
      'id': 70,
      'bank_name': 'QNB',
      'account_type': 'card',
      'last4': '1111',
      'balance': 10.0
    });
    await old.delete('accounts', where: 'id = 70');
    await old.insert('transactions', {
      'id': 5,
      'account_id': 42,
      'title': 'old',
      'type': 'debit',
      'amount': 4.0,
      'category': 'test',
      'raw_sms': 'historic SMS',
      'created_at': '2026-12-01'
    });
    await old.close();
    final service = DatabaseService.instance;
    final db = await service.database;
    addTearDown(() async {
      await db.close();
      await dir.delete(recursive: true);
    });
    expect(await db.getVersion(), 2);
    expect((await service.getTransactions()).single['account_id'], 42);
    await service.addAccount(
        bankName: 'NBE',
        accountType: 'card',
        last4: '6520',
        initialBalance: 3000);
    await service.addAccount(
        bankName: 'CIB',
        accountType: 'credit_card',
        last4: '6520',
        initialBalance: 1);
    final accounts = await service.getAccounts();
    expect(accounts.length, 2);
    final nbe = accounts.singleWhere((r) => r['bank_name'] == 'NBE');
    expect(nbe['id'], greaterThan(70));
    const body =
        'Your Credit Card ending with 6520 was used for EGP 120.50 at CARREFOUR EGYPT on 10-DEC-2026.';
    InboxSms sms(String sender, String body) => InboxSms(
        sender: sender,
        body: body,
        receivedAt: '2026-12-10T18:00:00+02:00',
        parts: 1,
        source: 'sms_receiver');
    final event = sms('CIB', body);
    expect(await WalletIngest.book(db, event), isTrue);
    expect(await WalletIngest.book(db, event), isFalse);
    expect(await WalletIngest.book(db, sms('QNB', body)), isFalse);
    expect(
        await WalletIngest.book(
            db, sms('CIB', body.replaceFirst('EGP', 'USD'))),
        isFalse);
    final updated = await service.getAccounts();
    expect(
        updated.singleWhere((r) => r['bank_name'] == 'CIB')['balance'], 879.50);
    expect(
        updated.singleWhere((r) => r['bank_name'] == 'NBE')['balance'], 3000.0);
    expect((await service.getTransactions()).first['account_id'], 42);
    expect(await db.query('sms_receipts'), hasLength(3));
    final backup = await service.exportBackupJson();
    expect(await service.restoreBackupJson(backup), 0);
    expect(await service.getAccounts(), hasLength(2));
    expect(await service.getTransactions(), hasLength(2));
  });
}
