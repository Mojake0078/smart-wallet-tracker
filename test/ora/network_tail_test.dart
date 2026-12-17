import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/account_sync.dart';
import 'package:smart_bank_tracker_egypt/keywords.dart';
import 'package:smart_bank_tracker_egypt/main.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

String debit(String tail) =>
    'Transfer of EGP 200.50 has been instantly debited from your account '
    '$tail through IPN on 18-1-2026 10:48 with Ref. test0123.';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  late DatabaseService db;
  setUp(() async => db = await DatabaseService.openForTesting());
  tearDown(() => db.closeForTesting());

  Future<int> add(String bank, String tail, {List<String>? writings}) async {
    await db.addAccount(
      bankName: bank,
      accountType: 'debit_card',
      last4: tail,
      initialBalance: 1000,
      tails: writings,
    );
    return (await db.getAccounts()).singleWhere(
          (account) => account['bank_name'] == bank && account['last4'] == tail,
        )['id']
        as int;
  }

  Future<Map<Object?, Object?>> balances() async => {
    for (final account in await db.getAccounts())
      account['id']: account['balance'],
  };

  Future<void> useKeywordFor(int id) async {
    final store = await db.keywordsStore();
    await store.add(
      word: 'debited',
      meaning: KeywordMeaning.expense,
      accountId: id,
    );
  }

  for (final sender in ['InstaPay', 'IPN', 'Meeza', 'انستاباي']) {
    test(
      '$sender links by an alternate writing and moves the balance once',
      () async {
        final target = await add(
          'CIB',
          '4512',
          writings: ['1675', 'X675', '675'],
        );
        final other = await add('NBE', '5676');
        final body = debit('XXX675');

        expect(await db.processIncomingSms(sender, body), isTrue);
        final row = (await db.getTransactions()).single;
        expect(row['account_id'], target);
        expect(row['account_tail'], 'X675');
        expect(row['amount'], 200.50);
        expect(await balances(), {target: 799.50, other: 1000});

        expect(await db.processIncomingSms(sender, body), isFalse);
        expect(await db.getTransactions(), hasLength(1));
        expect(await balances(), {target: 799.50, other: 1000});
      },
    );
  }

  test('two matches move nothing until one is chosen from Unlinked', () async {
    final first = await add('CIB', '1675');
    final second = await add('NBE', '4512', writings: ['2675']);
    await useKeywordFor(first);

    expect(await db.processIncomingSms('InstaPay', debit('XXX675')), isTrue);
    final pending = await db.loadUnlinkedTransactions();
    final row = pending.rows.single;
    expect(row['account_id'], isNull);
    expect(await db.pendingReviewMessages(), isEmpty);
    expect(await balances(), {first: 1000, second: 1000});
    final plan = await db.previewAccountSync();
    expect(plan.links, isEmpty);
    expect(plan.skipCount(AccountSyncSkip.ambiguous), 1);

    final chosen = pending.accounts.singleWhere((a) => a['id'] == second);
    expect(await db.assignUnlinkedTransactions([row], chosen), isNotNull);
    expect((await db.getTransactions()).single['account_id'], second);
    expect(await balances(), {first: 1000, second: 799.50});
    expect(await db.assignUnlinkedTransactions([row], chosen), isNull);
    expect(await balances(), {first: 1000, second: 799.50});
  });

  test(
    'a four-digit tail does not link by a three-digit writing or keyword',
    () async {
      final id = await add('CIB', '4512', writings: ['675']);
      await useKeywordFor(id);

      expect(await db.processIncomingSms('IPN', debit('***1675')), isTrue);
      expect((await db.getTransactions()).single['account_tail'], '1675');
      expect((await db.loadUnlinkedTransactions()).rows, hasLength(1));
      expect(await balances(), {id: 1000});
      expect(
        (await db.previewAccountSync()).skipCount(AccountSyncSkip.noAccount),
        1,
      );
    },
  );

  test('no tail still allows the existing user keyword rule', () async {
    final id = await add('CIB', '4512');
    const body =
        'Transfer of EGP 200.50 has been instantly debited through IPN.';
    expect(await db.processIncomingSms('IPN', body), isTrue);
    expect((await db.getTransactions()).single['account_id'], isNull);
    expect(await balances(), {id: 1000});
    await useKeywordFor(id);

    expect(
      await db.processIncomingSms('IPN', body.replaceFirst('200', '300')),
      isTrue,
    );
    expect((await db.getTransactions()).first['account_id'], id);
    expect(await balances(), {id: 699.50});
  });

  test(
    'real bank still uses its own identity, never another bank’s tail',
    () async {
      final cib = await add('CIB', '1675');
      final nbe = await add('NBE', '4512', writings: ['2675']);

      expect(await db.processIncomingSms('CIB', debit('XXX675')), isTrue);
      expect((await db.getTransactions()).single['account_id'], cib);
      expect(await db.processIncomingSms('QNB', debit('XXX675')), isTrue);
      expect((await db.loadUnlinkedTransactions()).rows, hasLength(1));
      expect(await balances(), {cib: 799.50, nbe: 1000});
    },
  );

  test(
    'an unknown sender does not gain permission from a brand substring',
    () async {
      final id = await add('CIB', '1675');
      for (final sender in ['16664', 'FAKE-INSTAPAY', 'OTHER-IPN']) {
        expect(await db.processIncomingSms(sender, debit('XXX675')), isTrue);
      }
      expect((await db.loadUnlinkedTransactions()).rows, hasLength(3));
      expect(await balances(), {id: 1000});
    },
  );

  test('custom bank names still use literal sender equality', () async {
    final id = await add('Custom Bank', '1675');
    final other = await add('NBE', '2675');
    expect(
      await db.processIncomingSms(' custom bank ', debit('XXX675')),
      isTrue,
    );
    expect((await db.getTransactions()).single['account_id'], id);
    expect(await balances(), {id: 799.50, other: 1000});
  });

  test('closed accounts do not count toward network-tail ambiguity', () async {
    final closed = await add('CIB', '1675');
    final target = await add('NBE', '2675');
    final replacement = await db.replaceAccountWithNewIdentity(
      accountId: closed,
      bankName: 'CIB',
      accountType: 'debit_card',
      last4: '1111',
      balance: 1000,
    );

    expect(await db.processIncomingSms('IPN', debit('XXX675')), isTrue);
    expect((await db.getTransactions()).single['account_id'], target);
    expect(await balances(), containsPair(target, 799.50));
    expect(await balances(), containsPair(replacement, 1000));
  });

  test(
    'an explicitly historical network import links without moving balance',
    () async {
      final id = await add('CIB', '1675');
      expect(
        await db.processIncomingSms(
          'IPN',
          debit('XXX675'),
          isHistoricalImport: true,
        ),
        isTrue,
      );
      expect((await db.getTransactions()).single['account_id'], id);
      expect(await balances(), {id: 1000});
    },
  );

  test('account sync previews a previously unlinked network row', () async {
    expect(await db.processIncomingSms('IPN', debit('XXX675')), isTrue);
    final row = (await db.loadUnlinkedTransactions()).rows.single;
    final id = await add('NBE', '1675');

    final plan = await db.previewAccountSync();
    expect(plan.links, {row['id']: id});
    expect(await balances(), {id: 1000});
    expect(
      await db.applyAccountSync(plan, AccountSyncMode.linkAndAdjust),
      isNotNull,
    );
    expect((await db.getTransactions()).single['account_id'], id);
    expect(await balances(), {id: 799.50});
    expect((await db.previewAccountSync()).links, isEmpty);
  });
}
