// حذف الحساب بيمسح الحساب هو بس. رسايله بتفضل موجودة ومن غير حساب، وبتفضل
// داخلة في مجاميع الصرف والدخل، وأي حساب جديد يطابقها بيلاقيها في أول مزامنة.
// ده القرار اللي المستخدم اختاره، والاختبارات دي بتثبّته.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/account_delete_dialog.dart';
import 'package:smart_bank_tracker_egypt/account_sync.dart';
import 'package:smart_bank_tracker_egypt/main.dart';
import 'package:smart_bank_tracker_egypt/spending.dart';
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
  final DateTime now = DateTime(2026, 12, 14, 20, 0);

  setUp(() async => db = await DatabaseService.openForTesting());
  tearDown(() async => db.closeForTesting());

  Future<int> createCib({String tail = '6520'}) async {
    await db.addAccount(
      bankName: _cibName,
      accountType: 'debit_card',
      last4: tail,
      initialBalance: 5000,
    );
    return (await db.getAccounts()).last['id'] as int;
  }

  Future<void> import(
    String sender,
    String tail,
    int count, {
    int from = 0,
  }) async {
    for (var i = from; i < from + count; i++) {
      await db.importSms(
        sender,
        _debit(tail, 100 + i, i),
        receivedAt: DateTime(2026, 12, 10, 12, 0).add(Duration(hours: i)),
      );
    }
  }

  test(
    'حذف حساب بـ12 معاملة: الصفوف بتفضل من غير حساب والمجاميع زي ما هي',
    () async {
      await db.clearAllForTesting();
      // الحساب موجود الأول، فالرسايل بتنزل مربوطة بيه زي ما بتحصل في التطبيق.
      final int id = await createCib();
      await import('CIB', '6520', 12);
      expect(await db.countTransactionsForAccount(id), 12);

      final double spendingBefore = monthSpending(
        await db.getTransactions(),
        now: now,
      );
      final double incomeBefore = monthIncome(
        await db.getTransactions(),
        now: now,
      );

      expect(await db.deleteAccountCascade(id), 12);

      expect(await db.getAccounts(), isEmpty, reason: 'الحساب نفسه اتحذف');
      final rows = await db.getTransactions();
      expect(rows.length, 12, reason: 'مفيش معاملة اتمسحت مع الحساب');
      expect(
        rows.every((row) => row['account_id'] == null),
        isTrue,
        reason: 'كلهم بقوا من غير حساب',
      );
      expect(await db.unlinkedTransactionsCount(), 12);
      expect(
        monthSpending(rows, now: now),
        spendingBefore,
        reason: 'المصروف لسه محسوب بالمعاملات دي',
      );
      expect(monthIncome(rows, now: now), incomeBefore);
    },
  );

  test(
    'حساب جديد بنفس البنك والرقم بيتعرض له كل الـ12 في أول مزامنة',
    () async {
      await db.clearAllForTesting();
      await import('CIB', '6520', 12);
      final int first = await createCib();
      await db.applyAccountSync(
        await db.previewAccountSync(),
        AccountSyncMode.linkAndAdjust,
      );
      expect(await db.unlinkedTransactionsCount(), 0);

      await db.deleteAccountCascade(first);
      await createCib();

      final AccountSyncPreview plan = await db.previewAccountSync();
      expect(plan.storedMessages, 12);
      expect(
        plan.links.length,
        12,
        reason: 'المزامنة بتعرض كل الرسايل المخزّنة، مش الجديدة بس',
      );
      expect(plan.skipped, isEmpty);
      final receipt = await db.applyAccountSync(
        plan,
        AccountSyncMode.linkAndAdjust,
      );
      expect(receipt, isNotNull);
      expect(await db.unlinkedTransactionsCount(), 0);
    },
  );

  test('علامة «اربط بس» بتتشال مع الحذف، فالصف بيتعرض تاني', () async {
    await db.clearAllForTesting();
    await import('CIB', '6520', 3);
    final int first = await createCib();
    await db.applyAccountSync(
      await db.previewAccountSync(),
      AccountSyncMode.linkOnly,
    );
    expect(
      (await db.getTransactions())
          .where((row) => row['sync_balance_excluded'] == 1)
          .length,
      3,
    );

    await db.deleteAccountCascade(first);
    await createCib();
    final AccountSyncPreview plan = await db.previewAccountSync();
    expect(
      plan.links.length,
      3,
      reason: 'الاستثناء كان لحساب مش موجود؛ لو فضل، الصف بيتسيب للأبد',
    );
    expect(plan.skipCount(AccountSyncSkip.byHand), 0);
  });

  test('حذف حساب مابيلمسش رسايل حساب تاني', () async {
    await db.clearAllForTesting();
    await db.addAccount(
      bankName: _nbeName,
      accountType: 'debit_card',
      last4: '4512',
      initialBalance: 20000,
    );
    final int nbe = (await db.getAccounts()).single['id'] as int;
    await db.importSms(
      'NBE',
      _debit('4512', 300, 1),
      receivedAt: DateTime(2026, 12, 10, 9, 0),
    );
    final int cib = await createCib();
    await db.importSms(
      'CIB',
      _debit('6520', 150, 2),
      receivedAt: DateTime(2026, 12, 10, 10, 0),
    );

    expect(await db.deleteAccountCascade(cib), 1);
    final rows = await db.getTransactions();
    expect(rows.length, 2);
    expect(
      rows.singleWhere((r) => r['source_sender'] == 'nbe')['account_id'],
      nbe,
    );
    expect(
      rows.singleWhere((r) => r['source_sender'] == 'cib')['account_id'],
      isNull,
    );
  });

  testWidgets('التأكيد بيقول: الحساب بيروح، المعاملات بتفضل في المجاميع', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: AccountDeleteDialog(
            bankName: _cibName,
            last4: '6520',
            transactionCount: 12,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      find.textContaining('هيتحذف «$_cibName — ***6520» بس'),
      findsOneWidget,
    );
    expect(
      find.textContaining('12 معاملة كانت عليه هتفضل موجودة ومن غير حساب'),
      findsOneWidget,
    );
    expect(
      find.textContaining('مجاميع الصرف والدخل هتفضل محسوبة بيها'),
      findsOneWidget,
    );
    expect(find.text('إلغاء'), findsOneWidget);
    expect(find.text('حذف'), findsOneWidget);
  });

  testWidgets('التأكيد لحساب من غير معاملات بيقول إن مش هيفضل حاجة', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: AccountDeleteDialog(
            bankName: _nbeName,
            last4: '4512',
            transactionCount: 0,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('مفيش معاملات مربوطة بيه'), findsOneWidget);
    expect(find.textContaining('مجاميع الصرف'), findsNothing);
  });
}
