// بند ٣٠ — نفس تحقق الاستعادة على بيانات كبيرة، بس على جهاز/محاكي فعلي.
//
// بيشتغل بأمر:
//   flutter test integration_test/restore_large_test.dart -d <device>
// وبيسيب سطر RESULT_RESTORE_LARGE في اللوج عشان CI يقدر يقراه.
import 'dart:io';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:smart_bank_tracker_egypt/main.dart';
import 'package:smart_bank_tracker_egypt/piastres.dart';
import 'package:sqflite/sqflite.dart';

const int kRows = 20000;
const int kAccounts = 3;

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('restore $kRows rows on the device keeps every row and total',
      (WidgetTester tester) async {
    final DatabaseService db = DatabaseService.instance;
    final Stopwatch clock = Stopwatch()..start();

    await tester.runAsync(() async {
      await db.clearAllForTesting();
      final Database database = await db.database;

      for (int i = 0; i < kAccounts; i++) {
        await db.addAccount(
          bankName: 'بنك ${i + 1}',
          accountType: 'bank_account',
          last4: '80$i',
          initialBalance: 10000,
        );
      }
      final List<Map<String, dynamic>> accounts = await db.getAccounts();
      final List<int> ids = accounts.map((a) => a['id'] as int).toList();

      final Stopwatch seeding = Stopwatch()..start();
      const int chunk = 1000;
      for (int start = 0; start < kRows; start += chunk) {
        final Batch batch = database.batch();
        for (int i = start; i < start + chunk && i < kRows; i++) {
          batch.insert('transactions', <String, Object?>{
            'account_id': ids[i % kAccounts],
            'title': 'متجر ${i % 97}',
            'type': i % 7 == 0 ? 'credit' : 'debit',
            'amount': ((i % 500) + 1) * 100,
            'category': 'مصاريف عامة',
            'raw_sms': 'رسالة رقم $i بمبلغ ${(i % 500) + 1} جم',
            'source_sender': 'nbe',
            'received_at': DateTime.utc(2026, 1, 1)
                .add(Duration(minutes: i))
                .toIso8601String(),
            'dedupe_key': 'device|$i',
            'created_at': DateTime.utc(2026, 12, 19).toIso8601String(),
            'manual_account_choice': 0,
            'sync_balance_excluded': 0,
          });
        }
        await batch.commit(noResult: true);
      }
      seeding.stop();

      final Map<int, int> counts = <int, int>{};
      final Map<int, int> totals = <int, int>{};
      for (final Map<String, Object?> row in await database.rawQuery(
        'SELECT account_id, COUNT(*) AS n, SUM(amount) AS total '
        'FROM transactions GROUP BY account_id',
      )) {
        final int id = row['account_id'] as int;
        counts[id] = (row['n'] as num).toInt();
        totals[id] = (row['total'] as num).toInt();
      }
      final int rowsBefore = counts.values.fold(0, (int a, int b) => a + b);

      final Random random = Random(20261219);
      final Set<String> sampleKeys = <String>{
        for (int i = 0; i < 40; i++) 'device|${random.nextInt(kRows)}',
      };
      Future<Map<String, String>> sample() async {
        final String inList =
            List<String>.filled(sampleKeys.length, '?').join(',');
        return <String, String>{
          for (final Map<String, Object?> row in await database.rawQuery(
            'SELECT dedupe_key, account_id, title, type, amount, received_at '
            'FROM transactions WHERE dedupe_key IN ($inList)',
            sampleKeys.toList(),
          ))
            row['dedupe_key'] as String:
                '${row['account_id']}|${row['title']}|${row['type']}|'
                    '${row['amount']}|${row['received_at']}',
        };
      }

      final Map<String, String> before = await sample();
      final List<Map<String, dynamic>> balancesBefore = await db.getAccounts();

      final Stopwatch exportClock = Stopwatch()..start();
      final String backup = await db.exportBackupJson();
      exportClock.stop();
      final File file =
          File('${Directory.systemTemp.path}/swt-device-large-backup.json');
      await file.writeAsString(backup);

      await database.delete('transactions');

      final Stopwatch restoreClock = Stopwatch()..start();
      final int restored = await db.restoreBackupJson(file.readAsStringSync());
      restoreClock.stop();

      final Map<int, int> countsAfter = <int, int>{};
      final Map<int, int> totalsAfter = <int, int>{};
      for (final Map<String, Object?> row in await database.rawQuery(
        'SELECT account_id, COUNT(*) AS n, SUM(amount) AS total '
        'FROM transactions GROUP BY account_id',
      )) {
        final int id = row['account_id'] as int;
        countsAfter[id] = (row['n'] as num).toInt();
        totalsAfter[id] = (row['total'] as num).toInt();
      }
      final Map<String, String> after = await sample();
      final List<Map<String, dynamic>> balancesAfter = await db.getAccounts();

      int movedBalances = 0;
      for (final Map<String, dynamic> account in balancesBefore) {
        final Map<String, dynamic> same =
            balancesAfter.singleWhere((a) => a['id'] == account['id']);
        if (piastresFromPounds((same['balance'] as num).toDouble()) !=
            piastresFromPounds((account['balance'] as num).toDouble())) {
          movedBalances++;
        }
      }
      final List<Map<String, Object?>> repeated = await database.rawQuery(
        'SELECT dedupe_key FROM transactions GROUP BY dedupe_key '
        'HAVING COUNT(*) > 1',
      );

      final bool ok = rowsBefore == kRows &&
          restored == kRows &&
          countsAfter.toString() == counts.toString() &&
          totalsAfter.toString() == totals.toString() &&
          before.toString() == after.toString() &&
          movedBalances == 0 &&
          repeated.isEmpty;

      // ignore: avoid_print
      print('RESULT_RESTORE_LARGE >>> ok=$ok rows=$rowsBefore restored=$restored '
          'counts=$counts after=$countsAfter totals_match=${totalsAfter.toString() == totals.toString()} '
          'sample_match=${before.toString() == after.toString()} '
          'moved_balances=$movedBalances dup_keys=${repeated.length} '
          'seed_ms=${seeding.elapsedMilliseconds} '
          'export_ms=${exportClock.elapsedMilliseconds} '
          'restore_ms=${restoreClock.elapsedMilliseconds} '
          'backup_bytes=${file.lengthSync()} total_ms=${clock.elapsedMilliseconds}');

      expect(ok, isTrue,
          reason: 'الاستعادة على الجهاز مش سليمة — الأرقام في RESULT_RESTORE_LARGE');
    });
  }, timeout: const Timeout(Duration(minutes: 12)));
}
