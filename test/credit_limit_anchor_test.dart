import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/main.dart';
import 'package:smart_bank_tracker_egypt/account_sync.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;
  const samples = <(String, String)>[
    (
      'CIB',
      'Your Credit Card ending with 6520 was used for EGP 1,240.50 at CARREFOUR EGYPT on 10-DEC-2026 18:20. Available credit limit is EGP 48,759.50.'
    ),
    (
      'QNB',
      'تم خصم مبلغ 450.00 جم من بطاقة الخصم المباشر ***3321 مقابل عملية شراء عبر الإنترنت لدى AMAZON.EG بتاريخ 10/12/2026. رصيدك المتاح 11,360.00 جم.'
    ),
    (
      'CIB',
      'Refund Alert: EGP 450.00 from NOON.COM has been credited back to your card ending with 6520 on 10/12/2026. Available balance is EGP 49,209.50.'
    ),
    (
      'QNB',
      'Purchase of EGP 350.00 on card ***3321 at TALABAT EGYPT on 10/12/2026 21:05. Avl Bal: EGP 11,010.00.'
    ),
  ];
  for (final mode in ['sync', 'manual', 'direct']) {
    test(mode, () async {
      final db = await DatabaseService.openForTesting();
      addTearDown(db.closeForTesting);
      Future<void> setup() async {
        for (final (name, suffix) in [('CIB', '6520'), ('QNB', '3321')]) {
          await db.createAccount(
              bankName: name,
              accountType: 'credit_card',
              last4: suffix,
              initialBalance: 0);
        }
      }

      if (mode == 'direct') await setup();
      var sequence = 0;
      for (final (name, body) in samples) {
        final parsed = EgyptSmsParser.parse(name, body)!;
        expect(
            await db.processIncomingSms(name, body,
                receivedAt: DateTime.utc(2026, 12, 12, 10, sequence++)),
            true);
        print(
            '$mode: bank=$name amount=${parsed.amount} cash=${parsed.newBalance} limit=${parsed.newAvailableCredit}');
      }
      if (mode != 'direct') await setup();
      if (mode == 'sync') {
        final preview = await db.previewAccountSync();
        expect(preview.links.length, 4);
        expect(
            await db.applyAccountSync(preview, AccountSyncMode.linkAndAdjust),
            isNotNull);
      } else if (mode == 'manual') {
        for (final account in await db.getAccounts()) {
          final snapshot = await db.loadUnlinkedTransactions();
          final matching = snapshot.rows
              .where((r) =>
                  r['source_sender'] ==
                  (account['bank_name'] as String).toLowerCase())
              .toList();
          expect(await db.assignUnlinkedTransactions(matching, account),
              isNotNull);
        }
      }
      final accountRows = await db.getAccounts();
      for (final account in accountRows) {
        final rows = (await db.getTransactions())
            .where((row) => row['account_id'] == account['id'])
            .toList();
        print(
            '$mode: bank=${account['bank_name']} stored=${account['balance']} rows=${rows.map((r) => (
                  r['type'],
                  r['amount']
                )).toList()}');
      }
      expect(accountRows.map((a) => a['balance']).toList(),
          mode == 'direct' ? [49209.5, 0.0] : [0.0, 0.0]);
      expect(accountRows[0]['credit_checked_at_ms'],
          mode == 'direct' ? isNotNull : isNull);
      expect(accountRows[1]['credit_checked_at_ms'], isNull);
      expect((await db.getTransactions()).where((r) => r['account_id'] != null),
          hasLength(4));
    });
  }
  test(
      'debit cash balance is not a limit and terse explicit credit is supported',
      () {
    final debit = EgyptSmsParser.parse(samples[1].$1, samples[1].$2)!;
    expect(debit.newBalance, 11360);
    expect(debit.newAvailableCredit, isNull);
    expect(
        EgyptSmsParser.parse('CIB',
                'تم خصم 250.00 جم من بطاقة الائتمان رقم 6520 عند CARREFOUR يوم 10/12/2026. المتاح 4750.00')!
            .newAvailableCredit,
        4750);
  });

  test(
      'older live deltas, replay, and manual undo never move a newer bank anchor',
      () async {
    final db = await DatabaseService.openForTesting();
    addTearDown(db.closeForTesting);
    await db.createAccount(
        bankName: 'CIB',
        accountType: 'credit_card',
        last4: '6520',
        initialBalance: 0);
    final anchor = DateTime.utc(2026, 12, 12, 12);
    await db.processIncomingSms('CIB', samples[0].$2, receivedAt: anchor);
    await db.processIncomingSms('CIB', samples[2].$2,
        receivedAt: anchor.subtract(const Duration(minutes: 1)));
    final acc = (await db.getAccounts()).single;
    expect(acc['balance'], 48759.5);
    final olderRow = (await db.getTransactions()).last;
    await db.updateTransactionFields(olderRow['id'] as int, clearAccount: true);
    expect((await db.getAccounts()).single['balance'], 48759.5);
    final plan = await db.previewAccountSync();
    expect(plan.links, isEmpty);
    await db.processIncomingSms(
        'CIB', samples[0].$2.replaceAll('48,759.50', '-20.50'),
        receivedAt: anchor.add(const Duration(hours: 2)));
    expect((await db.getAccounts()).single['balance'], -20.5,
        reason:
            'a real signed limit from the bank must not be clamped or flip sign');
  });
}
