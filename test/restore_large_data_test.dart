// بند ٣٠ — التحقق من سلامة الاستعادة على بيانات كبيرة.
//
// ٥٠٬٠٠٠ معاملة على ٣ حسابات: نسخة على ملف، مسح، استعادة، ومقارنة العدد
// والمجموع لكل حساب وصفوف عشوائية بمفتاحها. الجزء بتاع «على جهاز فعلي» في
// integration_test/restore_large_test.dart على المحاكي.
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/main.dart';
import 'package:smart_bank_tracker_egypt/money_storage.dart';
import 'package:smart_bank_tracker_egypt/piastres.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'db_isolation.dart';

const int kRows = 50000;
const int kAccounts = 3;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;
  setUpAll(isolateTestDatabases);

  final db = DatabaseService.instance;

  test('restore of $kRows rows keeps every row and every account total', () async {
    await db.clearAllForTesting();
    final Database database = await db.database;

    final List<int> accountIds = <int>[];
    for (int i = 0; i < kAccounts; i++) {
      await db.addAccount(
        bankName: 'بنك ${i + 1}',
        accountType: 'bank_account',
        last4: '70$i',
        initialBalance: 10000,
      );
    }
    final List<Map<String, dynamic>> accounts = await db.getAccounts();
    accountIds.addAll(accounts.map((a) => a['id'] as int));

    // ٥٠ ألف صف في دفعات: نفس أعمدة المعاملة اللي الاستيراد بيكتبها.
    final Stopwatch seeding = Stopwatch()..start();
    const int chunk = 2000;
    for (int start = 0; start < kRows; start += chunk) {
      final Batch batch = database.batch();
      for (int i = start; i < start + chunk && i < kRows; i++) {
        batch.insert('transactions', <String, Object?>{
          'account_id': accountIds[i % kAccounts],
          'title': 'متجر ${i % 97}',
          'type': i % 7 == 0 ? 'credit' : 'debit',
          'amount': ((i % 500) + 1) * 100,
          'category': 'مصاريف عامة',
          'raw_sms': 'رسالة رقم $i بمبلغ ${(i % 500) + 1} جم',
          'source_sender': 'nbe',
          'received_at': DateTime.utc(
            2026,
            1,
            1,
          ).add(Duration(minutes: i)).toIso8601String(),
          'dedupe_key': 'bulk|$i',
          'created_at': DateTime.utc(2026, 12, 19).toIso8601String(),
          'manual_account_choice': 0,
          'sync_balance_excluded': 0,
        });
      }
      await batch.commit(noResult: true);
    }
    seeding.stop();

    final Map<int, int> totals = <int, int>{};
    final Map<int, int> counts = <int, int>{};
    for (final Map<String, Object?> row in await database.rawQuery(
      'SELECT account_id, COUNT(*) AS n, SUM(amount) AS total '
      'FROM transactions GROUP BY account_id',
    )) {
      final int id = row['account_id'] as int;
      counts[id] = (row['n'] as num).toInt();
      totals[id] = (row['total'] as num).toInt();
    }
    expect(counts.values.fold(0, (int a, int b) => a + b), kRows);

    // صفوف عشوائية بتتار بمفتاحها للمقارنة بعد الاستعادة.
    final Random random = Random(20261219);
    final Set<String> sampleKeys = <String>{
      for (int i = 0; i < 40; i++) 'bulk|${random.nextInt(kRows)}',
    };
    final Map<String, String> sampleBefore = <String, String>{
      for (final Map<String, Object?> row in await database.rawQuery(
        'SELECT dedupe_key, account_id, title, type, amount, received_at '
        'FROM transactions WHERE dedupe_key IN '
        '(${List<String>.filled(sampleKeys.length, '?').join(',')})',
        sampleKeys.toList(),
      ))
        row['dedupe_key'] as String: jsonEncode(row),
    };

    final List<Map<String, dynamic>> balancesBefore = await db.getAccounts();

    final Stopwatch exportClock = Stopwatch()..start();
    final String backup = await db.exportBackupJson();
    exportClock.stop();
    final File file = File(
      '${Directory.systemTemp.path}/swt-large-backup.json',
    );
    await file.writeAsString(backup);
    addTearDown(() async {
      if (file.existsSync()) await file.delete();
    });

    // إعادة تثبيت: المعاملات بتتمسح والحسابات بتفضل (زي مسح البيانات).
    await database.delete('transactions');
    expect((await db.getTransactions()), isEmpty);

    final Stopwatch restoreClock = Stopwatch()..start();
    final int restored = await db.restoreBackupJson(file.readAsStringSync());
    restoreClock.stop();

    expect(restored, kRows, reason: 'الاستعادة ما رجّعتش كل الصفوف');

    final Map<int, int> totalsAfter = <int, int>{};
    final Map<int, int> countsAfter = <int, int>{};
    for (final Map<String, Object?> row in await database.rawQuery(
      'SELECT account_id, COUNT(*) AS n, SUM(amount) AS total '
      'FROM transactions GROUP BY account_id',
    )) {
      final int id = row['account_id'] as int;
      countsAfter[id] = (row['n'] as num).toInt();
      totalsAfter[id] = (row['total'] as num).toInt();
    }
    expect(countsAfter, counts, reason: 'عدد الصفوف لكل حساب اتغير');
    expect(totalsAfter, totals, reason: 'مجموع المبالغ لكل حساب اتغير');

    final Map<String, String> sampleAfter = <String, String>{
      for (final Map<String, Object?> row in await database.rawQuery(
        'SELECT dedupe_key, account_id, title, type, amount, received_at '
        'FROM transactions WHERE dedupe_key IN '
        '(${List<String>.filled(sampleKeys.length, '?').join(',')})',
        sampleKeys.toList(),
      ))
        row['dedupe_key'] as String: jsonEncode(row),
    };
    expect(sampleAfter, sampleBefore, reason: 'صف من العينة رجع مختلف');

    // الرصيد مابيتلمسش في الاستعادة.
    final List<Map<String, dynamic>> balancesAfter = await db.getAccounts();
    for (final Map<String, dynamic> account in balancesBefore) {
      final Map<String, dynamic> same = balancesAfter.singleWhere(
        (a) => a['id'] == account['id'],
      );
      expect(
        piastresFromPounds((same['balance'] as num).toDouble()),
        piastresFromPounds((account['balance'] as num).toDouble()),
        reason: 'الاستعادة حرّكت رصيد ${account['id']}',
      );
    }

    // مفيش تكرار ومفيش صف يتيم بعد الاستعادة.
    final List<Map<String, Object?>> repeated = await database.rawQuery(
      'SELECT dedupe_key FROM transactions GROUP BY dedupe_key '
      'HAVING COUNT(*) > 1',
    );
    expect(repeated, isEmpty, reason: 'مفتاح اتكرر بعد الاستعادة');
    final List<Map<String, Object?>> orphans = await database.rawQuery(
      'SELECT COUNT(*) AS n FROM transactions t LEFT JOIN accounts a '
      'ON a.id = t.account_id WHERE t.account_id IS NOT NULL AND a.id IS NULL',
    );
    expect(orphans.first['n'], 0, reason: 'صف يتيم بعد الاستعادة');

    // ignore: avoid_print
    print(
      'LARGE rows=$kRows accounts=$kAccounts '
      'seed_ms=${seeding.elapsedMilliseconds} '
      'backup_bytes=${file.lengthSync()} '
      'export_ms=${exportClock.elapsedMilliseconds} '
      'restore_ms=${restoreClock.elapsedMilliseconds} restored=$restored',
    );
  }, timeout: const Timeout(Duration(minutes: 10)));
}
