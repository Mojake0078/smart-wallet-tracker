import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/main.dart';
import 'package:smart_bank_tracker_egypt/monthly_report.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

const _sms =
    'تم خصم مبلغ 120.00 جم من حسابك ***6520 لدى UBER '
    'بتاريخ 10/12/2026 الساعة 18:20.';

Future<int> _insertLegacy(
  Database raw, {
  required String key,
  int? accountId,
  bool tag = true,
}) async {
  const timestamp = '2026-12-10T18:20:00.000';
  final id = await raw.insert('transactions', {
    'account_id': accountId,
    'title': 'UBER',
    'type': 'debit',
    'amount': 120.0,
    'category': 'مواصلات ووقود',
    'raw_sms': _sms,
    'source_sender': 'cib',
    'received_at': timestamp,
    'dedupe_key': key,
    'created_at': timestamp,
  });
  if (tag) {
    await raw.insert('simulator_transactions', {
      'transaction_id': id,
      'ever_linked': accountId == null ? 0 : 1,
    });
  }
  return id;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  test(
    'legacy simulator rows remain reviewable but do not enter finance reads',
    () async {
      final db = await DatabaseService.openForTesting();
      addTearDown(db.closeForTesting);
      await db.createAccount(
        bankName: 'CIB',
        last4: '6520',
        accountType: 'bank_account',
        initialBalance: 1000,
      );
      final raw = await db.database;
      final accountId = (await db.getAccounts()).single['id'] as int;
      final tagged = await _insertLegacy(
        raw,
        key: 'tag-only',
        accountId: accountId,
      );
      // Older wallet transfers left only the simulator namespace, no tag record.
      final namespaced = await _insertLegacy(
        raw,
        key: 'simulator|only',
        tag: false,
      );
      expect(await db.getTransactions(), isEmpty);
      expect(await db.loadUnlinkedTransactions().then((s) => s.rows), isEmpty);
      expect(await db.previewAccountSync().then((p) => p.links), isEmpty);
      expect(await db.transactionsSearchTotals(), {
        'debit': 0.0,
        'credit': 0.0,
        'transfer': 0.0,
      });
      expect(await db.linkedTotals(), {'income': 0.0, 'expense': 0.0});
      expect(
        await db.transactionsPage(accountId: accountId, limit: 10, offset: 0),
        isEmpty,
      );
      expect(await db.transactionsSince(DateTime(2026, 12)), isEmpty);
      expect(await db.transactionMonths(), isEmpty);
      expect((await db.reviewSimulatedTransactions()).rows.map((r) => r.id), [
        tagged,
        namespaced,
      ]);
      expect(
        (await db.rawMessagesForExport()).every((r) => r.simulated),
        isTrue,
      );
      // A stale live edit cannot attach a legacy simulator row or move the balance.
      await db.updateTransactionFields(namespaced, accountId: accountId);
      expect((await db.getAccounts()).single['balance'], 1000);

      // Matching text and timestamp are not enough to mark a real import duplicate.
      expect(await db.processIncomingSms('CIB', _sms), isTrue);
      expect((await db.getAccounts()).single['balance'], 880);
      final real = (await db.getTransactions()).single;
      expect(real['account_id'], accountId);
      expect((await db.transactionsSearchTotals())['debit'], 120);
      expect(
        buildMonthlyReport([real], month: DateTime(2026, 12)).transactionCount,
        1,
      );
      expect((await db.reviewSimulatedTransactions()).total, 2);
      expect(await raw.query('transactions'), hasLength(3));
    },
  );

  test(
    'only proven never-linked legacy simulator rows are eligible for cleanup',
    () async {
      final db = await DatabaseService.openForTesting();
      addTearDown(db.closeForTesting);
      await db.createAccount(
        bankName: 'CIB',
        last4: '6520',
        accountType: 'bank_account',
        initialBalance: 1000,
      );
      final raw = await db.database;
      expect(await db.processIncomingSms('CIB', _sms), isTrue);
      final real = (await db.getTransactions()).single;
      final transient = await _insertLegacy(
        raw,
        key: 'simulator|about-to-link',
      );
      final removable = await _insertLegacy(raw, key: 'simulator|never-linked');
      final preview = await db.previewSimulatorCleanup();
      expect(preview.ids, [transient, removable]);
      expect(preview.retained, 0);

      // Reproduce a link persisted by old code; the DB trigger retains proof.
      await raw.update(
        'transactions',
        {'account_id': real['account_id']},
        where: 'id = ?',
        whereArgs: [transient],
      );
      await raw.update(
        'transactions',
        {'account_id': null},
        where: 'id = ?',
        whereArgs: [transient],
      );
      expect(await db.applySimulatorCleanup(preview), isNull);
      final confirmed = await db.previewSimulatorCleanup();
      expect(confirmed.ids, [removable]);
      expect(confirmed.retained, 1);
      final accounts = await db.getAccounts();
      expect(await db.applySimulatorCleanup(confirmed), 1);
      expect(await db.getAccounts(), accounts);
      expect(await db.getTransactions(), [real]);
      expect(
        (await db.reviewSimulatedTransactions()).rows.single.id,
        transient,
      );
      expect(await db.applySimulatorCleanup(confirmed), isNull);
    },
  );
}
