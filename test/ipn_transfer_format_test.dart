// رسالة خصم تحويل إنستاباي بصيغة «account XXX675 through IPN» — الصيغة اللي
// بعتها المستخدم من تليفونه.
//
// اللي بيتحاسب: المبلغ، الاتجاه، الذيل المقنّع (X675 مش 675 ومش فاضي)،
// التاريخ بصيغة d-M-yyyy من غير صفر بادي، المرجع، وربط الحساب: ذيل فيه خانة
// مقنّعة بيتطابق بآخر ٣ أرقام، والذيل الرقمي الكامل بيفضل مطابقة ٤ أرقام.
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/main.dart' as app;
import 'package:flutter/material.dart';
import 'package:smart_bank_tracker_egypt/bank_card_theme.dart';
import 'package:smart_bank_tracker_egypt/operation_label.dart';
import 'package:smart_bank_tracker_egypt/transaction_card.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'db_isolation.dart';

const String _ipnSms =
    'Transfer of EGP 200.50 has been instantly debited from your account '
    'XXX675 through IPN on 18-1-2026 10:48 with Ref. c2f8ce1b.';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(isolateTestDatabases);
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  test('الفورمات الجديد بيتقري كله صح', () {
    final app.ParsedSmsResult? parsed = app.EgyptSmsParser.parse(
      'IPN',
      _ipnSms,
    );
    expect(parsed, isNotNull);

    expect(parsed!.amount, 200.50, reason: 'المبلغ');
    expect(parsed.type, 'debit', reason: 'خصم');
    expect(
      parsed.last4Digits,
      'X675',
      reason: 'الذيل زي ما الرسالة كتبته: أول خانة مقنّعة',
    );
    expect(parsed.tailDigits, '675');
    expect(parsed.tailIsMasked, isTrue);
    expect(
      parsed.eventAt,
      DateTime(2026, 1, 18, 10, 48),
      reason: 'd-M-yyyy من غير صفر بادي، والوقت من غير ثواني',
    );
    expect(parsed.reference, 'c2f8ce1b');
    expect(
      parsed.merchant,
      'تحويل إنستاباي',
      reason: 'مفيش مستفيد مسمّى، فالعنوان نوع العملية',
    );
    expect(parsed.category, 'تحويلات');
    expect(parsed.operation, OperationKind.instaPayTransfer);
  });

  test('الذيل المقنّع بيربط حساب آخره 675', () async {
    final app.DatabaseService db = await app.DatabaseService.openForTesting();
    await db.addAccount(
      bankName: 'CIB',
      accountType: 'debit_card',
      last4: '1675',
      initialBalance: 1000,
    );
    await db.addAccount(
      bankName: 'CIB',
      accountType: 'debit_card',
      last4: '6751',
      initialBalance: 2000,
    );

    // المرسل CIB عشان مطابقة البنك، والذيل هو اللي بيتحاسب.
    await db.importSms('CIB', _ipnSms);
    final Map<String, dynamic> row = (await db.getTransactions()).single;
    final List<Map<String, dynamic>> accounts = await db.getAccounts();
    final Map<String, dynamic> linked = accounts.firstWhere(
      (Map<String, dynamic> a) => a['id'] == row['account_id'],
    );
    expect(
      linked['last4'],
      '1675',
      reason: 'آخر ٣ أرقام 675، والخانة الرابعة مش مهمة في الذيل المقنّع',
    );
    expect(
      row['account_tail'],
      'X675',
      reason: 'الذيل المعروض محفوظ زي ما الرسالة كتبته',
    );
    expect(row['title'], 'تحويل إنستاباي');
    expect(row['category'], 'تحويلات');
    await db.closeForTesting();
  });

  test('الذيل الرقمي الكامل لسه مطابقة ٤ أرقام بالظبط', () async {
    final app.DatabaseService db = await app.DatabaseService.openForTesting();
    await db.addAccount(
      bankName: 'CIB',
      accountType: 'debit_card',
      last4: '1520',
      initialBalance: 2000,
    );
    await db.addAccount(
      bankName: 'CIB',
      accountType: 'debit_card',
      last4: '6520',
      initialBalance: 3000,
    );

    await db.importSms(
      'CIB',
      'Your Credit Card ending with 6520 was used for EGP 1,240.50 at '
          'CARREFOUR EGYPT on 10-DEC-2026 18:20.',
    );
    final Map<String, dynamic> row = (await db.getTransactions()).single;
    final Map<String, dynamic> linked = (await db.getAccounts()).firstWhere(
      (Map<String, dynamic> a) => a['id'] == row['account_id'],
    );
    expect(
      linked['last4'],
      '6520',
      reason: '٦٥٢٠ مش ١٥٢٠: الذيل الرقمي بيتطابق كامل',
    );
    await db.closeForTesting();
  });

  test('من غير وقت من الصندوق، تاريخ الرسالة هو اللي بيتسجل', () async {
    final app.DatabaseService db = await app.DatabaseService.openForTesting();
    await db.importSms('IPN', _ipnSms); // مفيش receivedAt
    final Map<String, dynamic> row = (await db.getTransactions()).single;
    final DateTime stored = DateTime.parse(row['received_at'] as String);
    expect(
      stored,
      DateTime(2026, 1, 18, 10, 48),
      reason: 'الرسالة قالت تاريخها، فمينفعش تتسجل «دلوقتي»',
    );
    await db.closeForTesting();
  });

  test('رسالة إنستاباي العربي من غير رقم حساب: مفيش ذيل، ومفيش تاريخ', () {
    final app.ParsedSmsResult? parsed = app.EgyptSmsParser.parse(
      'InstaPay',
      'تم تنفيذ معاملة تحويل لحظي بمبلغ 2,500.00 جم إلى '
          'ahmed.ali@instapay بنجاح. رقم المرجع 610948271.',
    );
    expect(parsed, isNotNull);
    expect(parsed!.amount, 2500.00);
    expect(parsed.type, 'debit');
    expect(parsed.last4Digits, isNull, reason: 'الرسالة مافهاش رقم حساب خالص');
    expect(
      parsed.merchant,
      'ahmed.ali@instapay',
      reason: 'الرسالة سمّت المستفيد، فاسمه هو العنوان',
    );
    expect(parsed.category, 'تحويلات');
    expect(parsed.reference, '610948271');
    expect(parsed.eventAt, isNull, reason: 'الرسالة مافهاش تاريخ');
  });

  testWidgets('«مفيش رقم حساب» مش «مش مقروء»', (WidgetTester tester) async {
    Future<void> pumpCard({required bool noNumber, String? last4}) =>
        tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: TransactionCard(
                  width: 380,
                  data: TransactionCardData(
                    bankTheme: kFallbackCardTheme,
                    amount: 2500,
                    direction: TxDirection.expense,
                    merchant: 'ahmed.ali@instapay',
                    dateText: '18/01/2026',
                    last4: last4,
                    noAccountNumber: noNumber,
                  ),
                ),
              ),
            ),
          ),
        );

    await pumpCard(noNumber: true);
    await tester.pumpAndSettle();
    expect(find.text('الرسالة مافهاش رقم حساب'), findsOneWidget);
    expect(find.text('مش مقروء'), findsNothing);

    // ذيل فيه خانة مقنّعة بيتعرض زي ما هو.
    await pumpCard(noNumber: false, last4: 'X675');
    await tester.pumpAndSettle();
    expect(find.text('X675'), findsOneWidget);
    expect(find.textContaining('••••'), findsNothing);

    // الذيل الرقمي الكامل بيتعرض بنقط.
    await pumpCard(noNumber: false, last4: '6520');
    await tester.pumpAndSettle();
    expect(find.text('•••• 6520'), findsOneWidget);
  });

  // أشكال القناع: نجوم، حروف، وخليط. الأرقام الظاهرة هي اللي بتطلع، والخانة
  // المقنّعة الحقيقية بس هي اللي بتخلي الذيل ٣ أرقام.
  const String incoming =
      'You have received an Instant Transfer of EGP 3,000.00 from '
      'sara.m@instapay to your account MASK on 10/12/2026. Ref: 610948990.';
  for (final (String mask, String want) in <(String, String)>[
    ('**4512', '4512'),
    ('****4512', '4512'),
    ('XXX4512', '4512'),
    ('X*4512', '4512'),
    ('**X675', 'X675'),
  ]) {
    test('قناع $mask بيطلع $want', () {
      final app.ParsedSmsResult? parsed = app.EgyptSmsParser.parse(
        'BM',
        incoming.replaceAll('MASK', mask),
      );
      expect(parsed, isNotNull);
      expect(parsed!.last4Digits, want);
      expect(parsed.amount, 3000.00);
      expect(parsed.type, 'credit');
      expect(parsed.merchant, 'sara.m@instapay');
      expect(parsed.category, 'تحويلات');
      expect(parsed.reference, '610948990');
    });
  }

  test(
    'حسابين بنفس الذيل: البنك بيضيّق، ومن غير ما يضيّق بيفضل من غير حساب',
    () async {
      final app.DatabaseService db = await app.DatabaseService.openForTesting();
      await db.addAccount(
        bankName: 'NBE',
        accountType: 'debit_card',
        last4: '4512',
        initialBalance: 1000,
      );
      await db.addAccount(
        bankName: 'CIB',
        accountType: 'debit_card',
        last4: '4512',
        initialBalance: 2000,
      );

      // مرسل بيسمّي NBE: بيربط حساب NBE.
      await db.importSms('NBE', incoming.replaceAll('MASK', '**4512'));
      final Map<String, dynamic> linked = (await db.getTransactions()).first;
      final Map<String, dynamic> nbe = (await db.getAccounts()).firstWhere(
        (Map<String, dynamic> a) => a['bank_name'] == 'NBE',
      );
      expect(
        linked['account_id'],
        nbe['id'],
        reason: 'البنك اللي في المرسل هو اللي بيحسم بين حسابين بنفس الذيل',
      );

      // مرسل مش معروف: مفيش حسم، والصف بيفضل من غير حساب بدل ما يختار واحد.
      await db.importSms('VODAFONE', incoming.replaceAll('MASK', '**4512'));
      final List<Map<String, dynamic>> rows = await db.getTransactions();
      final Map<String, dynamic> ambiguous = rows.firstWhere(
        (Map<String, dynamic> t) => t['source_sender'] == 'vodafone',
      );
      expect(
        ambiguous['account_id'],
        isNull,
        reason: 'حسابين طابقوا ومفيش حسم: مفيش تخمين',
      );
      await db.closeForTesting();
    },
  );

  test('ذيل مقنّع بيطابق أكتر من حساب: بيفضل من غير حساب', () async {
    final app.DatabaseService db = await app.DatabaseService.openForTesting();
    await db.addAccount(
      bankName: 'NBE',
      accountType: 'debit_card',
      last4: '1675',
      initialBalance: 1000,
    );
    await db.addAccount(
      bankName: 'CIB',
      accountType: 'debit_card',
      last4: '2675',
      initialBalance: 2000,
    );
    await db.importSms('QNB', _ipnSms);
    final Map<String, dynamic> row = (await db.getTransactions()).single;
    expect(
      row['account_id'],
      isNull,
      reason: 'آخر ٣ أرقام طابقت حسابين، ومفيش حسم',
    );
    await db.closeForTesting();
  });

  test('الحساب المقفول ما بيتطابقش', () async {
    final app.DatabaseService db = await app.DatabaseService.openForTesting();
    await db.addAccount(
      bankName: 'NBE',
      accountType: 'debit_card',
      last4: '4512',
      initialBalance: 1000,
    );
    final Map<String, dynamic> account = (await db.getAccounts()).single;
    await db.replaceAccountWithNewIdentity(
      accountId: account['id'] as int,
      bankName: 'NBE',
      accountType: 'debit_card',
      last4: '9999',
      balance: 1000,
    );
    await db.importSms('NBE', incoming.replaceAll('MASK', '**4512'));
    final Map<String, dynamic> row = (await db.getTransactions()).single;
    expect(
      row['account_id'],
      isNull,
      reason: 'الحساب القديم مقفول، والجديد آخره 9999',
    );
    await db.closeForTesting();
  });
}
