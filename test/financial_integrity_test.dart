import 'package:smart_bank_tracker_egypt/money_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/main.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'db_isolation.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;
  setUpAll(isolateTestDatabases);

  test('home cash total excludes available credit on credit cards', () {
    final total = calculateCashBalance(<Map<String, dynamic>>[
      <String, dynamic>{'account_type': 'bank_account', 'balance': 1200.0},
      <String, dynamic>{'account_type': 'wallet', 'balance': 300.0},
      <String, dynamic>{'account_type': 'credit_card', 'balance': 8500.0},
      <String, dynamic>{'account_type': 'debit_card', 'balance': 500.0},
    ]);
    expect(total, 2000.0);
  });

  test('same last four digits can belong to separate banks safely', () async {
    final db = DatabaseService.instance;
    await db.clearAllForTesting();
    await db.addAccount(
      bankName: 'NBE',
      accountType: 'bank_account',
      last4: '1234',
      initialBalance: 1000,
    );
    await db.addAccount(
      bankName: 'CIB',
      accountType: 'bank_account',
      last4: '1234',
      initialBalance: 2000,
    );

    final accounts = await db.getAccounts();
    expect(accounts, hasLength(2));

    const sms =
        'تم خصم مبلغ 100.00 جم من بطاقتك ***1234 لدى CARREFOUR. رصيدك الحالي 900.00 جم';
    expect(await db.processIncomingSms('NBE', sms), isTrue);
    expect(await db.processIncomingSms('NBE', sms), isFalse);

    final updated = await db.getAccounts();
    final nbe = updated.singleWhere((a) => a['bank_name'] == 'NBE');
    final cib = updated.singleWhere((a) => a['bank_name'] == 'CIB');
    expect((nbe['balance'] as num).toDouble(), 900);
    expect((cib['balance'] as num).toDouble(), 2000);

    final transactions = await db.getTransactions();
    expect(transactions, hasLength(1));
    expect(transactions.single['account_id'], nbe['id']);
  });

  test('identical message text from different bank senders is not globally deduplicated', () async {
    final db = DatabaseService.instance;
    await db.clearAllForTesting();
    const sms = 'تم خصم مبلغ 100.00 جم لدى CARREFOUR';
    expect(await db.processIncomingSms('NBE', sms), isTrue);
    expect(await db.processIncomingSms('CIB', sms), isTrue);
    expect(await db.getTransactions(), hasLength(2));
  });

  test(
    'legacy duplicate protection is limited to the original time window',
    () async {
      final db = DatabaseService.instance;
      await db.clearAllForTesting();
      const sms = 'تم خصم مبلغ 100.00 جم لدى CARREFOUR';
      final oldTime = DateTime.utc(2020, 1, 1);
      final database = await db.database;
      await database.insertPounds('transactions', {
        'title': 'CARREFOUR',
        'type': 'debit',
        'amount': 100.0,
        'category': 'مصاريف عامة',
        'raw_sms': sms,
        'created_at': oldTime.toIso8601String(),
      });
      expect(
        await db.processIncomingSms(
          'CIB',
          sms,
          receivedAt: DateTime.utc(2026, 12, 11),
        ),
        isTrue,
      );
      expect(await db.getTransactions(), hasLength(2));
    },
  );

  test('legacy duplicate inside the time window is still suppressed', () async {
    final db = DatabaseService.instance;
    await db.clearAllForTesting();
    const sms = 'تم خصم مبلغ 100.00 جم لدى CARREFOUR';
    final eventTime = DateTime.utc(2026, 12, 11, 12);
    final database = await db.database;
    await database.insertPounds('transactions', {
      'title': 'CARREFOUR',
      'type': 'debit',
      'amount': 100.0,
      'category': 'مصاريف عامة',
      'raw_sms': sms,
      'created_at': eventTime.toIso8601String(),
    });
    expect(
      await db.processIncomingSms('NBE', sms, receivedAt: eventTime),
      isFalse,
    );
    expect(await db.getTransactions(), hasLength(1));
  });

  test('historical SMS keeps event time separate from import time and sorts chronologically', () async {
    final db = DatabaseService.instance;
    await db.clearAllForTesting();
    const sms = 'تم خصم مبلغ 100.00 جم لدى CARREFOUR';
    final newerEvent = DateTime.utc(2026, 12, 10, 18);
    final olderEvent = DateTime.utc(2026, 12, 9, 9);

    expect(
      await db.processIncomingSms('NBE', sms, receivedAt: newerEvent),
      isTrue,
    );
    final arrivalStarted = DateTime.now().subtract(const Duration(seconds: 2));
    expect(
      await db.processIncomingSms('NBE', sms, receivedAt: olderEvent),
      isTrue,
    );
    final arrivalEnded = DateTime.now().add(const Duration(seconds: 2));

    final transactions = await db.getTransactions();
    expect(transactions, hasLength(2));
    expect(transactions.first['received_at'], newerEvent.toIso8601String());
    expect(transactions.last['received_at'], olderEvent.toIso8601String());

    final importedAt = DateTime.parse(
      transactions.last['created_at'] as String,
    );
    expect(importedAt.isAfter(arrivalStarted), isTrue);
    expect(importedAt.isBefore(arrivalEnded), isTrue);
    expect(importedAt, isNot(olderEvent));
  });

  test('delayed historical debit is saved without replaying against current balance', () async {
    final db = DatabaseService.instance;
    await db.clearAllForTesting();
    await db.addAccount(
      bankName: 'NBE',
      accountType: 'bank_account',
      last4: '1234',
      initialBalance: 900,
    );
    const sms = 'تم خصم مبلغ 100.00 جم من حسابك ***1234';
    final oldEvent = DateTime.now().subtract(const Duration(days: 2));

    expect(
      await db.processIncomingSms(
        'NBE',
        sms,
        receivedAt: oldEvent,
        isHistoricalImport: true,
      ),
      isTrue,
    );
    final account = (await db.getAccounts()).single;
    expect((account['balance'] as num).toDouble(), 900);
    final transaction = (await db.getTransactions()).single;
    expect(transaction['received_at'], oldEvent.toIso8601String());
    expect(transaction['account_id'], account['id']);
  });

  test(
    'delayed live SMS still updates balance when not a historical inbox import',
    () async {
      final db = DatabaseService.instance;
      await db.clearAllForTesting();
      await db.addAccount(
        bankName: 'NBE',
        accountType: 'bank_account',
        last4: '1234',
        initialBalance: 1000,
      );
      final oldEvent = DateTime.now().subtract(const Duration(hours: 2));
      const sms = 'تم خصم مبلغ 100.00 جم من حسابك رقم 1234';
      expect(
        await db.processIncomingSms('NBE', sms, receivedAt: oldEvent),
        isTrue,
      );
      expect((await db.getAccounts()).single['balance'], 900);
    },
  );

  test('recent SMS still updates account balance normally', () async {
    final db = DatabaseService.instance;
    await db.clearAllForTesting();
    await db.addAccount(
      bankName: 'NBE',
      accountType: 'bank_account',
      last4: '1234',
      initialBalance: 1000,
    );
    const sms = 'تم خصم مبلغ 100.00 جم من حسابك ***1234';

    expect(await db.processIncomingSms('NBE', sms), isTrue);
    expect((await db.getAccounts()).single['balance'], 900);
  });

  test(
    'same SMS event timestamp is deduplicated across separate import attempts',
    () async {
      final db = DatabaseService.instance;
      await db.clearAllForTesting();
      const sms = 'تم خصم مبلغ 100.00 جم لدى CARREFOUR';
      final eventTime = DateTime.utc(2026, 12, 10, 12, 30);

      expect(
        await db.processIncomingSms('NBE', sms, receivedAt: eventTime),
        isTrue,
      );
      expect(
        await db.processIncomingSms('NBE', sms, receivedAt: eventTime),
        isFalse,
      );
      expect(await db.getTransactions(), hasLength(1));
    },
  );

  test(
    'retrying an unacknowledged SMS batch does not apply its balance twice',
    () async {
      final db = DatabaseService.instance;
      await db.clearAllForTesting();
      await db.addAccount(
        bankName: 'NBE',
        accountType: 'bank_account',
        last4: '1234',
        initialBalance: 1000,
      );
      const sms = 'تم خصم مبلغ 100.00 جم من حسابك ***1234';
      final eventTime = DateTime.utc(2026, 12, 10, 12, 30);

      expect(
        await db.processIncomingSms('NBE', sms, receivedAt: eventTime),
        isTrue,
      );
      // Simulate a stop before ackInbox and retrying the same durable batch.
      expect(
        await db.processIncomingSms('NBE', sms, receivedAt: eventTime),
        isFalse,
      );
      expect((await db.getAccounts()).single['balance'], 900);
      expect(await db.getTransactions(), hasLength(1));
    },
  );

  test('Banque Misr sender matching requires a distinct bank alias', () async {
    final db = DatabaseService.instance;
    await db.clearAllForTesting();
    await db.addAccount(
      bankName: 'Banque Misr',
      accountType: 'bank_account',
      last4: '7788',
      initialBalance: 1000,
    );
    const sms = 'تم خصم مبلغ 100.00 جم من حسابك المنتهي 7788';
    expect(await db.processIncomingSms('ALBM_ALERT', sms), isTrue);
    final afterUnrelatedSender = (await db.getAccounts()).single;
    expect((afterUnrelatedSender['balance'] as num).toDouble(), 1000);
    expect((await db.getTransactions()).single['account_id'], isNull);
  });

  test('Banque Misr explicit sender alias matches its account', () async {
    final db = DatabaseService.instance;
    await db.clearAllForTesting();
    await db.addAccount(
      bankName: 'Banque Misr',
      accountType: 'bank_account',
      last4: '7788',
      initialBalance: 1000,
    );
    const sms = 'تم خصم مبلغ 100.00 جم من حسابك المنتهي 7788';
    expect(await db.processIncomingSms('BM', sms), isTrue);
    final account = (await db.getAccounts()).single;
    expect((account['balance'] as num).toDouble(), 900);
    expect((await db.getTransactions()).single['account_id'], account['id']);
  });

  test('unknown sender substring cannot select an account', () async {
    final db = DatabaseService.instance;
    await db.clearAllForTesting();
    await db.addAccount(
      bankName: 'My Bank',
      accountType: 'bank_account',
      last4: '8899',
      initialBalance: 2500,
    );
    const sms = 'تم خصم مبلغ 100.00 جم من حسابك المنتهي 8899';
    expect(await db.processIncomingSms('MY', sms), isTrue);
    expect((await db.getAccounts()).single['balance'], 2500);
    expect((await db.getTransactions()).single['account_id'], isNull);
  });

  test('unknown institution exact sender name can still match', () async {
    final db = DatabaseService.instance;
    await db.clearAllForTesting();
    await db.addAccount(
      bankName: 'My Bank',
      accountType: 'bank_account',
      last4: '8899',
      initialBalance: 2500,
    );
    const sms = 'تم خصم مبلغ 100.00 جم من حسابك المنتهي 8899';
    expect(await db.processIncomingSms('My Bank', sms), isTrue);
    final account = (await db.getAccounts()).single;
    expect((account['balance'] as num).toDouble(), 2400);
    expect((await db.getTransactions()).single['account_id'], account['id']);
  });

  // رصيد الكارت هو اللي عليه (مديونية)، مش المتاح. الرسالة اللي بتقول «المتاح»
  // بتتحوّل لمديونية بس لما الحد الائتماني معروف: المديونية = الحد − المتاح.
  test('credit card turns available credit into debt when the limit is known', () async {
    final db = DatabaseService.instance;
    await db.clearAllForTesting();
    await db.addAccount(
      bankName: 'CIB',
      accountType: 'credit_card',
      last4: '4456',
      initialBalance: 0,
      creditLimit: 15000,
    );
    const sms =
        'Your credit card ending with 4456 was charged for EGP250.00. Available balance EGP 5000.00. Your available limit is now 9750.00';
    expect(await db.processIncomingSms('CIB', sms), isTrue);
    final account = (await db.getAccounts()).single;
    // 15000 − 9750 = 5250 مديونية، مش 9750 متاح.
    expect((account['balance'] as num).toDouble(), 5250);
  });

  test('credit card without a limit keeps its balance and asks for the limit', () async {
    final db = DatabaseService.instance;
    await db.clearAllForTesting();
    await db.addAccount(
      bankName: 'CIB',
      accountType: 'credit_card',
      last4: '4456',
      initialBalance: 10000,
    );
    const sms =
        'Your credit card ending with 4456 was charged for EGP250.00. Available balance EGP 5000.00. Your available limit is now 9750.00';
    expect(await db.processIncomingSms('CIB', sms), isTrue);
    final account = (await db.getAccounts()).single;
    // مفيش حد معروف: المتاح مايتكتبش مكان المديونية، والرصيد بيفضل زي ما هو.
    expect((account['balance'] as num).toDouble(), 10000);
    expect(
      account['credit_limit'],
      isNull,
      reason: 'الكارت بيتعلّم إنه محتاج حده بالحد الفاضي',
    );
  });

  test(
    'credit card refund lowers the debt when no available figure arrives',
    () async {
      final db = DatabaseService.instance;
      await db.clearAllForTesting();
      await db.addAccount(
        bankName: 'CIB',
        accountType: 'credit_card',
        last4: '4456',
        initialBalance: 5000,
      );
      const sms = 'Refund of EGP250.00 to your credit card ending with 4456';
      expect(await db.processIncomingSms('CIB', sms), isTrue);
      final account = (await db.getAccounts()).single;
      // الاسترداد بيقلّل اللي على الكارت: 5000 − 250.
      expect((account['balance'] as num).toDouble(), 4750);
    },
  );

  test('stale debit balance in SMS is ignored', () async {
    final db = DatabaseService.instance;
    await db.clearAllForTesting();
    await db.addAccount(
      bankName: 'NBE',
      accountType: 'bank_account',
      last4: '1234',
      initialBalance: 1000,
    );
    const sms =
        'تم خصم مبلغ 100.00 جم من حسابك ***1234. رصيدك الحالي 950.00 جم';
    expect(await db.processIncomingSms('NBE', sms), isTrue);
    final account = (await db.getAccounts()).single;
    expect((account['balance'] as num).toDouble(), 900);
  });

  test('stale credit balance in SMS is ignored', () async {
    final db = DatabaseService.instance;
    await db.clearAllForTesting();
    await db.addAccount(
      bankName: 'NBE',
      accountType: 'bank_account',
      last4: '1234',
      initialBalance: 1000,
    );
    const sms =
        'تم إضافة مبلغ 100.00 جم إلى حسابك ***1234. رصيدك الحالي 1050.00 جم';
    expect(await db.processIncomingSms('NBE', sms), isTrue);
    final account = (await db.getAccounts()).single;
    expect((account['balance'] as num).toDouble(), 1100);
  });

  test('matching SMS balance is accepted within five pounds', () async {
    final db = DatabaseService.instance;
    await db.clearAllForTesting();
    await db.addAccount(
      bankName: 'NBE',
      accountType: 'bank_account',
      last4: '1234',
      initialBalance: 1000,
    );
    const sms =
        'تم خصم مبلغ 100.00 جم من حسابك ***1234. رصيدك الحالي 900.02 جم';
    expect(await db.processIncomingSms('NBE', sms), isTrue);
    final account = (await db.getAccounts()).single;
    expect((account['balance'] as num).toDouble(), 900.02);
  });

  test('credit limit is not parsed as a cash balance', () {
    final parsed = EgyptSmsParser.parse(
      'CIB',
      'Your credit card XXX-4456 was charged for EGP3399. Your available limit is now 23002',
    );
    expect(parsed, isNotNull);
    expect(parsed!.last4Digits, '4456');
    expect(parsed.newBalance, isNull);
    expect(parsed.newAvailableCredit, 23002);
  });

  test('Arabic and Persian numerals and decimal separator normalize', () {
    expect(EgyptSmsParser.normalizeTo123('١٢٣٤٫٥٦'), '1234.56');
    expect(EgyptSmsParser.normalizeTo123('۱۲۳۴٫۵۶'), '1234.56');
  });

  test('non-transfer credit is categorized as income and refund', () {
    final refund = EgyptSmsParser.parse(
      'CIB',
      'CIB: Refund of EGP 250.00 for purchase at CARREFOUR.',
    );
    expect(refund, isNotNull);
    expect(refund!.type, 'credit');
    expect(refund.category, 'دخل واسترداد');
  });

  test(
    'incoming InstaPay transfer is categorized as transfer, not generic income',
    () {
      final parsed = EgyptSmsParser.parse(
        'InstaPay',
        'You have received an Instant Transfer of EGP 3,000.00 from sara.m@instapay to your account ***4512 on 10/12/2026. Ref: 610948990',
      );
      expect(parsed, isNotNull);
      expect(parsed!.type, 'credit');
      expect(parsed.category, 'تحويلات');
    },
  );

  test('Vodafone Cash sender matches VF-Cash wallet without card suffix', () async {
    final db = DatabaseService.instance;
    await db.clearAllForTesting();
    await db.addAccount(
      bankName: 'VF-Cash',
      accountType: 'wallet',
      last4: '0000',
      initialBalance: 1499,
    );

    const sms =
        'تم استلام مبلغ 1,200 جنيه من رقم 01098765432. رصيدك الحالي في فودافون كاش هو 2,699 جنيه.';
    expect(await db.processIncomingSms('VF-Cash', sms), isTrue);

    final accounts = await db.getAccounts();
    expect((accounts.single['balance'] as num).toDouble(), 2699);
    final txs = await db.getTransactions();
    expect(txs.single['category'], 'تحويلات');
    expect(txs.single['account_id'], accounts.single['id']);
  });

  test(
    '1000-message benchmark does not create fake accounts in user data',
    () async {
      final db = DatabaseService.instance;
      await db.clearAllForTesting();

      final report = await db.runMandatory1000SmsBenchmark();
      final accounts = await db.getAccounts();

      expect(report['total_tested'], 1000);
      expect(report['saved_new'], 900);
      expect(accounts, isEmpty);
    },
  );

  test(
    'cash total excludes available credit with benchmark account data',
    () async {
      final db = DatabaseService.instance;
      await db.clearAllForTesting();
      const senders = ['NBE', 'CIB', 'BM', 'QNB', 'InstaPay', 'VF-Cash'];
      const cards = ['6520', '4410', '3091', '5678'];
      for (final sender in senders) {
        for (final card in cards) {
          await db.addAccount(
            bankName: sender,
            accountType: sender == 'CIB'
                ? 'credit_card'
                : sender == 'VF-Cash'
                ? 'wallet'
                : 'bank_account',
            last4: card,
            initialBalance: sender == 'CIB' ? 50000 : 100000,
          );
        }
      }
      final report = await db.runMandatory1000SmsBenchmark();
      final accounts = await db.getAccounts();

      expect(report['total_tested'], 1000);
      expect(report['saved_new'], 900);
      expect(accounts, hasLength(24));
      expect(calculateCashBalance(accounts), greaterThan(0));
      expect(
        accounts.where((a) => a['account_type'] == 'credit_card'),
        hasLength(4),
      );
    },
  );
  test(
    'backup restore rolls back accounts when a later transaction is invalid',
    () async {
      final db = DatabaseService.instance;
      await db.clearAllForTesting();

      const backup = '''
    {
      "accounts": [
        {
          "id": 71,
          "bank_name": "NBE",
          "account_type": "bank_account",
          "last4": "7788",
          "balance": 1250.0
        }
      ],
      "transactions": [
        {
          "title": "Invalid amount",
          "type": "debit",
          "amount": "not-a-number",
          "raw_sms": "test sms"
        }
      ]
    }
    ''';

      await expectLater(db.restoreBackupJson(backup), throwsA(anything));
      expect(await db.getAccounts(), isEmpty);
      expect(await db.getTransactions(), isEmpty);
    },
  );

  test(
    'backup restore imports a transaction whose account is missing, unassigned',
    () async {
      // قرار صاحب المشروع (١٩ ديسمبر ٢٠٢٦، الخيار ٢): الصف بيتستورد ويظهر «من غير حساب»،
      // والاستعادة كلها مابترميش. الاختبار ده كان بيتوقع رفض ذري قبل القرار.
      final db = DatabaseService.instance;
      await db.clearAllForTesting();

      const backup = '''
    {
      "accounts": [
        {
          "id": 71,
          "bank_name": "NBE",
          "account_type": "bank_account",
          "last4": "7788",
          "balance": 1250.0
        }
      ],
      "transactions": [
        {
          "account_id": 999,
          "title": "Orphan transaction",
          "type": "debit",
          "amount": 100.0,
          "category": "مصاريف عامة",
          "raw_sms": "test sms",
          "created_at": "2026-12-10T12:00:00.000"
        }
      ]
    }
    ''';

      expect(await db.restoreBackupJson(backup), 1);
      final List<Map<String, dynamic>> accounts = await db.getAccounts();
      final List<Map<String, dynamic>> rows = await db.getTransactions();
      expect(accounts, hasLength(1));
      expect(rows, hasLength(1));
      expect(
        rows.single['account_id'],
        isNull,
        reason: 'الحساب ٩٩٩ مش في النسخة، فالصف من غير حساب',
      );
      expect(
        (accounts.single['balance'] as num).toDouble(),
        1250.0,
        reason: 'الرصيد ما اتحركش',
      );
    },
  );

  test('backup export and restore preserves accounts and transaction links', () async {
    final db = DatabaseService.instance;
    await db.clearAllForTesting();
    await db.addAccount(
      bankName: 'NBE',
      accountType: 'bank_account',
      last4: '7788',
      initialBalance: 1250,
    );

    const sms =
        'تم خصم مبلغ 100.00 جم من بطاقتك ***7788 لدى CARREFOUR. رصيدك الحالي 1150.00 جم';
    expect(
      await db.processIncomingSms(
        'NBE',
        sms,
        receivedAt: DateTime.utc(2026, 12, 10, 12),
      ),
      isTrue,
    );

    final originalAccounts = await db.getAccounts();
    final originalTransactions = await db.getTransactions();
    final backup = await db.exportBackupJson();
    await db.clearAllForTesting();

    final restoredCount = await db.restoreBackupJson(backup);
    final restoredAccounts = await db.getAccounts();
    final restoredTransactions = await db.getTransactions();

    expect(restoredCount, 1);
    expect(restoredAccounts, hasLength(1));
    expect(restoredTransactions, hasLength(1));
    expect(
      restoredAccounts.single['bank_name'],
      originalAccounts.single['bank_name'],
    );
    expect(
      restoredAccounts.single['balance'],
      originalAccounts.single['balance'],
    );
    expect(
      restoredTransactions.single['raw_sms'],
      originalTransactions.single['raw_sms'],
    );
    expect(restoredTransactions.single['source_sender'], 'nbe');
    expect(
      restoredTransactions.single['account_id'],
      restoredAccounts.single['id'],
    );
  });

  test(
    'restoring the same backup twice does not duplicate transactions',
    () async {
      final db = DatabaseService.instance;
      await db.clearAllForTesting();
      await db.addAccount(
        bankName: 'CIB',
        accountType: 'credit_card',
        last4: '4456',
        initialBalance: 23002,
      );
      expect(
        await db.processIncomingSms(
          'CIB',
          'Your credit card XXX-4456 was charged for EGP3399. Your available limit is now 19603',
          receivedAt: DateTime.utc(2026, 12, 10, 13),
        ),
        isTrue,
      );
      final backup = await db.exportBackupJson();
      await db.clearAllForTesting();

      expect(await db.restoreBackupJson(backup), 1);
      expect(await db.restoreBackupJson(backup), 0);
      expect(await db.getAccounts(), hasLength(1));
      expect(await db.getTransactions(), hasLength(1));
    },
  );
}
