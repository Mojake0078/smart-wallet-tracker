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
  });
  tearDown(() async {
    await db.closeForTesting();
  });

  const fixtures = {
    'CIB': '6520',
    'NBE': '4512',
    'BM': '3091',
    'QNB': '3321',
    'VF-Cash': '5678',
  };
  Future<int> add(String sender) async {
    await db.createAccount(
      bankName: sender,
      last4: fixtures[sender]!,
      accountType: sender == 'VF-Cash' ? 'wallet' : 'bank_account',
      initialBalance: 100000,
    );
    return (await db.getAccounts()).singleWhere(
          (a) => a['bank_name'] == sender,
        )['id']
        as int;
  }

  Future<void> bulk() async {
    final report = await db.runMandatory1000SmsBenchmark();
    expect(report['total_tested'], 1000);
    expect(report['parsed_valid'], 900);
    expect(report['saved_new'], 900);
    expect(report['filtered_out'], 100);
  }

  test('all valid messages match the intended synthetic account, including payroll', () async {
    final ids = <String, int>{};
    for (final sender in fixtures.keys) {
      ids[sender.toLowerCase()] = await add(sender);
    }
    expect(await db.getTransactions(), isEmpty);
    await bulk();
    final rows = await db.getTransactions();
    expect(rows, hasLength(900));
    expect(rows.where((row) => row['account_id'] == null), isEmpty);
    for (final row in rows) {
      final sender = row['source_sender'] as String;
      final target = sender == 'instapay' ? 'nbe' : sender;
      expect(
        row['account_id'],
        ids[target],
        reason: 'banks use sender identity; InstaPay uses the printed tail',
      );
    }
    expect(
      rows.where((r) => r['source_sender'] == 'nbe' && r['type'] == 'credit'),
      isNotEmpty,
    );
  });

  test('bulk CIB messages match the account that the small scenario uses, not other senders', () async {
    final cib = await add('CIB');
    const smallSms =
        'Your Credit Card ending with 6520 was used for EGP 1,240.50 at CARREFOUR EGYPT on 10-DEC-2026 18:20. Available credit limit is EGP 48,759.50.';
    expect(await db.processIncomingSms('CIB', smallSms), isTrue);
    expect((await db.getTransactions()).single['account_id'], cib);
    await bulk();
    final rows = await db.getTransactions();
    expect(rows, hasLength(901));
    expect(rows.where((row) => row['account_id'] == cib), hasLength(135));
    expect(rows.where((row) => row['account_id'] == null), hasLength(766));
    expect((await db.getAccounts()).single['id'], cib);
    expect((await db.previewAccountSync()).links, isEmpty);
  });
}
