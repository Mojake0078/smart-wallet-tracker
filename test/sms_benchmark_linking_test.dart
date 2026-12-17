import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/main.dart';
import 'package:smart_bank_tracker_egypt/monthly_report.dart';
import 'package:smart_bank_tracker_egypt/sms_benchmark_fixtures.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;
  late DatabaseService db;
  setUp(() async {
    db = await DatabaseService.openForTesting();
  });
  tearDown(() async {
    await db.closeForTesting();
  });

  test(
    'benchmark rows link only to sender-specific synthetic accounts',
    () async {
      final result = await DatabaseService.runSmsSimulation([
        for (var i = 1; i <= benchmarkMessageCount; i++) benchmarkSmsAt(i),
      ]);
      expect(result.saved, 900);
      expect(result.rejected, 100);
      expect(result.duplicates, 0);
      expect(result.rows, hasLength(900));
      final idsBySender = <String, Set<int>>{};
      for (final row in result.rows) {
        expect(row['dedupe_key'], startsWith('simulator|'));
        idsBySender
            .putIfAbsent(row['source_sender'] as String, () => <int>{})
            .add(row['account_id'] as int);
      }
      expect(idsBySender, hasLength(benchmarkAccountSuffixes.length));
      expect(idsBySender.values.every((ids) => ids.length == 1), isTrue);
      expect(
        idsBySender.values.expand((ids) => ids).toSet(),
        hasLength(benchmarkAccountSuffixes.length),
      );
      expect(
        result.rows.where(
          (row) => row['source_sender'] == 'nbe' && row['type'] == 'credit',
        ),
        isNotEmpty,
      );
    },
  );

  test(
    'matching live balance, statement input and reports remain untouched',
    () async {
      const message = (
        sender: 'CIB',
        body:
            'Your Credit Card ending with 6520 was used for EGP 1,240.50 at '
            'CARREFOUR EGYPT on 10-12-2026 18:20.',
      );
      await db.addAccount(
        bankName: 'CIB',
        accountType: 'credit_card',
        last4: '6520',
        initialBalance: 100000,
      );
      final int accountId = (await db.getAccounts()).single['id'] as int;
      expect(await db.processIncomingSms(message.sender, message.body), isTrue);
      final accounts = await db.getAccounts();
      final statementRows = await db.transactionsPage(
        accountId: accountId,
        limit: 50,
        offset: 0,
      );
      final reportRows = await db.getTransactions();
      final originalMonthly = buildMonthlyReport(
        reportRows,
        month: DateTime(2026, 12),
      );
      final backup = jsonDecode(await db.exportBackupJson()) as Map;
      expect(statementRows, hasLength(1));
      expect(statementRows.single['account_id'], accountId);
      expect(originalMonthly.transactionCount, 1);

      final individual = await DatabaseService.runSmsSimulation([
        message,
        message,
      ]);
      expect(individual.saved, 1);
      expect(individual.duplicates, 1);
      expect(individual.rows.single['account_id'], isNotNull);
      final benchmark = await db.runMandatory1000SmsBenchmark();
      expect(benchmark['total_tested'], 1000);
      expect(benchmark['saved_new'], 900);
      expect(benchmark['filtered_out'], 100);

      expect(await db.getAccounts(), accounts);
      expect(
        await db.transactionsPage(accountId: accountId, limit: 50, offset: 0),
        statementRows,
      );
      expect(await db.getTransactions(), reportRows);
      expect(
        buildMonthlyReport(
          await db.getTransactions(),
          month: DateTime(2026, 12),
        ).transactionCount,
        1,
      );
      final afterBackup = jsonDecode(await db.exportBackupJson()) as Map;
      expect(afterBackup['transactions'], backup['transactions']);
      expect(await db.reviewSimulatedTransactions().then((r) => r.total), 0);
    },
  );
}
