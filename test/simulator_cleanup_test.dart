import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/main.dart';
import 'package:smart_bank_tracker_egypt/sms_benchmark_fixtures.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  test('only proven never-linked simulator rows are deleted', () async {
    final db = await DatabaseService.openForTesting();
    addTearDown(db.closeForTesting);
    await db.createAccount(
        bankName: 'CIB',
        last4: '6520',
        accountType: 'bank_account',
        initialBalance: 100000);
    // This exact synthetic-looking body arrived through the regular import.
    final other = benchmarkSmsAt(6);
    expect(await db.processIncomingSms(other.sender, other.body), isTrue);
    final real = (await db.getTransactions()).single;
    await db.runMandatory1000SmsBenchmark();
    final rows = await db.getTransactions();
    expect(rows, hasLength(901));
    final preview = await db.previewSimulatorCleanup();
    expect(preview.ids, hasLength(766));
    expect(preview.retained, 134);
    expect(preview.ids, isNot(contains(real['id'])));
    expect(await db.getTransactions(), hasLength(901));

    // A row that ever had a link must not become cleanup-eligible after unlink.
    final affected = preview.ids.first;
    final accountId = (await db.getAccounts()).single['id'] as int;
    await db.updateTransactionFields(affected, accountId: accountId);
    await db.updateTransactionFields(affected, clearAccount: true);
    expect(await db.applySimulatorCleanup(preview), isNull);
    expect(await db.getTransactions(), hasLength(901));
    final confirmed = await db.previewSimulatorCleanup();
    expect(confirmed.ids, hasLength(765));
    expect(confirmed.retained, 135);
    final accountsBefore = await db.getAccounts();
    expect(await db.applySimulatorCleanup(confirmed), 765);
    expect(await db.getAccounts(), accountsBefore);
    final kept = await db.getTransactions();
    expect(kept, hasLength(136));
    expect(kept.singleWhere((row) => row['id'] == real['id']), real);
    expect(kept.map((r) => r['id']), contains(affected));
    expect((await db.previewSimulatorCleanup()).ids, isEmpty);
    expect(await db.applySimulatorCleanup(confirmed), isNull);
  });
}
