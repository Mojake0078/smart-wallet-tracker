import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/tracks/budgets/budget_rules.dart';
import 'package:smart_bank_tracker_egypt/fee_link.dart';
import 'package:smart_bank_tracker_egypt/main.dart';
import 'package:smart_bank_tracker_egypt/money_format.dart';
import 'package:smart_bank_tracker_egypt/money_storage.dart';
import 'package:smart_bank_tracker_egypt/piastres.dart';
import 'package:smart_bank_tracker_egypt/tracks/data/recon.dart';
import 'package:smart_bank_tracker_egypt/tracks/ingest_a/ledger_writer.dart';
import 'package:smart_bank_tracker_egypt/sms_inbox.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

const _at = '2026-12-17T12:00:00.000';

Future<Database> _v19(String path, {bool obligations = false}) =>
    databaseFactory.openDatabase(
      path,
      options: OpenDatabaseOptions(
        version: 19,
        onCreate: (db, _) async {
          // Core DDL exported from the exact 1.12.0 tag (4a4a2c3). The ORA
          // integration has identical core DDL plus lazy tables from 0dd9660.
          for (final String name in <String>[
            'schema_v19_1_12.sql',
            if (obligations) 'schema_v19_ora_obligations.sql',
          ]) {
            final String sql = File('test/fixtures/$name').readAsStringSync();
            for (final String statement in sql.trim().split('\n\n')) {
              await db.execute(statement);
            }
          }
        },
      ),
    );

Map<String, Object?> _account(String last4, Object balance, [double? limit]) =>
    {
      'bank_name': 'CIB',
      'account_type': 'bank_account',
      'last4': last4,
      'balance': balance,
      'credit_limit': limit,
    };

Map<String, Object?> _tx(Object amount, String key, {int? account}) => {
  'account_id': account,
  'title': 'CARREFOUR',
  'type': 'debit',
  'amount': amount,
  'category': 'food',
  'raw_sms': 'sample',
  'created_at': _at,
  'dedupe_key': key,
};

