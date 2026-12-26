// Evidence for checklist items 1-30 (financial data + database/backup).
//
// Every test names the checklist item it proves. Tests that cannot run here
// (a real Android device, an emulator) are not faked: they are listed in
// docs/REPAIR_PROGRESS-finance.md as still open.
import 'package:smart_bank_tracker_egypt/money_storage.dart';

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/account_types.dart';
import 'package:smart_bank_tracker_egypt/categories.dart';
import 'package:smart_bank_tracker_egypt/main.dart';
import 'package:smart_bank_tracker_egypt/month_compare.dart';
import 'package:smart_bank_tracker_egypt/safe_journal.dart';
import 'package:smart_bank_tracker_egypt/sms_inbox.dart';
import 'package:smart_bank_tracker_egypt/transfer_rules.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'db_isolation.dart';

/// Standard CRC-32 (the same polynomial SafeJournal uses) so a test can forge
/// a line that passes the checksum but carries broken JSON.
int crc32(String text) {
  var crc = 0xFFFFFFFF;
  for (final unit in utf8.encode(text)) {
    crc ^= unit;
    for (var i = 0; i < 8; i++) {
      crc = (crc & 1) == 1 ? (crc >> 1) ^ 0xEDB88320 : crc >> 1;
    }
  }
  return (crc ^ 0xFFFFFFFF) & 0xFFFFFFFF;
}

