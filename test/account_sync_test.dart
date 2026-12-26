import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/account_sync.dart';
import 'package:smart_bank_tracker_egypt/main.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;
  late DatabaseService db;

  setUp(() async => db = await DatabaseService.openForTesting());
  tearDown(() async => db.closeForTesting());

  Future<int> account(
    String bank,
    String suffix, {
    double balance = 1000,
  }) async {
    await db.createAccount(
      bankName: bank,
      accountType: 'bank_account',
      last4: suffix,
      initialBalance: balance,
    );
    return (await db.getAccounts()).last['id'] as int;
  }

  Future<int> debit(String sender, String suffix, int amount) async {
    final body =
        'تم خصم مبلغ $amount.00 جم من بطاقتك ***$suffix لدى CARREFOUR.';
    expect(await db.processIncomingSms(sender, body), isTrue);
    return (await db.getTransactions()).first['id'] as int;
  }

  Future<double> balance(int id) async =>
      ((await db.getAccounts()).singleWhere((a) => a['id'] == id)['balance']
              as num)
          .toDouble();

  Future<Object?> linked(int id) async => (await db.getTransactions())
      .singleWhere((r) => r['id'] == id)['account_id'];

  test(
    'preview is read-only; apply adjusts once and undo restores both',
    () async {
      final id = await debit('CIB', '6520', 150);
      final cib = await account('CIB', '6520');
      final later = await debit('CIB', '6520', 50);
      final plan = await db.previewAccountSync();
      expect(plan.links, {id: cib});
      expect(plan.accounts.single.balance, 950);
      expect(plan.accounts.single.delta, -150);
      expect(plan.accounts.single.transactionNet, -200);
      expect(plan.accounts.single.proposedBalance, 800);
      expect(await linked(id), isNull);
      expect(await balance(cib), 950);

      final receipt = await db.applyAccountSync(
        plan,
        AccountSyncMode.linkAndAdjust,
      );
      expect(receipt, isNotNull);
      expect(await linked(id), cib);
      expect(await balance(cib), 800);
      expect(calculateCashBalance(await db.getAccounts()), 800);
      expect(
        await db.applyAccountSync(plan, AccountSyncMode.linkAndAdjust),
        isNull,
      );
      final second = await db.previewAccountSync();
      expect(second.links, isEmpty);
      expect(second.balancesChanged, 0);
      await db.applyAccountSync(second, AccountSyncMode.linkAndAdjust);
      expect(await balance(cib), 800);

      expect(await db.undoAccountSync(receipt!), isTrue);
      expect(await balance(cib), 950);
      expect(await linked(id), isNull);
      expect(await linked(later), cib);
      expect(await db.undoAccountSync(receipt), isFalse);
    },
  );

  test(
    'hand-linked, explicitly unlinked, and already-linked rows stay put',
    () async {
      final nbe = await account('NBE', '9876');
      final hand = await debit('CIB', '6520', 100);
      await db.updateTransactionFields(hand, accountId: nbe);
      final cleared = await debit('CIB', '6520', 101);
      await db.updateTransactionFields(cleared, clearAccount: true);
      final cib = await account('CIB', '6520');
      final auto = await debit('CIB', '6520', 102);
      final replacement = await db.replaceAccountWithNewIdentity(
        accountId: cib,
        bankName: 'CIB',
        accountType: 'bank_account',
        last4: '6520',
        balance: 898,
      );
      final pending = await debit('CIB', '9875', 103);
      final eligible = await account('CIB', '9875');
      final plan = await db.previewAccountSync();
      expect(plan.links, {pending: eligible});
      await db.applyAccountSync(plan, AccountSyncMode.linkAndAdjust);
      expect(await linked(hand), nbe);
      expect(await balance(nbe), 900);
      expect(await linked(cleared), isNull);
      expect(await linked(auto), cib);
      expect(await balance(replacement), 898);
      expect(await linked(pending), eligible);
    },
  );

  test('link-only writes no balances; even later edits do not reverse a nonexistent delta', () async {
    final id = await debit('CIB', '6520', 100);
    final cib = await account('CIB', '6520');
    final plan = await db.previewAccountSync();
    final receipt = (await db.applyAccountSync(
      plan,
      AccountSyncMode.linkOnly,
    ))!;
    expect(await linked(id), cib);
    expect(await balance(cib), 1000);
    expect((await db.previewAccountSync()).links, isEmpty);
    expect(await db.undoAccountSync(receipt), isTrue);
    expect(await linked(id), isNull);
    expect(await balance(cib), 1000);
    final again = (await db.applyAccountSync(plan, AccountSyncMode.linkOnly))!;
    await db.updateTransactionFields(id, type: 'credit');
    expect(await balance(cib), 1000);
    expect(await db.undoAccountSync(again), isFalse);
    await db.updateTransactionFields(id, clearAccount: true);
    expect(await balance(cib), 1000);
  });

  test('stale apply and undo cannot overwrite a later account edit', () async {
    final id = await debit('CIB', '6520', 100);
    final cib = await account('CIB', '6520');
    final plan = await db.previewAccountSync();
    await db.updateAccountDetails(
      accountId: cib,
      bankName: 'CIB',
      balance: 1200,
    );
    expect(
      await db.applyAccountSync(plan, AccountSyncMode.linkAndAdjust),
      isNull,
    );
    expect(await linked(id), isNull);
    expect(await balance(cib), 1200);
    final receipt = (await db.applyAccountSync(
      await db.previewAccountSync(),
      AccountSyncMode.linkAndAdjust,
    ))!;
    await db.updateAccountDetails(
      accountId: cib,
      bankName: 'CIB',
      balance: 1300,
    );
    expect(await db.undoAccountSync(receipt), isFalse);
    expect(await linked(id), cib);
    expect(await balance(cib), 1300);
  });

  test(
    'ambiguous, wrong-bank, and unknown sender rows are not guessed',
    () async {
      await debit('CIB', '6520', 100);
      await debit('NBE', '6520', 101);
      await debit('16664', '6520', 102);
      await account('CIB', '6520');
      await account('Commercial International Bank', '6520');
      expect((await db.previewAccountSync()).links, isEmpty);
    },
  );

  test(
    'backup restores both explicit choice and link-only protection',
    () async {
      final id = await debit('CIB', '6520', 100);
      final manual = await debit('CIB', '6520', 101);
      await db.updateTransactionFields(manual, clearAccount: true);
      await account('CIB', '6520');
      await db.applyAccountSync(
        await db.previewAccountSync(),
        AccountSyncMode.linkOnly,
      );
      expect(await linked(id), isNotNull);
      final data = await db.exportBackupJson();
      expect((jsonDecode(data)['transactions'] as List).length, 2);
      final restored = await DatabaseService.openForTesting();
      addTearDown(restored.closeForTesting);
      expect(await restored.restoreBackupJson(data), 2);
      expect((await restored.previewAccountSync()).links, isEmpty);
      final row = (await restored.getTransactions()).singleWhere(
        (row) => row['amount'] == 100,
      );
      await restored.updateTransactionFields(
        row['id'] as int,
        clearAccount: true,
      );
      expect((await restored.getAccounts()).single['balance'], 1000);
    },
  );
}