void main() {
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  test(
    'offline drafts and reconciliation snapshots read legacy pounds, write piastres',
    () {
      final LedgerEntry entry = LedgerEntry.fromJson({
        'title': 'Sample',
        'type': 'debit',
        'amount': 1.005,
        'category': 'food',
        'date': _at,
      })!;
      expect(entry.amount, 1.01);
      expect(entry.toJson()['amount_piastres'], 101);
      expect(entry.toJson().containsKey('amount'), isFalse);
      expect(LedgerEntry.fromJson(entry.toJson())!.amount, 1.01);
      final OraReconEntry recon = OraReconEntry.fromJson({
        'at': _at,
        'account_id': 1,
        'app_balance': .30,
        'statement_balance': .31,
      })!;
      expect(recon.difference, .01);
      expect(recon.toJson()['app_balance_piastres'], 30);
      expect(recon.toJson()['statement_balance_piastres'], 31);
      expect(OraReconEntry.fromJson(recon.toJson())!.difference, .01);
    },
  );

  test('decimal ties, sign, grouping and native integer formatting', () {
    expect(
      [
        0.005,
        1.005,
        1234.565,
        -1234.565,
        -0.005,
        0,
        25.50,
      ].map(piastresFromPounds),
      [1, 101, 123457, -123457, -1, 0, 2550],
    );
    expect(piastresFromPounds(0.1 + 0.2), 30);
    expect(formatPiastres(2550), '25.50 ج.م');
    expect(formatPiastres(-123457, withCurrency: false),
        '\u2066\u22121,234.57\u2069');
    expect(formatPiastres(1, showPlus: true), '\u2066+0.01\u2069 ج.م');
    expect(formatMoney(25.50), formatPiastres(2550));
    expect(formatMoney(1234.565), '1,234.57 ج.م');
  });

  test(
    'in-place v19 upgrade rounds every money column once, retaining data and schema',
    () async {
      final Directory dir = Directory.systemTemp.createTempSync();
      addTearDown(() => dir.deleteSync(recursive: true));
      final String path = '${dir.path}/v19.db';
      final Database v19 = await _v19(path, obligations: true);
      final int account = await v19.insert(
        'accounts',
        _account('1234', 1234.565, 0.005),
      );
      await v19.insert('accounts', _account('2345', -0.005));
      await v19.insert('accounts', _account('3456', 0));
      final int tx = await v19.insert('transactions', _tx(25.50, 'existing'));
      await v19.insert('simulator_transactions', {
        'transaction_id': tx,
        'ever_linked': 0,
      });
      final int deleted = await v19.insert(
        'transactions',
        _tx(0.01, 'already-deleted'),
      );
      await v19.delete('transactions', where: 'id = ?', whereArgs: [deleted]);
      final Map<String, Map<String, Object?>> tracked = {
        'category_budgets': {'category_id': 'food', 'monthly_limit': .005},
        'subscriptions': {
          'label': 'Sample',
          'merchant_key': 'sample',
          'amount': -1234.565,
          'cadence_days': 30,
          'created_at': _at,
        },
        'subscription_charges': {
          'subscription_id': 1,
          'transaction_id': tx,
          'amount': 25.50,
          'expected_amount': .005,
          'status': 'matched',
          'charged_at': _at,
          'created_at': _at,
        },
        'instalment_plans': {
          'provider_name': 'Sample',
          'provider_mark': 'S',
          'monthly_amount': .005,
          'purchase_price': 1234.565,
          'down_payment': 0,
          'financed_amount': 1234.565,
          'instalment_count': 1,
          'rate_percent': 9.875,
          'start_date': _at,
          'created_at': _at,
        },
        'instalment_payments': {
          'plan_id': 1,
          'instalment_index': 1,
          'paid_at': _at,
          'amount': .005,
        },
        'ora_obligation_marks': {
          'kind': 'subscription',
          'source_id': 1,
          'period_key': 'test',
          'amount': .005,
          'paid_at': _at,
        },
        'ora_card_terms': {'account_id': account, 'minimum_due': 1234.565},
        'ora_gameyas': {
          'name': 'Sample',
          'share_amount': 1234.565,
          'monthly_day': 12,
          'start_month': _at,
          'admin_name': 'Sample',
          'created_at': _at,
        },
        'ora_loans': {
          'person': 'Sample',
          'principal': 1234.565,
          'my_share': .005,
          'opened_at': _at,
        },
        'ora_loan_events': {
          'loan_id': 1,
          'kind': 'payment',
          'amount': .005,
          'at': _at,
        },
        'ora_splits': {
          'title': 'Sample',
          'total': 1234.565,
          'payer': 'Sample',
          'reference': 'test',
          'created_at': _at,
        },
        'ora_split_shares': {
          'split_id': 1,
          'person': 'Sample',
          'amount': 1234.565,
        },
      };
      for (final entry in tracked.entries) {
        await v19.insert(entry.key, entry.value);
      }
      await v19.insert('app_meta', {'key': 'kept', 'value': 'value'});
      await v19.close();

      final DatabaseService service = await DatabaseService.openForTesting(
        path: path,
      );
      addTearDown(service.closeForTesting);
      final Database current = await service.database;
      expect(await current.getVersion(), 20);
      expect(
        (await current.query(
          'accounts',
          orderBy: 'id',
        )).map((r) => r['balance']),
        [123457, -1, 0],
      );
      expect(
        (await current.query(
          'accounts',
          orderBy: 'id',
        )).map((r) => r['credit_limit']),
        [1, null, null],
      );
      expect((await current.query('transactions')).single['amount'], 2550);
      expect((await service.getTransactions()).single['amount'], 25.50);
      expect(await service.readMeta('kept'), 'value');
      final Map<num, int> expected = {
        .005: 1,
        1234.565: 123457,
        -1234.565: -123457,
        25.50: 2550,
        0: 0,
      };
      for (final entry in tracked.entries) {
        final row = (await current.query(entry.key)).single;
        final money = ledgerMoneyColumns[entry.key]!;
        final schema = await current.rawQuery(
          'PRAGMA table_info(${entry.key})',
        );
        for (final field in entry.value.entries) {
          if (money.contains(field.key)) {
            expect(
              row[field.key],
              isA<int>(),
              reason: '${entry.key}.${field.key}',
            );
            expect(row[field.key], expected[field.value]);
            expect(
              schema.singleWhere((r) => r['name'] == field.key)['type'],
              'INTEGER',
            );
          } else {
            expect(
              row[field.key],
              field.value,
              reason: '${entry.key}.${field.key}',
            );
          }
        }
      }
      expect(
        (await current.rawQuery(
          'PRAGMA index_list(subscription_charges)',
        )).map((row) => row['name']),
        contains('subscription_charges_sub'),
      );
      expect(
        (await current.rawQuery(
          'PRAGMA index_list(instalment_payments)',
        )).map((row) => row['name']),
        contains('instalment_payments_plan'),
      );
      await expectLater(
        current.insert('transactions', _tx(1, 'existing')),
        throwsA(isA<DatabaseException>()),
      );
      await expectLater(
        current.insert('transactions', _tx(0.5, 'wrong-unit')),
        throwsA(isA<DatabaseException>()),
      );
      final int inserted = await current.insert('transactions', _tx(1, 'new'));
      expect(inserted, greaterThan(deleted));
      expect(
        (await current.query('simulator_transactions')).single['ever_linked'],
        0,
      );
      await current.update(
        'transactions',
        {'account_id': account},
        where: 'id = ?',
        whereArgs: [tx],
      );
      expect(
        (await current.query('simulator_transactions')).single['ever_linked'],
        1,
      );
      await current.delete('transactions', where: 'id = ?', whereArgs: [tx]);
      expect(await current.query('simulator_transactions'), isEmpty);
      expect(
        (await current.rawQuery('PRAGMA integrity_check')).single.values.single,
        'ok',
      );
      await service.closeForTesting();
      final DatabaseService reopened = await DatabaseService.openForTesting(
        path: path,
      );
      addTearDown(reopened.closeForTesting);
      expect(
        (await (await reopened.database).query(
          'accounts',
          orderBy: 'id',
        )).first['balance'],
        123457,
      );
    },
  );

  test(
    'unchanged 1.12.0 schema migrates a ledger across multiple copy batches',
    () async {
      final Directory dir = Directory.systemTemp.createTempSync();
      addTearDown(() => dir.deleteSync(recursive: true));
      final String path = '${dir.path}/test-menu-1.12.0.db';
      final Database old = await _v19(path);
      final int account = await old.insert('accounts', _account('1234', -.005));
      final Batch batch = old.batch();
      for (int i = 0; i < 1101; i++) {
        batch.insert(
          'transactions',
          _tx(25.505, 'transaction-$i', account: account),
        );
      }
      await batch.commit(noResult: true);
      await old.close();

      final DatabaseService service = await DatabaseService.openForTesting(
        path: path,
      );
      addTearDown(service.closeForTesting);
      final Database upgraded = await service.database;
      expect(await upgraded.getVersion(), 20);
      expect((await upgraded.query('accounts')).single['balance'], -1);
      expect(
        (await upgraded.rawQuery(
          'SELECT COUNT(*) AS count, SUM(amount) AS piastres, '
          'MIN(account_id) AS account_id FROM transactions',
        )).single,
        {'count': 1101, 'piastres': 2808651, 'account_id': account},
      );
      expect(
        (await upgraded.rawQuery(
          'PRAGMA integrity_check',
        )).single.values.single,
        'ok',
      );
    },
  );

  test('failure rolls back all tables and leaves v19 recoverable', () async {
    final Directory dir = Directory.systemTemp.createTempSync();
    addTearDown(() => dir.deleteSync(recursive: true));
    final String path = '${dir.path}/rollback.db';
    final Database old = await _v19(path);
    await old.insert('accounts', _account('1234', 25.50));
    await old.insert('transactions', _tx('unreadable', 'bad'));
    await old.close();
    await expectLater(
      DatabaseService.openForTesting(path: path),
      throwsA(anything),
    );
    final Database reopened = await _v19(path);
    addTearDown(reopened.close);
    expect(await reopened.getVersion(), 19);
    expect((await reopened.query('accounts')).single['balance'], 25.50);
    expect(
      (await reopened.query('transactions')).single['amount'],
      'unreadable',
    );
  });

  test(
    'fractional SMS credits and debits, wallet pair and backup roundtrip',
    () async {
      final DatabaseService svc = await DatabaseService.openForTesting();
      addTearDown(svc.closeForTesting);
      await svc.addAccount(
        bankName: 'CIB',
        accountType: 'debit_card',
        last4: '7788',
        initialBalance: 25.50,
      );
      await svc.addAccount(
        bankName: 'VF-Cash',
        accountType: 'wallet',
        last4: '5678',
        initialBalance: 0.10,
      );
      final DateTime t = DateTime.parse(_at);
      const deposit = 'تم إضافة مبلغ EGP 0.10 إلى حسابك # ******7788';
      const charge = 'تم خصم مبلغ 0.01 جم من بطاقتك ***7788 لدى CARREFOUR';
      for (int i = 0; i < 20; i++) {
        expect(
          await svc.importSms(
            'CIB',
            deposit,
            receivedAt: t.add(Duration(minutes: i * 2)),
          ),
          InboxImportOutcome.saved,
        );
        expect(
          await svc.importSms(
            'CIB',
            charge,
            receivedAt: t.add(Duration(minutes: i * 2)),
          ),
          InboxImportOutcome.saved,
        );
      }
      const transfer =
          'تم شحن محفظتك بمبلغ 0.30 جنيه من بطاقة ***7788. '
          'رصيدك الحالي في فودافون كاش هو 0.40 جنيه.';
      expect(
        await svc.importSms('VF-Cash', transfer, receivedAt: t),
        InboxImportOutcome.saved,
      );
      expect(
        await svc.importSms('VF-Cash', transfer, receivedAt: t),
        InboxImportOutcome.duplicate,
      );
      final Database raw = await svc.database;
      final transfers = await raw.query(
        'transactions',
        where: "type = 'transfer'",
      );
      expect(transfers.map((row) => row['amount']).toList(), [30, 30]);
      expect(transfers.map((row) => row['account_id']).toSet(), hasLength(2));
      final balances = await raw.query('accounts', orderBy: 'id');
      expect(balances.map((row) => row['balance']).toList(), [2700, 40]);
      expect(await svc.transactionsSearchTotals(), {
        'debit': .20,
        'credit': 2.0,
        'transfer': .60,
      });
      final String backup = await svc.exportBackupJson();
      expect((jsonDecode(backup)['accounts'] as List).first['balance'], 27.00);
      final DatabaseService target = await DatabaseService.openForTesting();
      addTearDown(target.closeForTesting);
      expect(await target.restoreBackupJson(backup), 42);
      expect(await target.restoreBackupJson(backup), 0);
      expect(
        (await (await target.database).query(
          'accounts',
          orderBy: 'id',
        )).map((row) => row['balance']).toList(),
        [2700, 40],
      );
    },
  );

  test(
    'fee pairing at the exact ratio and budget never cross on float noise',
    () async {
      final transfer = {
        'id': 1,
        'type': 'debit',
        'category': 'transfers',
        'title': 'instapay transfer',
        'received_at': _at,
        'amount': .60,
      };
      final fee = {
        'id': 2,
        'type': 'debit',
        'category': 'bank_fees',
        'title': 'transfer fee',
        'received_at': _at,
        'amount': .03,
      };
      expect(linkTransferFees([transfer, fee]), {2: 1});
      expect(
        linkTransferFees([
          transfer,
          {...fee, 'amount': .04},
        ]),
        isEmpty,
      );

      final DatabaseService svc = await DatabaseService.openForTesting();
      addTearDown(svc.closeForTesting);
      await svc.setCategoryBudget('food', .30);
      final Database raw = await svc.database;
      expect((await raw.query('category_budgets')).single['monthly_limit'], 30);
      await raw.insert('transactions', _tx(10, 'food-1'));
      await raw.insert('transactions', _tx(20, 'food-2'));
      List<BudgetRow> status(
        List<BudgetLimit> budgets,
        List<Map<String, dynamic>> txs,
      ) => budgetRows(budgets, txs, now: DateTime.parse(_at));
      final budgets = await svc.getCategoryBudgets();
      final exact = status(budgets, await svc.getTransactions()).single;
      expect(exact.spentOwn, .30);
      expect(exact.remainingPiastres, 0);
      expect(exact.over, isFalse);
      await raw.insert('transactions', _tx(1, 'food-3'));
      final over = status(budgets, await svc.getTransactions()).single;
      expect(over.remaining, -.01);
      expect(over.over, isTrue);
    },
  );
}
