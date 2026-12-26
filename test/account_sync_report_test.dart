// شاشة «مزامنة الحسابات» لازم تقول اللي حصل بالظبط: كام رسالة مخزّنة، كام
// واحدة اتطابقت، وكام واحدة لأ وليه — بالبنك وآخر الأرقام اللي فشلت، مش عدد
// سايب. ده اللي المستخدم كان واقف قدامه وهو شايف «مفيش معاملات جديدة» ومش
// فاهم ليه رسايله مابتتربطش.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/account_sync.dart';
import 'package:smart_bank_tracker_egypt/account_sync_dialog.dart';
import 'package:smart_bank_tracker_egypt/main.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

const String _cibName = 'البنك التجاري الدولي - CIB';
const String _nbeName = 'البنك الأهلي المصري - NBE';

String _debit(String tail, int amount, int serial) =>
    'تم خصم مبلغ $amount.00 جم من بطاقتك ***$tail لدى CARREFOUR رقم $serial.';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;
  late DatabaseService db;

  setUp(() async => db = await DatabaseService.openForTesting());
  tearDown(() async => db.closeForTesting());

  Future<void> import(
    String sender,
    String tail,
    int count, {
    int from = 0,
    DateTime? at,
  }) async {
    for (var i = from; i < from + count; i++) {
      await db.importSms(
        sender,
        _debit(tail, 100 + i, i),
        receivedAt: (at ?? DateTime(2026, 12, 10, 12, 0)).add(
          Duration(hours: i),
        ),
      );
    }
  }

  test('المزامنة بتعرض الرسايل المخزّنة كلها، مش الجديدة بس', () async {
    await db.clearAllForTesting();
    // رسايل قديمة، مستوردة من أسبوع، ومن غير حساب وقت الاستيراد.
    await import('CIB', '6520', 3, at: DateTime(2026, 12, 7, 9, 0));
    await db.addAccount(
      bankName: _cibName,
      accountType: 'debit_card',
      last4: '6520',
      initialBalance: 5000,
    );
    final AccountSyncPreview plan = await db.previewAccountSync();
    expect(plan.storedMessages, 3);
    expect(plan.unlinkedMessages, 3);
    expect(
      plan.links.length,
      3,
      reason: 'المزامنة بتبص على كل صف مخزّن، مش على اللي وصل بعد آخر مرة',
    );
  });

  test('المعاينة بتقسّم «مفيش حساب» بالبنك وآخر الأرقام', () async {
    await db.clearAllForTesting();
    await import('CIB', '6520', 2); // هتتربط
    await import('CIB', '9999', 1, from: 10); // مفيش حساب بالرقم ده
    await import('NBE', '4512', 2, from: 20); // مفيش حساب للبنك ده خالص
    await db.addAccount(
      bankName: _cibName,
      accountType: 'debit_card',
      last4: '6520',
      initialBalance: 5000,
    );

    final AccountSyncPreview plan = await db.previewAccountSync();
    expect(plan.storedMessages, 5);
    expect(plan.links.length, 2);
    expect(plan.skipCount(AccountSyncSkip.noAccount), 3);
    expect(plan.unmatched.length, 2, reason: 'مجموعتين: NBE/4512 و CIB/9999');
    // الأكتر عدداً الأول.
    expect(plan.unmatched.first.count, 2);
    expect(plan.unmatched.first.tail, '4512');
    expect(plan.unmatched.first.bank, contains('الأهلي'));
    expect(plan.unmatched.last.tail, '9999');
    expect(plan.unmatched.last.bank, contains('التجاري'));
  });

  test('الرسالة اللي المستخدم فكّها بإيده بتتقال كسبب، مش بتختفي', () async {
    await db.clearAllForTesting();
    await import('CIB', '6520', 2);
    await db.addAccount(
      bankName: _cibName,
      accountType: 'debit_card',
      last4: '6520',
      initialBalance: 5000,
    );
    final int first = (await db.getTransactions()).last['id'] as int;
    await db.updateTransactionFields(first, clearAccount: true);

    final AccountSyncPreview plan = await db.previewAccountSync();
    expect(plan.links.length, 1);
    expect(
      plan.skipCount(AccountSyncSkip.byHand),
      1,
      reason: 'المستخدم شالها من الحساب بإيده، والقرار ده بيتقال مش بيتخفي',
    );
  });

  group('نص الشاشة', () {
    Future<void> pump(WidgetTester tester, AccountSyncPreview preview) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: AccountSyncDialog(preview: preview)),
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('صفر مطابقة: العدد والبنك والرقم اللي فشلوا، مش «تم»', (
      tester,
    ) async {
      final preview = AccountSyncPreview(
        links: const <int, int>{},
        accounts: const <AccountSyncAccount>[],
        storedMessages: 25,
        linkedMessages: 0,
        skipped: const <AccountSyncSkip, int>{AccountSyncSkip.noAccount: 25},
        unmatched: const <AccountSyncUnmatched>[
          AccountSyncUnmatched(
            bank: 'البنك التجاري الدولي (CIB)',
            tail: '6520',
            count: 18,
          ),
          AccountSyncUnmatched(
            bank: 'البنك الأهلي المصري (NBE)',
            tail: '4512',
            count: 7,
          ),
        ],
      );
      await pump(tester, preview);
      expect(
        find.textContaining('ماطابقتش ولا رسالة من الـ25'),
        findsOneWidget,
      );
      expect(find.textContaining('مفيش حساب مفتوح بيطابق'), findsOneWidget);
      // السطر اللي المستخدم يقدر يعمل بيه حاجة: بنك + رقم + عدد.
      expect(
        find.textContaining(
          '18 رسالة • البنك التجاري الدولي (CIB) • آخر أرقام 6520',
        ),
        findsOneWidget,
      );
      expect(
        find.textContaining(
          '7 رسالة • البنك الأهلي المصري (NBE) • آخر أرقام 4512',
        ),
        findsOneWidget,
      );
      expect(find.textContaining('ضيف الحساب الناقص'), findsOneWidget);
      expect(find.textContaining('مفيش معاملات جديدة'), findsNothing);
      expect(find.text('قفل'), findsOneWidget);
      expect(find.text('اربط بس'), findsNothing);
    });

    testWidgets('مفيش رسايل مخزّنة خالص: بتقول استورد', (tester) async {
      await pump(
        tester,
        AccountSyncPreview(
          links: const <int, int>{},
          accounts: const <AccountSyncAccount>[],
        ),
      );
      expect(
        find.textContaining('مفيش رسايل مخزّنة في التطبيق'),
        findsOneWidget,
      );
      expect(find.textContaining('استيراد من الرسايل القديمة'), findsOneWidget);
    });

    testWidgets('كل الرسايل مربوطة: بتقول كده بدل ما تسكت', (tester) async {
      await pump(
        tester,
        AccountSyncPreview(
          links: const <int, int>{},
          accounts: const <AccountSyncAccount>[],
          storedMessages: 7,
          linkedMessages: 7,
        ),
      );
      expect(
        find.textContaining('كل الرسايل المخزّنة (7) مربوطة بحساب'),
        findsOneWidget,
      );
    });

    testWidgets('فيه مطابقات: العدد من الرسايل المخزّنة', (tester) async {
      await pump(
        tester,
        AccountSyncPreview(
          links: const <int, int>{1: 4},
          accounts: const <AccountSyncAccount>[
            AccountSyncAccount(
              id: 4,
              name: _cibName,
              last4: '6520',
              isCreditCard: false,
              balance: 5000,
              delta: -150,
              transactionNet: -150,
              links: 1,
            ),
          ],
          storedMessages: 25,
          linkedMessages: 0,
        ),
      );
      expect(find.textContaining('1 من 25 رسالة مخزّنة'), findsOneWidget);
    });

    testWidgets('الغموض واللي بإيد المستخدم بيتقالوا كأسباب', (tester) async {
      await pump(
        tester,
        AccountSyncPreview(
          links: const <int, int>{},
          accounts: const <AccountSyncAccount>[],
          storedMessages: 4,
          linkedMessages: 0,
          skipped: const <AccountSyncSkip, int>{
            AccountSyncSkip.ambiguous: 3,
            AccountSyncSkip.byHand: 1,
          },
        ),
      );
      expect(find.textContaining('3 بتنفع لأكتر من حساب'), findsOneWidget);
      expect(
        find.textContaining('1 إنت رابطها أو فكّتها بإيدك'),
        findsOneWidget,
      );
    });
  });
}