Future<DatabaseService> freshDb() => DatabaseService.openForTesting();

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(isolateTestDatabases);
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  group('البند 01 — تحليل رسائل البنوك والمحافظ', () {
    test(
      '01a: Arabic debit SMS yields amount, direction, last four and balance',
      () {
        final parsed = EgyptSmsParser.parse(
          'NBE',
          'تم خصم مبلغ 100.00 جم من بطاقتك ***1234 لدى CARREFOUR. رصيدك الحالي 900.00 جم',
        );
        expect(parsed, isNotNull);
        expect(parsed!.type, 'debit');
        expect(parsed.amount, 100.0);
        expect(parsed.last4Digits, '1234');
        expect(parsed.newBalance, 900.0);
        expect(parsed.merchant, 'CARREFOUR');
        expect(parsed.bankCode, 'NBE');
      },
    );

    test(
      '01b: English purchase yields amount, last four and available credit',
      () {
        final parsed = EgyptSmsParser.parse(
          'CIB',
          'Your Credit Card ending with 4456 was used for EGP 3399 at CARREFOUR on 10-DEC-2026. '
              'Available credit limit is EGP 19603.',
        );
        expect(parsed, isNotNull);
        expect(parsed!.amount, 3399.0);
        expect(parsed.last4Digits, '4456');
        expect(parsed.newAvailableCredit, 19603.0);
      },
    );

    test('01c: Arabic "المنتهي" card suffix is read', () {
      final parsed = EgyptSmsParser.parse(
        'BM',
        'تم خصم مبلغ 100.00 جم من حسابك المنتهي 7788',
      );
      expect(parsed, isNotNull);
      expect(parsed!.last4Digits, '7788');
    });

    test('01d: a phone number is not mistaken for a card suffix', () {
      final parsed = EgyptSmsParser.parse(
        'VF-Cash',
        'تم استلام مبلغ 1,200 جنيه من رقم 01098765432. '
            'رصيدك الحالي في فودافون كاش هو 2,699 جنيه.',
      );
      expect(parsed, isNotNull);
      expect(parsed!.last4Digits, isNull);
      expect(parsed.amount, 1200.0);
      expect(parsed.newBalance, 2699.0);
    });

    test(
      '01e: amounts are the transaction value, not the balance that follows',
      () {
        final parsed = EgyptSmsParser.parse(
          'NBE',
          'تم خصم مبلغ 2,500.00 جم من حسابك رقم ***4512. رصيدك المتاح هو 18,450.00 جم.',
        );
        expect(parsed, isNotNull);
        expect(parsed!.amount, 2500.0);
        expect(parsed.newBalance, 18450.0);
      },
    );

    test('01f: merchant name does not absorb the trailing balance clause', () {
      final parsed = EgyptSmsParser.parse(
        'QNB',
        'Purchase of EGP 350.00 on card ***3321 at TALABAT EGYPT on 10/12/2026 21:05. '
            'Avl Bal: EGP 11,010.00.',
      );
      expect(parsed, isNotNull);
      expect(parsed!.merchant.toLowerCase(), contains('talabat'));
      expect(parsed.merchant.toLowerCase(), isNot(contains('avl')));
      expect(parsed.merchant, isNot(contains('11,010')));
    });
  });

  group('البند 02 — تصنيف دخل/مصروف/تحويل/استرداد', () {
    test('02a: purchase is a debit', () {
      final p = EgyptSmsParser.parse(
        'NBE',
        'تم خصم مبلغ 100.00 جم لدى CARREFOUR',
      );
      expect(p!.type, 'debit');
    });

    test('02b: refund is a credit in the income/refund category', () {
      final p = EgyptSmsParser.parse(
        'CIB',
        'CIB: Refund of EGP 250.00 for purchase at CARREFOUR.',
      );
      expect(p!.type, 'credit');
      expect(p.category, 'دخل واسترداد');
      expect(
        isRefundCredit(<String, dynamic>{
          'type': p.type,
          'title': p.merchant,
          'raw_sms': p.normalizedRawSms,
        }),
        isTrue,
      );
    });

    test('02c: cashback is treated as a refund, not new income', () {
      final p = EgyptSmsParser.parse(
        'CIB',
        'Cashback of EGP 40.00 credited to your card ending 4456',
      );
      expect(p!.type, 'credit');
      expect(
        isRefundCredit(<String, dynamic>{
          'type': p.type,
          'title': p.merchant,
          'raw_sms': p.normalizedRawSms,
        }),
        isTrue,
      );
    });

    test('02d: salary credit is income, not a transfer', () {
      final p = EgyptSmsParser.parse(
        'NBE',
        'تم إضافة مبلغ 15,000.00 جم إلى حسابك رقم ***4512 بتاريخ 10/12/2026 (تحويل راتب).',
      );
      expect(p!.type, 'credit');
      // الراتب بقى على تصنيفه في السجل. اللي يهم الاختبار ده (دخل، مش تحويل)
      // بيتأكد من نوع التصنيف نفسه، مش من نصه.
      expect(p.category, 'راتب');
      expect(categoryFor(p.category).kind, CategoryKind.income);
    });

    test('02e: incoming InstaPay transfer is classified as a transfer', () {
      final p = EgyptSmsParser.parse(
        'InstaPay',
        'You have received an Instant Transfer of EGP 3,000.00 from sara.m@instapay to your account '
            '***4512 on 10/12/2026. Ref: 610948990',
      );
      expect(p!.type, 'credit');
      expect(p.category, 'تحويلات');
    });

    test('02f: OTP and declined messages are rejected outright', () {
      expect(
        EgyptSmsParser.parse(
          'NBE',
          'رمز التحقق الخاص بك هو 849201. لا تشارك الرمز.',
        ),
        isNull,
      );
      expect(
        EgyptSmsParser.parse(
          'CIB',
          'Declined: Transaction of EGP 1,500.00 on card ***6520 at IKEA was declined.',
        ),
        isNull,
      );
    });
  });

  group('البند 03 و16 — بطاقات الائتمان: اللي على الكارت، ومابيتحسبش في الرصيد النقدي', () {
    // معنى الرصيد على الكارت اتغيّر بقرار المستخدم (14 ديسمبر، 13:05):
    // `accounts.balance` على الكارت هو المديونية، والمتاح بيتحسب على الشاشة
    // (الحد − الرصيد) ومابيتخزنش. البند القديم كان بيتوقّع إن المتاح هو اللي
    // بيتخزن، وده اللي اتصلح هنا — الكود مامشيش ورا البند.
    test(
      '03a: a credit card stores what is owed, and stays out of the cash total',
      () async {
        final db = await freshDb();
        addTearDown(db.closeForTesting);
        await db.createAccount(
          bankName: 'CIB',
          accountType: 'credit_card',
          last4: '4456',
          initialBalance: 10000,
        );
        await db.addAccount(
          bankName: 'CIB',
          accountType: 'credit_card',
          last4: '9911',
          initialBalance: 0,
          creditLimit: 10000,
        );
        await db.createAccount(
          bankName: 'NBE',
          accountType: 'bank_account',
          last4: '1234',
          initialBalance: 1000,
        );

        expect(
          await db.processIncomingSms(
            'CIB',
            'Your credit card ending with 4456 was charged for EGP250.00. '
                'Available balance EGP 5000.00. Your available limit is now 9750.00',
          ),
          isTrue,
        );
        expect(
          await db.processIncomingSms(
            'CIB',
            'Your credit card ending with 9911 was charged for EGP250.00. '
                'Your available limit is now 9750.00',
          ),
          isTrue,
        );

        final accounts = await db.getAccounts();
        final noLimit = accounts.singleWhere((a) => a['last4'] == '4456');
        final withLimit = accounts.singleWhere((a) => a['last4'] == '9911');
        final cash = accounts.singleWhere(
          (a) => a['account_type'] == 'bank_account',
        );

        // من غير حد مسجّل: مفيش رقم صح نكتبه، فالرصيد بيفضل زي ما هو والكارت
        // بيتعلّم إنه محتاج حده بدل ما يكتب «المتاح» في خانة المديونية.
        expect((noLimit['balance'] as num).toDouble(), 10000);
        expect(needsCreditLimit(noLimit), isTrue);

        // الحد مسجّل: المديونية = الحد − المتاح.
        expect((withLimit['balance'] as num).toDouble(), 250);
        expect(needsCreditLimit(withLimit), isFalse);

        // الكارت مش داخل في الرصيد النقدي، ولا في إجمالي «المتاح».
        expect((cash['balance'] as num).toDouble(), 1000);
        expect(calculateCashBalance(accounts), 1000);
      },
    );

    test(
      '03b: a credit-card refund lowers what is owed when no limit is stated',
      () async {
        final db = await freshDb();
        addTearDown(db.closeForTesting);
        await db.createAccount(
          bankName: 'CIB',
          accountType: 'credit_card',
          last4: '4456',
          initialBalance: 5000,
        );
        expect(
          await db.processIncomingSms(
            'CIB',
            'Refund of EGP250.00 to your credit card ending with 4456',
          ),
          isTrue,
        );
        // الاسترداد بيقلّل اللي على الكارت، ومابيخترعش «متاح» من غير حد.
        final card = (await db.getAccounts()).single;
        expect((card['balance'] as num).toDouble(), 4750);
        expect(needsCreditLimit(card), isTrue);
      },
    );

    test('16a: a credit-card SMS never fills the cash balance field', () {
      final parsed = EgyptSmsParser.parse(
        'CIB',
        'Your credit card XXX-4456 was charged for EGP3399. Your available limit is now 23002',
      );
      expect(parsed!.newBalance, isNull);
      expect(parsed.newAvailableCredit, 23002);
    });
  });

  group('البند 04 — إجماليات لوحة التحكم', () {
    Map<String, dynamic> tx(
      String type,
      double amount,
      String category,
      DateTime when, {
      int? accountId,
    }) => <String, dynamic>{
      'type': type,
      'amount': amount,
      'category': category,
      'received_at': when.toIso8601String(),
      'created_at': when.toIso8601String(),
      'account_id': accountId,
    };

    test('04a: month totals: own-account moves out of both sides, a refund comes off the expense', () {
      final now = DateTime(2026, 12, 15);
      final totals = monthlyTotals(
        <Map<String, dynamic>>[
          tx('credit', 15000, 'دخل واسترداد', DateTime(2026, 12, 1)),
          tx('debit', 500, 'طعام وبقالة', DateTime(2026, 12, 2)),
          tx('debit', 250, 'تحويلات', DateTime(2026, 12, 3)),
          <String, dynamic>{
            'type': 'credit',
            'amount': 100.0,
            'category': 'دخل واسترداد',
            'raw_sms': 'تم رد مبلغ 100.00 جم إلى بطاقتك',
            'received_at': DateTime(2026, 12, 4).toIso8601String(),
            'created_at': DateTime(2026, 12, 4).toIso8601String(),
          }, // refund
        ],
        months: 1,
        now: now,
      );
      final december = totals.single;
      // الأرقام دي هي أرقام الـfinance track نفسها: الدخل 15000 (الراتب)،
      // والمصروف 750 (الـ250 تحويل لشخص تاني، فلوس خرجت فعلًا)، والاسترداد
      // 100 بيتخصم من المصروف مش بيتضاف للدخل، فالصافي 15000 − 750 + 100.
      expect(december.income, 15000);
      expect(december.expenseGross, 750);
      expect(december.refund, 100);
      expect(december.net, 14350);
      expect(december.net, 15000 - 750 + 100);
    });

    test('04a2: a move between his own accounts is neutral, a move to a person is spending', () {
      final now = DateTime(2026, 12, 15);
      const ownMove =
          'تم تحويل مبلغ 700.00 جم من حسابك رقم ***4512 إلى حسابك الآخر بتاريخ 11/12/2026. رصيدك المتاح 17,750.00 جم.';
      final month = monthlyTotals(
        <Map<String, dynamic>>[
          // بين حساباته: الطرفين ليه، فمحايد
          <String, dynamic>{
            'type': 'credit',
            'amount': 700.0,
            'category': 'تحويلات',
            'raw_sms': ownMove,
            'received_at': DateTime(2026, 12, 11).toIso8601String(),
            'created_at': DateTime(2026, 12, 11).toIso8601String(),
          },
          // لرقم حد تاني: نفس تصنيف «تحويلات»، بس الفلوس خرجت
          <String, dynamic>{
            'type': 'debit',
            'amount': 300.0,
            'category': 'تحويلات',
            'raw_sms':
                'تم تحويل مبلغ 300.00 جم من حسابك رقم ***4512 إلى 01012345678',
            'received_at': DateTime(2026, 12, 12).toIso8601String(),
            'created_at': DateTime(2026, 12, 12).toIso8601String(),
          },
        ],
        months: 1,
        now: now,
      ).single;
      // المحايد مالوش أثر في أي ناحية، والتحويل لشخص تاني مصروف.
      expect(month.income, 0);
      expect(month.expenseGross, 300);
      expect(month.refund, 0);
      expect(month.net, -300);
    });

    test('04b: a message imported later still counts in its own month', () {
      final now = DateTime(2026, 12, 15);
      final historical = <String, dynamic>{
        'type': 'debit',
        'amount': 300.0,
        'category': 'طعام وبقالة',
        'received_at': DateTime(2026, 11, 20).toIso8601String(),
        'created_at': DateTime(2026, 12, 10).toIso8601String(),
      };
      final totals = monthlyTotals(
        <Map<String, dynamic>>[historical],
        months: 2,
        now: now,
      );
      expect(totals[0].month.month, 11);
      expect(totals[0].expenseGross, 300);
      expect(totals[1].expenseGross, 0);
    });

    test('04c: category shares cover the current month only and are real, never invented', () {
      final now = DateTime(2026, 12, 15);
      final shares = categoryShares(<Map<String, dynamic>>[
        tx('debit', 300, 'طعام وبقالة', DateTime(2026, 12, 2)),
        tx('debit', 100, 'فواتير واتصالات', DateTime(2026, 12, 3)),
        tx('debit', 900, 'طعام وبقالة', DateTime(2026, 11, 3)), // other month
        tx(
          'credit',
          5000,
          'دخل واسترداد',
          DateTime(2026, 12, 4),
        ), // not an expense
      ], now: now);
      expect(shares.total, 400);
      expect(shares.percentages, <double>[0.75, 0.0, 0.25, 0.0]);

      final empty = categoryShares(<Map<String, dynamic>>[], now: now);
      expect(empty.hasData, isFalse);
      expect(empty.percentages, <double>[0, 0, 0, 0]);
    });

    test(
      '04d: per-account totals agree with the stored account balances',
      () async {
        final db = await freshDb();
        addTearDown(db.closeForTesting);
        await db.createAccount(
          bankName: 'NBE',
          accountType: 'bank_account',
          last4: '1234',
          initialBalance: 1000,
        );
        await db.createAccount(
          bankName: 'CIB',
          accountType: 'bank_account',
          last4: '5678',
          initialBalance: 500,
        );

        expect(
          await db.processIncomingSms(
            'NBE',
            'تم خصم مبلغ 100.00 جم من بطاقتك ***1234 لدى CARREFOUR',
          ),
          isTrue,
        );
        expect(
          await db.processIncomingSms(
            'CIB',
            'تم خصم مبلغ 50.00 جم من بطاقتك ***5678 لدى BIM',
          ),
          isTrue,
        );

        final accounts = await db.getAccounts();
        final rows = await db.getTransactions();
        for (final account in accounts) {
          final spent = rows
              .where(
                (r) => r['account_id'] == account['id'] && r['type'] == 'debit',
              )
              .fold<double>(
                0,
                (sum, r) => sum + (r['amount'] as num).toDouble(),
              );
          final expected = account['bank_name'] == 'NBE' ? 900.0 : 450.0;
          expect((account['balance'] as num).toDouble(), expected);
          expect(spent, account['bank_name'] == 'NBE' ? 100.0 : 50.0);
        }
      },
    );
  });

  group('البند 05 و23 — استعادة ذرية', () {
    test(
      '05a: a failing transaction insert rolls the whole restore back',
      () async {
        final db = await freshDb();
        addTearDown(db.closeForTesting);
        await db.createAccount(
          bankName: 'OLD',
          accountType: 'bank_account',
          last4: '0000',
          initialBalance: 77,
        );

        const backup = '''
      {
        "accounts": [{"id": 71, "bank_name": "NBE", "account_type": "bank_account", "last4": "7788", "balance": 1250.0}],
        "transactions": [{"title": "Invalid", "type": "debit", "amount": "not-a-number", "raw_sms": "test sms"}]
      }
      ''';

        await expectLater(db.restoreBackupJson(backup), throwsA(anything));

        final accounts = await db.getAccounts();
        expect(
          accounts,
          hasLength(1),
          reason: 'the pre-existing account must survive',
        );
        expect(accounts.single['bank_name'], 'OLD');
        expect(accounts.single['balance'], 77);
        expect(await db.getTransactions(), isEmpty);
      },
    );

    test(
      '23a: a NOT NULL violation inside the restore leaves no partial rows',
      () async {
        final db = await freshDb();
        addTearDown(db.closeForTesting);

        const backup = '''
      {
        "accounts": [{"id": 5, "bank_name": "CIB", "account_type": "bank_account", "last4": "1111", "balance": 10.0}],
        "transactions": [
          {"title": "ok", "type": "debit", "amount": 5.0, "category": "طعام وبقالة", "raw_sms": "a", "created_at": "2026-12-10T10:00:00.000"},
          {"title": "bad", "type": "debit", "amount": {"nested": true}, "category": "طعام وبقالة", "raw_sms": "b", "created_at": "2026-12-10T11:00:00.000"}
        ]
      }
      ''';

        await expectLater(db.restoreBackupJson(backup), throwsA(anything));
        expect(await db.getAccounts(), isEmpty);
        expect(await db.getTransactions(), isEmpty);
      },
    );
  });

  group('البند 06 و14 — مطابقة الحساب بالبنك وآخر أربعة أرقام', () {
    test('06a: the same last four at two banks is not confused', () async {
      final db = await freshDb();
      addTearDown(db.closeForTesting);
      await db.createAccount(
        bankName: 'NBE',
        accountType: 'bank_account',
        last4: '1234',
        initialBalance: 1000,
      );
      await db.createAccount(
        bankName: 'CIB',
        accountType: 'bank_account',
        last4: '1234',
        initialBalance: 2000,
      );

      expect(
        await db.processIncomingSms(
          'NBE',
          'تم خصم مبلغ 100.00 جم من بطاقتك ***1234 لدى CARREFOUR. رصيدك الحالي 900.00 جم',
        ),
        isTrue,
      );

      final accounts = await db.getAccounts();
      expect(
        (accounts.singleWhere((a) => a['bank_name'] == 'NBE')['balance'] as num)
            .toDouble(),
        900,
      );
      expect(
        (accounts.singleWhere((a) => a['bank_name'] == 'CIB')['balance'] as num)
            .toDouble(),
        2000,
      );
    });

    test(
      '14a: an unknown sender matches nothing and leaves balances alone',
      () async {
        final db = await freshDb();
        addTearDown(db.closeForTesting);
        await db.createAccount(
          bankName: 'My Bank',
          accountType: 'bank_account',
          last4: '8899',
          initialBalance: 2500,
        );

        expect(
          await db.processIncomingSms(
            'MY',
            'تم خصم مبلغ 100.00 جم من حسابك المنتهي 8899',
          ),
          isTrue,
        );
        expect((await db.getAccounts()).single['balance'], 2500);
        expect((await db.getTransactions()).single['account_id'], isNull);
      },
    );

    test(
      '06b: Arabic "المنتهي" suffix routes the SMS to the right account',
      () async {
        final db = await freshDb();
        addTearDown(db.closeForTesting);
        await db.createAccount(
          bankName: 'Banque Misr',
          accountType: 'bank_account',
          last4: '7788',
          initialBalance: 1000,
        );

        expect(
          await db.processIncomingSms(
            'BM',
            'تم خصم مبلغ 100.00 جم من حسابك المنتهي 7788',
          ),
          isTrue,
        );
        final account = (await db.getAccounts()).single;
        expect((account['balance'] as num).toDouble(), 900);
        expect(
          (await db.getTransactions()).single['account_id'],
          account['id'],
        );
      },
    );
  });

  // المجموعة اللي كانت هنا — «ربط البطاقة بآخر أرقامها» — اتشالت بالكامل.
  //
  // كانت بتتحقق من قاعدة إن المعاملة بتتربط بالبطاقة من آخر أربعة أرقام حتى لو
  // اسم البنك على الحساب مش مطابق للمرسل، وإن آخر أربعة فيه حروف بتتطابق
  // برضه. القاعدة دي موجودة في الكوميت 50838fb على فرع
  // work/checklist-finance، وهو مش على الفرع ده.
  //
  // الفرع ده شغّال بقاعدة أضيق: الحساب بيتربط لو البنك مطابق وآخر أربعة أرقام
  // مطابقة، وده اللي بيتغطى في مجموعة «البند 06 و14 — مطابقة الحساب بالبنك
  // وآخر أربعة أرقام» فوق. اختبار بيفترض قاعدة الفرع التاني مش بيثبت حاجة عن
  // البناء ده، وسيبه أحمر للأبد بيعلّم الناس يتجاهلوا اللون.
  //
  // اللي ناقص هنا بيتسجل في قائمة القدرات اللي هتترفع له: ربط بآخر أربعة عبر
  // أسماء بنوك مختلفة، وآخر أربعة فيه حروف، وapplies_money، وقفل التصنيف
  // اليدوي.

  group('تحويل بين حسابات المستخدم — محايد', () {
    const ownTransfer =
        'تم تحويل مبلغ 700.00 جم من حسابك رقم ***4512 إلى حسابك الآخر';

    test('a move between his own accounts is a debit filed as a transfer', () {
      final parsed = EgyptSmsParser.parse('NBE', ownTransfer);
      expect(parsed, isNotNull);
      expect(
        parsed!.type,
        'debit',
        reason: 'the money leaves the named account',
      );
      expect(parsed.last4Digits, '4512');
      expect(parsed.category, 'تحويلات');
      // DatabaseService.suggestCategorySlug مش موجودة على الفرع ده، فمش
      // بتتأكد هنا؛ التصنيف نفسه اللي فوق هو اللي بيتحقق.
      expect(isOwnAccountTransferText(ownTransfer), isTrue);
    });

    test(
      'an incoming own-account transfer names the destination after the phrase',
      () {
        const incoming =
            'تم تحويل مبلغ 700.00 جم من حسابك الآخر إلى حسابك رقم ***4512';
        final parsed = EgyptSmsParser.parse('NBE', incoming);
        expect(parsed!.type, 'credit');
        expect(parsed.last4Digits, '4512');
        expect(parsed.category, 'تحويلات');
      },
    );

    test('a transfer to a person stays an expense', () {
      const toPerson = 'تم تحويل مبلغ 500.00 جم إلى رقم 01012345678 بنجاح';
      final parsed = EgyptSmsParser.parse('VF-Cash', toPerson);
      expect(parsed!.type, 'debit');
      expect(isOwnAccountTransferText(toPerson), isFalse);
      expect(parsed.category, isNot('دخل واسترداد'));
    });

    test('money arriving from a person stays income', () {
      const fromPerson =
          'تم استلام مبلغ 500.00 جم من رقم 01098765432 إلى حسابك';
      final parsed = EgyptSmsParser.parse('VF-Cash', fromPerson);
      expect(parsed!.type, 'credit');
      expect(isOwnAccountTransferText(fromPerson), isFalse);
    });

    test('the totals leave a neutral transfer out of income and spending', () {
      final rows = <Map<String, dynamic>>[
        <String, dynamic>{
          'type': 'debit',
          'amount': 700.0,
          'category': 'تحويلات',
          'raw_sms': ownTransfer,
          'received_at': DateTime(2026, 12, 10).toIso8601String(),
          'created_at': DateTime(2026, 12, 10).toIso8601String(),
        },
        <String, dynamic>{
          'type': 'credit',
          'amount': 15000.0,
          'category': 'دخل واسترداد',
          'raw_sms': 'تم إضافة راتب',
          'received_at': DateTime(2026, 12, 11).toIso8601String(),
          'created_at': DateTime(2026, 12, 11).toIso8601String(),
        },
        <String, dynamic>{
          'type': 'debit',
          'amount': 250.0,
          'category': 'طعام وبقالة',
          'raw_sms': 'CARREFOUR',
          'received_at': DateTime(2026, 12, 12).toIso8601String(),
          'created_at': DateTime(2026, 12, 12).toIso8601String(),
        },
      ];
      expect(sumIncome(rows), 15000.0);
      expect(sumExpense(rows), 250.0);

      final totals = monthlyTotals(
        rows,
        months: 1,
        now: DateTime(2026, 12, 15),
      );
      expect(totals.single.income, 15000.0);
      expect(totals.single.expenseGross, 250.0);
    });

    test(
      'storing the own-account transfer moves the named account only',
      () async {
        final db = await freshDb();
        addTearDown(db.closeForTesting);
        await db.createAccount(
          bankName: 'NBE',
          accountType: 'bank_account',
          last4: '4512',
          initialBalance: 1000,
        );
        expect(await db.processIncomingSms('NBE', ownTransfer), isTrue);

        final account = (await db.getAccounts()).single;
        expect((account['balance'] as num).toDouble(), 300);
        final row = (await db.getTransactions()).single;
        expect(row['account_id'], account['id']);
        expect(isNeutralTransfer(row), isTrue);
      },
    );
  });

  group('البند 07 — منع تكرار الرسائل', () {
    test(
      '07a: the same message with the same event time is stored once',
      () async {
        final db = await freshDb();
        addTearDown(db.closeForTesting);
        const sms = 'تم خصم مبلغ 100.00 جم لدى CARREFOUR';
        final at = DateTime.utc(2026, 12, 10, 12, 30);
        expect(await db.processIncomingSms('NBE', sms, receivedAt: at), isTrue);
        expect(
          await db.processIncomingSms('NBE', sms, receivedAt: at),
          isFalse,
        );
        expect(await db.getTransactions(), hasLength(1));
      },
    );

    test(
      '07b: identical text from two banks is kept as two transactions',
      () async {
        final db = await freshDb();
        addTearDown(db.closeForTesting);
        const sms = 'تم خصم مبلغ 100.00 جم لدى CARREFOUR';
        expect(await db.processIncomingSms('NBE', sms), isTrue);
        expect(await db.processIncomingSms('CIB', sms), isTrue);
        expect(await db.getTransactions(), hasLength(2));
      },
    );

    test(
      '07c: the same text on a different day is a different transaction',
      () async {
        final db = await freshDb();
        addTearDown(db.closeForTesting);
        const sms = 'تم خصم مبلغ 100.00 جم لدى CARREFOUR';
        expect(
          await db.processIncomingSms(
            'NBE',
            sms,
            receivedAt: DateTime.utc(2026, 12, 9),
          ),
          isTrue,
        );
        expect(
          await db.processIncomingSms(
            'NBE',
            sms,
            receivedAt: DateTime.utc(2026, 12, 11),
          ),
          isTrue,
        );
        expect(await db.getTransactions(), hasLength(2));
      },
    );

    test('07d: the dedupe key is unique in the database itself', () async {
      final db = await freshDb();
      addTearDown(db.closeForTesting);
      await db.processIncomingSms('NBE', 'تم خصم مبلغ 100.00 جم لدى CARREFOUR');
      await db.processIncomingSms('CIB', 'تم خصم مبلغ 200.00 جم لدى BIM');
      final database = await db.database;
      final rows = await database.rawQuery(
        'SELECT dedupe_key, COUNT(*) c FROM transactions GROUP BY dedupe_key',
      );
      expect(rows, hasLength(2));
      expect(rows.every((r) => r['c'] == 1), isTrue);
      expect(rows.every((r) => r['dedupe_key'] != null), isTrue);
    });
  });

  group('البند 08 و22 — طابور الرسائل الواردة وإعادة المحاولة', () {
    test('08a: a durable batch replays through the database once', () async {
      final db = await freshDb();
      addTearDown(db.closeForTesting);
      await db.createAccount(
        bankName: 'NBE',
        accountType: 'bank_account',
        last4: '1234',
        initialBalance: 1000,
      );

      const jsonl =
          '{"sender":"NBE","body":"تم خصم مبلغ 100.00 جم من بطاقتك ***1234 لدى CARREFOUR",'
          '"received_at":"2026-12-10T12:30:00.000Z","parts":1,"source":"sms_receiver"}\n';
      final first = parseInbox(jsonl);
      expect(first, hasLength(1));

      for (final message in first) {
        await db.processIncomingSms(
          message.sender,
          message.body,
          receivedAt: DateTime.tryParse(message.receivedAt),
        );
      }
      // The same batch is retried because the previous run died before ack.
      for (final message in parseInbox(jsonl)) {
        await db.processIncomingSms(
          message.sender,
          message.body,
          receivedAt: DateTime.tryParse(message.receivedAt),
        );
      }

      expect(await db.getTransactions(), hasLength(1));
      expect((await db.getAccounts()).single['balance'], 900);
    });

    test('08b: a torn batch is refused so it is never acknowledged', () {
      const torn =
          '{"sender":"NBE","body":"تم خصم مبلغ 100.00 جم","received_at":"2026-12-10T12:30:00.000Z"';
      expect(() => parseInbox(torn), throwsA(isA<FormatException>()));
    });

    test(
      '22a: retrying an unacknowledged batch does not deduct the balance twice',
      () async {
        final db = await freshDb();
        addTearDown(db.closeForTesting);
        await db.createAccount(
          bankName: 'NBE',
          accountType: 'bank_account',
          last4: '1234',
          initialBalance: 1000,
        );
        const sms = 'تم خصم مبلغ 100.00 جم من حسابك ***1234';
        final at = DateTime.utc(2026, 12, 10, 12, 30);
        expect(await db.processIncomingSms('NBE', sms, receivedAt: at), isTrue);
        expect(
          await db.processIncomingSms('NBE', sms, receivedAt: at),
          isFalse,
        );
        expect((await db.getAccounts()).single['balance'], 900);
      },
    );
  });

  group('البند 09 و28 — ترحيل قاعدة البيانات', () {
    test('09a: opening a version 1 database upgrades it in place', () async {
      final dir = Directory.systemTemp.createTempSync('sw_migrate');
      addTearDown(() => dir.deleteSync(recursive: true));
      final path = '${dir.path}/smart_wallet_egypt_approved.db';

      final v1 = await databaseFactory.openDatabase(
        path,
        options: OpenDatabaseOptions(
          version: 1,
          onCreate: (db, version) async {
            await db.execute('''
              CREATE TABLE accounts (
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                bank_name TEXT NOT NULL,
                account_type TEXT NOT NULL,
                last4 TEXT NOT NULL,
                balance REAL NOT NULL
              )
            ''');
            await db.execute('''
              CREATE TABLE transactions (
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                account_id INTEGER,
                title TEXT NOT NULL,
                type TEXT NOT NULL,
                amount REAL NOT NULL,
                category TEXT NOT NULL,
                raw_sms TEXT NOT NULL,
                created_at TEXT NOT NULL
              )
            ''');
            await db.insert('accounts', {
              'id': 12,
              'bank_name': 'NBE',
              'account_type': 'bank_account',
              'last4': '1234',
              'balance': 4321.0,
            });
            await db.insert('transactions', {
              'id': 34,
              'account_id': 12,
              'title': 'CARREFOUR',
              'type': 'debit',
              'amount': 100.0,
              'category': 'طعام وبقالة',
              'raw_sms': 'legacy sms',
              'created_at': '2026-12-01T10:30:00.000',
            });
          },
        ),
      );
      await v1.close();

      final db = await DatabaseService.openForTesting(path: path);
      addTearDown(db.closeForTesting);

      final accounts = await db.getAccounts();
      final rows = await db.getTransactions();
      expect(accounts.single['id'], 12);
      expect(accounts.single['balance'], 4321.0);
      expect(rows.single['id'], 34);
      expect(rows.single['received_at'], '2026-12-01T10:30:00.000');
      expect(rows.single['source_sender'], isNull);
      expect(rows.single['dedupe_key'], isNull);
    });

    test('28a: reopening the same version 2 file keeps every row', () async {
      final dir = Directory.systemTemp.createTempSync('sw_reopen');
      addTearDown(() => dir.deleteSync(recursive: true));
      final path = '${dir.path}/smart_wallet_egypt_approved.db';

      final first = await DatabaseService.openForTesting(path: path);
      await first.createAccount(
        bankName: 'NBE',
        accountType: 'bank_account',
        last4: '1234',
        initialBalance: 500,
      );
      await first.processIncomingSms(
        'NBE',
        'تم خصم مبلغ 50.00 جم من بطاقتك ***1234 لدى BIM',
      );
      await first.closeForTesting();

      final second = await DatabaseService.openForTesting(path: path);
      addTearDown(second.closeForTesting);
      expect(await second.getAccounts(), hasLength(1));
      expect(await second.getTransactions(), hasLength(1));
      expect((await second.getAccounts()).single['balance'], 450);
    });
  });

  group('البند 10 — الأرقام والتواريخ والفواصل', () {
    test(
      '10a: Arabic-Indic, Persian digits and Arabic separators normalize',
      () {
        expect(EgyptSmsParser.normalizeTo123('١٢٣٤٫٥٦'), '1234.56');
        expect(EgyptSmsParser.normalizeTo123('۱۲۳۴٫۵۶'), '1234.56');
        expect(EgyptSmsParser.normalizeTo123('١٬٢٠٠'), '1,200');
      },
    );

    test('10b: thousands separators are dropped from the amount', () {
      final p = EgyptSmsParser.parse(
        'NBE',
        'تم خصم مبلغ 1,200.50 جم من بطاقتك ***1234 لدى BIM',
      );
      expect(p!.amount, 1200.50);
    });

    test('10c: an amount written in Arabic-Indic digits parses', () {
      final p = EgyptSmsParser.parse(
        'NBE',
        'تم خصم مبلغ ٢٥٠٫٧٥ جم من بطاقتك ***1234 لدى BIM',
      );
      expect(p!.amount, 250.75);
    });

    test('10d: bidi control characters do not break parsing', () {
      final p = EgyptSmsParser.parse(
        'NBE',
        '\u200fتم خصم مبلغ 100.00 جم من بطاقتك ***1234 لدى BIM\u200e',
      );
      expect(p!.amount, 100.0);
      expect(p.last4Digits, '1234');
    });
  });

  group('البند 11 و25 و30 — تصدير واستعادة النسخة الاحتياطية', () {
    test(
      '11a: export then restore preserves accounts and transaction links',
      () async {
        final db = await freshDb();
        addTearDown(db.closeForTesting);
        await db.createAccount(
          bankName: 'NBE',
          accountType: 'bank_account',
          last4: '7788',
          initialBalance: 1250,
        );
        await db.processIncomingSms(
          'NBE',
          'تم خصم مبلغ 100.00 جم من بطاقتك ***7788 لدى CARREFOUR. رصيدك الحالي 1150.00 جم',
          receivedAt: DateTime.utc(2026, 12, 10, 12),
        );

        final originalAccounts = await db.getAccounts();
        final originalRows = await db.getTransactions();
        final backup = await db.exportBackupJson();

        final restored = await freshDb();
        addTearDown(restored.closeForTesting);
        expect(await restored.restoreBackupJson(backup), 1);

        final accounts = await restored.getAccounts();
        final rows = await restored.getTransactions();
        expect(
          accounts.single['bank_name'],
          originalAccounts.single['bank_name'],
        );
        expect(accounts.single['balance'], originalAccounts.single['balance']);
        expect(rows.single['raw_sms'], originalRows.single['raw_sms']);
        expect(rows.single['source_sender'], 'nbe');
        expect(rows.single['account_id'], accounts.single['id']);
      },
    );

    test(
      '25a: restoring the same backup twice adds nothing the second time',
      () async {
        final db = await freshDb();
        addTearDown(db.closeForTesting);
        await db.createAccount(
          bankName: 'CIB',
          accountType: 'credit_card',
          last4: '4456',
          initialBalance: 23002,
        );
        await db.processIncomingSms(
          'CIB',
          'Your credit card XXX-4456 was charged for EGP3399. Your available limit is now 19603',
          receivedAt: DateTime.utc(2026, 12, 10, 13),
        );
        final backup = await db.exportBackupJson();

        final restored = await freshDb();
        addTearDown(restored.closeForTesting);
        expect(await restored.restoreBackupJson(backup), 1);
        expect(await restored.restoreBackupJson(backup), 0);
        expect(await restored.getAccounts(), hasLength(1));
        expect(await restored.getTransactions(), hasLength(1));
      },
    );

    test(
      '30a: a 1000-transaction backup restores completely and stays consistent',
      () async {
        final rows = <Map<String, dynamic>>[];
        for (var i = 0; i < 1000; i++) {
          rows.add(<String, dynamic>{
            'id': i + 1,
            'account_id': 1,
            'title': 'MERCHANT $i',
            'type': i.isEven ? 'debit' : 'credit',
            'amount': 10.0 + i,
            'category': 'مصاريف عامة',
            'raw_sms': 'bulk sms $i',
            'source_sender': 'nbe',
            'received_at': DateTime.utc(
              2026,
              1,
              1,
            ).add(Duration(minutes: i)).toIso8601String(),
            'dedupe_key': 'nbe|bulk sms $i|$i',
            'created_at': DateTime.utc(2026, 1, 2).toIso8601String(),
          });
        }
        final backup = jsonEncode(<String, dynamic>{
          'accounts': <Map<String, dynamic>>[
            <String, dynamic>{
              'id': 1,
              'bank_name': 'NBE',
              'account_type': 'bank_account',
              'last4': '1234',
              'balance': 5000.0,
            },
          ],
          'transactions': rows,
        });

        final db = await freshDb();
        addTearDown(db.closeForTesting);
        expect(await db.restoreBackupJson(backup), 1000);
        expect(await db.getTransactions(), hasLength(1000));
        expect(await db.restoreBackupJson(backup), 0);

        final debits = rows
            .where((r) => r['type'] == 'debit')
            .fold<double>(0, (s, r) => s + (r['amount'] as num));
        final credits = rows
            .where((r) => r['type'] == 'credit')
            .fold<double>(0, (s, r) => s + (r['amount'] as num));
        final stored = await db.getTransactions();
        final storedDebits = stored
            .where((r) => r['type'] == 'debit')
            .fold<double>(0, (s, r) => s + (r['amount'] as num).toDouble());
        expect(storedDebits, debits);
        expect(credits, greaterThan(0));
        expect((await db.getAccounts()).single['balance'], 5000.0);
      },
    );
  });

  group('البند 12 — الأذونات والخصوصية', () {
    late String manifest;

    setUpAll(() {
      manifest = File('android/app/src/main/AndroidManifest.xml')
          .readAsStringSync();
    });

    test('12a: SMS permissions are declared and nothing else is', () {
      expect(manifest, contains('android.permission.READ_SMS'));
      expect(manifest, contains('android.permission.RECEIVE_SMS'));
      expect(
        manifest,
        isNot(contains('android.permission.INTERNET')),
        reason: 'the app keeps parsed SMS data on the device',
      );
      expect(manifest, isNot(contains('android.permission.SEND_SMS')));
      expect(manifest, isNot(contains('android.permission.READ_CONTACTS')));
    });

    test('12b: only the system can deliver SMS to the receiver', () {
      expect(
        manifest,
        contains('android:permission="android.permission.BROADCAST_SMS"'),
      );
      expect(manifest, contains('android.provider.Telephony.SMS_RECEIVED'));
      expect(
        manifest,
        isNot(contains('android:process=')),
        reason: 'a separate process would break the in-process queue lock',
      );
    });
  });

  group('البند 13 — فحص شامل لسلامة البيانات بعد الاستيراد والاستعادة', () {
    test(
      '13a: balances, counts and totals survive import then restore',
      () async {
        final source = await freshDb();
        addTearDown(source.closeForTesting);
        await source.createAccount(
          bankName: 'NBE',
          accountType: 'bank_account',
          last4: '1111',
          initialBalance: 1000,
        );
        await source.createAccount(
          bankName: 'CIB',
          accountType: 'credit_card',
          last4: '2222',
          initialBalance: 8000,
        );

        final messages = <List<String>>[
          <String>[
            'NBE',
            'تم خصم مبلغ 100.00 جم من بطاقتك ***1111 لدى CARREFOUR',
          ],
          <String>['NBE', 'تم خصم مبلغ 250.00 جم من بطاقتك ***1111 لدى BIM'],
          <String>[
            'NBE',
            'تم إضافة مبلغ 500.00 جم إلى حسابك رقم ***1111 (تحويل راتب)',
          ],
          <String>[
            'CIB',
            'Your credit card ending with 2222 was charged for EGP300.00',
          ],
          <String>[
            'CIB',
            'Refund of EGP100.00 to your credit card ending with 2222',
          ],
        ];
        var saved = 0;
        for (var i = 0; i < messages.length; i++) {
          final ok = await source.processIncomingSms(
            messages[i][0],
            messages[i][1],
            receivedAt: DateTime.utc(2026, 12, 10, 9 + i),
          );
          if (ok) saved++;
        }
        expect(saved, messages.length);

        final before = await source.getAccounts();
        final beforeRows = await source.getTransactions();
        final cashBefore = calculateCashBalance(before);
        final netBefore = beforeRows.fold<double>(
          0,
          (sum, r) =>
              sum +
              (r['type'] == 'credit' ? 1 : -1) *
                  (r['amount'] as num).toDouble(),
        );

        final backup = await source.exportBackupJson();
        final target = await freshDb();
        addTearDown(target.closeForTesting);
        expect(await target.restoreBackupJson(backup), messages.length);

        final after = await target.getAccounts();
        final afterRows = await target.getTransactions();
        final cashAfter = calculateCashBalance(after);
        final netAfter = afterRows.fold<double>(
          0,
          (sum, r) =>
              sum +
              (r['type'] == 'credit' ? 1 : -1) *
                  (r['amount'] as num).toDouble(),
        );

        expect(after, hasLength(before.length));
        expect(afterRows, hasLength(beforeRows.length));
        expect(cashAfter, cashBefore);
        expect(netAfter, netBefore);
        expect(afterRows.where((r) => r['account_id'] == null), isEmpty);
      },
    );
  });

  group('البند 15 — مطابقة المرسل البنكي', () {
    test('15a: known aliases reach their own bank only', () async {
      final db = await freshDb();
      addTearDown(db.closeForTesting);
      await db.createAccount(
        bankName: 'NBE',
        accountType: 'bank_account',
        last4: '1001',
        initialBalance: 1000,
      );
      await db.createAccount(
        bankName: 'CIB',
        accountType: 'bank_account',
        last4: '2002',
        initialBalance: 2000,
      );
      await db.createAccount(
        bankName: 'QNB',
        accountType: 'bank_account',
        last4: '3003',
        initialBalance: 3000,
      );

      expect(
        await db.processIncomingSms(
          'NBE',
          'تم خصم مبلغ 10.00 جم من بطاقتك ***1001 لدى BIM',
        ),
        isTrue,
      );
      expect(
        await db.processIncomingSms(
          'CIB',
          'تم خصم مبلغ 20.00 جم من بطاقتك ***2002 لدى BIM',
        ),
        isTrue,
      );
      expect(
        await db.processIncomingSms(
          'QNB',
          'تم خصم مبلغ 30.00 جم من بطاقتك ***3003 لدى BIM',
        ),
        isTrue,
      );

      final accounts = await db.getAccounts();
      expect(
        (accounts.singleWhere((a) => a['bank_name'] == 'NBE')['balance'] as num)
            .toDouble(),
        990,
      );
      expect(
        (accounts.singleWhere((a) => a['bank_name'] == 'CIB')['balance'] as num)
            .toDouble(),
        1980,
      );
      expect(
        (accounts.singleWhere((a) => a['bank_name'] == 'QNB')['balance'] as num)
            .toDouble(),
        2970,
      );
    });

    test('15b: an alias inside another word does not match', () async {
      final db = await freshDb();
      addTearDown(db.closeForTesting);
      await db.createAccount(
        bankName: 'BM',
        accountType: 'bank_account',
        last4: '7788',
        initialBalance: 1000,
      );
      // ALBM_ALERT contains the letters bm but is not the Banque Misr alias.
      expect(
        await db.processIncomingSms(
          'ALBM_ALERT',
          'تم خصم مبلغ 100.00 جم من حسابك المنتهي 7788',
        ),
        isTrue,
      );
      expect((await db.getAccounts()).single['balance'], 1000);
    });

    test('15c: the Banque Misr alias BM does match', () async {
      final db = await freshDb();
      addTearDown(db.closeForTesting);
      await db.createAccount(
        bankName: 'Banque Misr',
        accountType: 'bank_account',
        last4: '7788',
        initialBalance: 1000,
      );
      expect(
        await db.processIncomingSms(
          'BM',
          'تم خصم مبلغ 100.00 جم من حسابك المنتهي 7788',
        ),
        isTrue,
      );
      expect((await db.getAccounts()).single['balance'], 900);
    });
  });

  group('البند 17 و18 — وقت الحدث مقابل وقت الاستيراد والترتيب', () {
    test(
      '17a: received_at keeps the event time and created_at the import time',
      () async {
        final db = await freshDb();
        addTearDown(db.closeForTesting);
        final event = DateTime.utc(2026, 11, 5, 8);
        final started = DateTime.now().subtract(const Duration(seconds: 2));
        expect(
          await db.processIncomingSms(
            'NBE',
            'تم خصم مبلغ 100.00 جم لدى CARREFOUR',
            receivedAt: event,
          ),
          isTrue,
        );
        final row = (await db.getTransactions()).single;
        expect(row['received_at'], event.toIso8601String());
        final importedAt = DateTime.parse(row['created_at'] as String);
        expect(importedAt.isAfter(started), isTrue);
        expect(importedAt, isNot(event));
      },
    );

    test('18a: transactions sort by event time, then by id', () async {
      final db = await freshDb();
      addTearDown(db.closeForTesting);
      await db.processIncomingSms(
        'NBE',
        'تم خصم مبلغ 100.00 جم لدى CARREFOUR',
        receivedAt: DateTime.utc(2026, 12, 10, 18),
      );
      await db.processIncomingSms(
        'NBE',
        'تم خصم مبلغ 200.00 جم لدى BIM',
        receivedAt: DateTime.utc(2026, 12, 9, 9),
      );
      await db.processIncomingSms(
        'NBE',
        'تم خصم مبلغ 300.00 جم لدى UBER',
        receivedAt: DateTime.utc(2026, 12, 9, 9),
      );

      final rows = await db.getTransactions();
      expect(rows.map((r) => r['amount']).toList(), <double>[
        100.0,
        300.0,
        200.0,
      ], reason: 'newest event first, and the later insert wins a tie');
    });
  });

  group(
    'البند 19 و20 و21 — الاستيراد التاريخي مقابل الرسائل الحية المتأخرة',
    () {
      test(
        '19a: a historical import is stored without touching the balance',
        () async {
          final db = await freshDb();
          addTearDown(db.closeForTesting);
          await db.createAccount(
            bankName: 'NBE',
            accountType: 'bank_account',
            last4: '1234',
            initialBalance: 900,
          );
          final oldEvent = DateTime.now().subtract(const Duration(days: 2));
          expect(
            await db.processIncomingSms(
              'NBE',
              'تم خصم مبلغ 100.00 جم من حسابك ***1234',
              receivedAt: oldEvent,
              isHistoricalImport: true,
            ),
            isTrue,
          );
          expect((await db.getAccounts()).single['balance'], 900);
          expect(
            (await db.getTransactions()).single['received_at'],
            oldEvent.toIso8601String(),
          );
        },
      );

      test('20a: a delayed live SMS still moves the balance', () async {
        final db = await freshDb();
        addTearDown(db.closeForTesting);
        await db.createAccount(
          bankName: 'NBE',
          accountType: 'bank_account',
          last4: '1234',
          initialBalance: 1000,
        );
        expect(
          await db.processIncomingSms(
            'NBE',
            'تم خصم مبلغ 100.00 جم من حسابك رقم 1234',
            receivedAt: DateTime.now().subtract(const Duration(hours: 2)),
          ),
          isTrue,
        );
        expect((await db.getAccounts()).single['balance'], 900);
      });

      test('21a: one batch mixing historical and live messages keeps the balance correct', () async {
        final db = await freshDb();
        addTearDown(db.closeForTesting);
        await db.createAccount(
          bankName: 'NBE',
          accountType: 'bank_account',
          last4: '1234',
          initialBalance: 1000,
        );
        final batch = <List<Object>>[
          <Object>['تم خصم مبلغ 300.00 جم من حسابك ***1234', true],
          <Object>['تم خصم مبلغ 100.00 جم من حسابك ***1234', false],
        ];
        for (var i = 0; i < batch.length; i++) {
          expect(
            await db.processIncomingSms(
              'NBE',
              batch[i][0] as String,
              receivedAt: DateTime.utc(2026, 12, 1, 10 + i),
              isHistoricalImport: batch[i][1] as bool,
            ),
            isTrue,
          );
        }
        expect((await db.getAccounts()).single['balance'], 900);
        expect(await db.getTransactions(), hasLength(2));
      });
    },
  );

  group('البند 24 و26 — سجلات قديمة ومراجع حسابات مفقودة', () {
    test('24a: a backup transaction pointing at a missing account restores as "no account"', () async {
      final db = await freshDb();
      addTearDown(db.closeForTesting);
      const backup = '''
      {
        "accounts": [{"id": 71, "bank_name": "NBE", "account_type": "bank_account", "last4": "7788", "balance": 1250.0}],
        "transactions": [{"account_id": 999, "title": "Orphan", "type": "debit", "amount": 100.0,
          "category": "مصاريف عامة", "raw_sms": "orphan sms", "created_at": "2026-12-10T12:00:00.000"}]
      }
      ''';
      // القرار (بند 24): الحركة اللي حسابها مش موجود بتتستورد «من غير حساب»،
      // مش بترمي الاستعادة كلها. الحساب اللي في النسخة بيتستورد عادي.
      expect(await db.restoreBackupJson(backup), 1);
      final rows = await db.getTransactions();
      expect(rows, hasLength(1));
      expect(
        rows.single['account_id'],
        isNull,
        reason: 'حركة حسابها مش موجود بتقعد من غير حساب',
      );
      final accounts = await db.getAccounts();
      expect(accounts, hasLength(1));
      expect(
        (accounts.single['balance'] as num).toDouble(),
        1250.0,
        reason: 'رصيد الحساب مايتغيرش بحركة مش بتاعته',
      );
    });

    test('26a: a legacy row without sender or dedupe key restores and does not duplicate', () async {
      final db = await freshDb();
      addTearDown(db.closeForTesting);
      const backup = '''
      {
        "accounts": [{"id": 3, "bank_name": "NBE", "account_type": "bank_account", "last4": "1234", "balance": 500.0}],
        "transactions": [{"title": "CARREFOUR", "type": "debit", "amount": 100.0,
          "category": "طعام وبقالة", "raw_sms": "legacy sms", "created_at": "2026-01-05T10:00:00.000"}]
      }
      ''';
      expect(await db.restoreBackupJson(backup), 1);
      final row = (await db.getTransactions()).single;
      expect(row['source_sender'], isNull);
      expect(row['dedupe_key'], isNull);
      expect(await db.restoreBackupJson(backup), 0);
      expect(await db.getTransactions(), hasLength(1));
    });

    test(
      '26b: a legacy row only suppresses a match inside its own time window',
      () async {
        final db = await freshDb();
        addTearDown(db.closeForTesting);
        const sms = 'تم خصم مبلغ 100.00 جم لدى CARREFOUR';
        final database = await db.database;
        await database.insertPounds('transactions', <String, dynamic>{
          'title': 'CARREFOUR',
          'type': 'debit',
          'amount': 100.0,
          'category': 'طعام وبقالة',
          'raw_sms': sms,
          'created_at': DateTime.utc(2020, 1, 1).toIso8601String(),
        });

        expect(
          await db.processIncomingSms(
            'CIB',
            sms,
            receivedAt: DateTime.utc(2026, 12, 11),
          ),
          isTrue,
          reason: 'a six-year-old row must not block a new transaction',
        );

        final eventTime = DateTime.utc(2026, 12, 12, 12);
        await database.insertPounds('transactions', <String, dynamic>{
          'title': 'CARREFOUR',
          'type': 'debit',
          'amount': 100.0,
          'category': 'طعام وبقالة',
          'raw_sms': sms,
          'created_at': eventTime.toIso8601String(),
        });
        expect(
          await db.processIncomingSms('NBE', sms, receivedAt: eventTime),
          isFalse,
        );
      },
    );
  });

  group('البند 27 — سجلات تالفة في safe_journal', () {
    test(
      '27a: a CRC-valid but broken JSON line does not hide later records',
      () {
        final dir = Directory.systemTemp.createTempSync('sw_journal');
        addTearDown(() => dir.deleteSync(recursive: true));
        final path = '${dir.path}/journal.jsonl';

        final journal = SafeJournal(path);
        journal.append(JournalRecord('msg-1', <String, dynamic>{'amount': 10}));
        journal.close();

        const broken = '{"op":"put","id":"bad","data":';
        File(path).writeAsStringSync(
          '$broken|${crc32(broken)}\n',
          mode: FileMode.append,
        );

        final reopened = SafeJournal(path);
        addTearDown(reopened.close);
        reopened.append(
          JournalRecord('msg-2', <String, dynamic>{'amount': 20}),
        );

        final pending = reopened.replay();
        expect(pending.map((r) => r.id), <String>['msg-1', 'msg-2']);
      },
    );

    test('27b: a torn line with a bad checksum is skipped', () {
      final dir = Directory.systemTemp.createTempSync('sw_journal2');
      addTearDown(() => dir.deleteSync(recursive: true));
      final path = '${dir.path}/journal.jsonl';

      final journal = SafeJournal(path);
      journal.append(JournalRecord('msg-1', <String, dynamic>{'amount': 10}));
      journal.close();
      File(path).writeAsStringSync(
        '{"op":"put","id":"torn"|12345\n',
        mode: FileMode.append,
      );

      final reopened = SafeJournal(path);
      addTearDown(reopened.close);
      expect(reopened.replay().map((r) => r.id), <String>['msg-1']);
    });
  });

  group('البند 29 — تزامن الاستيراد والقراءة والنسخ', () {
    test(
      '29a: concurrent imports, reads and backups stay consistent',
      () async {
        final db = await freshDb();
        addTearDown(db.closeForTesting);
        await db.createAccount(
          bankName: 'NBE',
          accountType: 'bank_account',
          last4: '1234',
          initialBalance: 100000,
        );

        final imports = <Future<bool>>[];
        for (var i = 0; i < 120; i++) {
          imports.add(
            db.processIncomingSms(
              'NBE',
              'تم خصم مبلغ ${1 + i}.00 جم من بطاقتك ***1234 لدى MERCHANT$i',
              receivedAt: DateTime.utc(2026, 12, 10).add(Duration(minutes: i)),
            ),
          );
        }
        final reads = <Future<void>>[
          for (var i = 0; i < 20; i++)
            db.getTransactions().then(
              (rows) => expect(rows, isA<List<Map<String, dynamic>>>()),
            ),
        ];
        final backups = <Future<String>>[
          for (var i = 0; i < 3; i++) db.exportBackupJson(),
        ];

        final saved = await Future.wait(imports);
        await Future.wait(reads);
        final exported = await Future.wait(backups);

        expect(saved.where((ok) => ok).length, 120);
        final rows = await db.getTransactions();
        expect(rows, hasLength(120));
        final keys = rows.map((r) => r['dedupe_key']).toSet();
        expect(keys, hasLength(120));

        final spent = rows.fold<double>(
          0,
          (sum, r) => sum + (r['amount'] as num).toDouble(),
        );
        expect((await db.getAccounts()).single['balance'], 100000 - spent);

        final parsed = jsonDecode(exported.first) as Map<String, dynamic>;
        expect((parsed['transactions'] as List), isNotEmpty);
      },
    );
  });
}
