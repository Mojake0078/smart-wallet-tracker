import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/main.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;
  late DatabaseService db;
  setUp(() async {
    db = await DatabaseService.openForTesting();
    await db.createAccount(
      bankName: 'CIB',
      accountType: 'bank_account',
      last4: '6520',
      initialBalance: 1000,
    );
    await db.processIncomingSms(
      '16664',
      'تم خصم مبلغ 100 جم من بطاقتك ***6520 لدى STORE.',
    );
    await db.processIncomingSms(
      'Unknown',
      'تم خصم مبلغ 200 جم من بطاقتك ***6520 لدى SHOP.',
    );
  });
  tearDown(() async => db.closeForTesting());

  Future<num> balance() async =>
      (await db.getAccounts()).single['balance'] as num;

  test('bulk manual choice applies once and the existing unlink path reverses its effect', () async {
    final before = await db.loadUnlinkedTransactions();
    expect(before.rows, hasLength(2));
    expect((await db.previewAccountSync()).links, isEmpty);
    final receipt = await db.assignUnlinkedTransactions(
      before.rows,
      before.accounts.single,
    );
    expect(receipt, isNotNull);
    expect(await balance(), 700);
    expect((await db.loadUnlinkedTransactions()).rows, isEmpty);
    expect(
      await db.assignUnlinkedTransactions(before.rows, before.accounts.single),
      isNull,
    );
    expect(await balance(), 700);
    final row = before.rows.first;
    final amount = row['amount'] as num;
    await db.updateTransactionFields(row['id'] as int, clearAccount: true);
    expect(await balance(), 700 + amount);
    expect((await db.loadUnlinkedTransactions()).rows.single['id'], row['id']);
    expect(await db.undoManualAssignment(receipt!), isFalse);
  });

  test(
    'undo restores exact rows and balance; a later balance edit blocks undo',
    () async {
      final before = await db.loadUnlinkedTransactions();
      final account = before.accounts.single;
      final receipt = (await db.assignUnlinkedTransactions(
        before.rows,
        account,
      ))!;
      expect(await db.undoManualAssignment(receipt), isTrue);
      expect((await db.loadUnlinkedTransactions()).rows, before.rows);
      expect(await balance(), 1000);
      final second = (await db.assignUnlinkedTransactions(
        before.rows,
        account,
      ))!;
      await db.updateAccountDetails(
        accountId: account['id'] as int,
        bankName: 'CIB',
        balance: 1200,
      );
      expect(await db.undoManualAssignment(second), isFalse);
      expect(await balance(), 1200);
    },
  );

  test(
    'keep unlinked survives future sync and undo resets that choice',
    () async {
      await db.processIncomingSms(
        'CIB',
        'تم خصم مبلغ 10 جم من بطاقتك ***8888 لدى STORE.',
      );
      await db.createAccount(
        bankName: 'CIB',
        accountType: 'bank_account',
        last4: '8888',
        initialBalance: 90,
      );
      final before = await db.loadUnlinkedTransactions();
      final row = before.rows.singleWhere((row) => row['amount'] == 10);
      expect((await db.previewAccountSync()).links.keys, contains(row['id']));
      final receipt = (await db.assignUnlinkedTransactions([row], null))!;
      expect((await db.previewAccountSync()).links, isEmpty);
      expect((await db.loadUnlinkedTransactions()).rows, hasLength(3));
      expect(await db.undoManualAssignment(receipt), isTrue);
      expect((await db.previewAccountSync()).links.keys, contains(row['id']));
    },
  );

  test('one stale row aborts the whole batch before balances change', () async {
    final before = await db.loadUnlinkedTransactions();
    await db.updateTransactionFields(
      before.rows.last['id'] as int,
      title: 'Edited',
    );
    expect(
      await db.assignUnlinkedTransactions(before.rows, before.accounts.single),
      isNull,
    );
    expect((await db.loadUnlinkedTransactions()).rows, hasLength(2));
    expect(await balance(), 1000);
  });
}
