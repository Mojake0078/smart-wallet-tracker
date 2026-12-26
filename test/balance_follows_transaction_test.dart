// الرصيد لازم يتبع المعاملة.
//
// صاحب المشروع، ١٢ ديسمبر ٢٠٢٦: «الحساب مش بيعمل ابديت لما الرسالة موجودة» و«عدلت
// الحساب الحساب متغييرش رصيده». الشكل اللي بعته: معاملة ١٠٫٠٠٠ ج على حساب
// الإمارات دبي الوطني، والحساب على الرئيسية لسه ٠٫٠٠.
//
// السبب كان واحد: الرصيد بيتحرّك في مسار واحد بس — رسالة حية والمحلل لاقى
// الحساب. أي طريق تاني بيحط المعاملة على الحساب (رسالة اتلقطت عند فتح التطبيق،
// أو المستخدم ربطها بنفسه من ورقة التفاصيل) كان بيسيب الرصيد مكانه.
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/inbox_backlog.dart';
import 'package:smart_bank_tracker_egypt/main.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'db_isolation.dart';

class FakeInbox implements InboxMessageSource {
  FakeInbox(this.messages);

  final List<InboxMessage> messages;

  @override
  Future<List<InboxMessage>> recent({required int limit}) async =>
      messages.take(limit).toList();
}

/// رسالة من غير آخر أربعة أرقام: المحلل بيسيبها من غير حساب.
const String kUnattached =
    'تم خصم مبلغ 300.00 جم مقابل عملية شراء بتاريخ 10/12/2026. '
    'رصيدك المتاح 9,700.00 جم.';

/// رسالة بيتعرف منها الحساب من آخر أربعة أرقام.
const String kAttached =
    'تم خصم مبلغ 500.00 جم من بطاقتك ***6520 لدى CARREFOUR.';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(isolateTestDatabases);
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  late DatabaseService db;

  setUp(() async {
    db = await DatabaseService.openForTesting();
    await db.createAccount(
      bankName: 'CIB',
      accountType: 'bank_account',
      last4: '6520',
      initialBalance: 1000,
    );
  });

  tearDown(() async {
    await db.closeForTesting();
  });

  Future<double> balanceOf(int accountId) async {
    final List<Map<String, dynamic>> accounts = await db.getAccounts();
    return (accounts.firstWhere(
              (Map<String, dynamic> a) => a['id'] == accountId,
            )['balance']
            as num)
        .toDouble();
  }

  test('ربط معاملة بحساب بيحرّك رصيده', () async {
    await db.processIncomingSms('BANK', kUnattached);
    final Map<String, dynamic> tx = (await db.getTransactions()).single;
    final int accountId = (await db.getAccounts()).single['id'] as int;
    expect(tx['account_id'], isNull, reason: 'الرسالة ملهاش آخر ٤، فمفيش حساب');
    expect(await balanceOf(accountId), 1000);

    await db.updateTransactionFields(tx['id'] as int, accountId: accountId);

    expect((await db.getTransactions()).single['account_id'], accountId);
    expect(
      await balanceOf(accountId),
      700,
      reason: '٣٠٠ خرجوا من الحساب اللي المعاملة اتربطت بيه',
    );
    expect(
      calculateCashBalance(await db.getAccounts()),
      700,
      reason: 'والإجمالي بيقول نفس الكلام',
    );
  });

  test('فصل المعاملة بيرجّع الرصيد زي ما كان', () async {
    await db.processIncomingSms('BANK', kUnattached);
    final Map<String, dynamic> tx = (await db.getTransactions()).single;
    final int accountId = (await db.getAccounts()).single['id'] as int;

    await db.updateTransactionFields(tx['id'] as int, accountId: accountId);
    expect(await balanceOf(accountId), 700);

    await db.updateTransactionFields(tx['id'] as int, clearAccount: true);
    expect(
      await balanceOf(accountId),
      1000,
      reason: 'المعاملة بقت من غير حساب، فمش على الحساب ده',
    );
  });

  test('نقل المعاملة لحساب تاني بينقل أثرها', () async {
    await db.createAccount(
      bankName: 'NBE',
      accountType: 'bank_account',
      last4: '1234',
      initialBalance: 2000,
    );
    final List<Map<String, dynamic>> accounts = await db.getAccounts();
    final int cib =
        accounts.firstWhere(
              (Map<String, dynamic> a) => a['bank_name'] == 'CIB',
            )['id']
            as int;
    final int nbe =
        accounts.firstWhere(
              (Map<String, dynamic> a) => a['bank_name'] == 'NBE',
            )['id']
            as int;

    await db.processIncomingSms('BANK', kUnattached);
    final Map<String, dynamic> tx = (await db.getTransactions()).single;
    await db.updateTransactionFields(tx['id'] as int, accountId: cib);
    expect(await balanceOf(cib), 700);

    await db.updateTransactionFields(tx['id'] as int, accountId: nbe);

    expect(await balanceOf(cib), 1000, reason: 'الحساب القديم رجع لحاله');
    expect(await balanceOf(nbe), 1700, reason: 'والجديد شال المعاملة');
  });

  test('تغيير النوع بيقلب اتجاه المبلغ', () async {
    await db.processIncomingSms('CIB', kAttached);
    final Map<String, dynamic> tx = (await db.getTransactions()).single;
    final int accountId = (await db.getAccounts()).single['id'] as int;
    expect(await balanceOf(accountId), 500);

    await db.updateTransactionFields(tx['id'] as int, type: 'credit');
    expect(
      await balanceOf(accountId),
      1500,
      reason: '٥٠٠ كانت خرجت، وبقت داخلة: الفرق ١٠٠٠',
    );

    await db.updateTransactionFields(tx['id'] as int, type: 'debit');
    expect(await balanceOf(accountId), 500);
  });

  test('تراجع الورقة بيرجّع الرصيد مع الصف', () async {
    await db.processIncomingSms('BANK', kUnattached);
    final Map<String, dynamic> tx = (await db.getTransactions()).single;
    final int accountId = (await db.getAccounts()).single['id'] as int;

    await db.updateTransactionFields(tx['id'] as int, accountId: accountId);
    expect(await balanceOf(accountId), 700);

    await db.restoreTransactionFields(
      tx['id'] as int,
      type: tx['type'] as String,
      title: tx['title'] as String,
      category: tx['category'] as String,
      accountId: null,
    );

    expect((await db.getTransactions()).single['account_id'], isNull);
    expect(await balanceOf(accountId), 1000);
  });

  test('رسالة وصلت والتطبيق مقفول بتتحسب في الرصيد عند الفتح', () async {
    final DateTime arrived = DateTime.now().subtract(
      const Duration(minutes: 3),
    );
    final InboxBacklogImporter importer = InboxBacklogImporter(
      store: db,
      source: FakeInbox(<InboxMessage>[
        InboxMessage(sender: 'CIB', body: kAttached, receivedAt: arrived),
      ]),
      firstInstallTime: () async =>
          DateTime.now().subtract(const Duration(days: 1)),
    );

    final InboxImportSummary summary = await importer.importNewSinceLastRun();
    expect(summary.saved, 1);

    final int accountId = (await db.getAccounts()).single['id'] as int;
    expect((await db.getTransactions()).single['account_id'], accountId);
    expect(
      await balanceOf(accountId),
      500,
      reason: 'الرسالة دي عمرها ما اتخصمت من الرصيد قبل كده',
    );
  });

  test('زر الأرشيف لسه مابيلمسش الرصيد', () async {
    final InboxBacklogImporter importer = InboxBacklogImporter(
      store: db,
      source: FakeInbox(<InboxMessage>[
        InboxMessage(
          sender: 'CIB',
          body: kAttached,
          receivedAt: DateTime.now().subtract(const Duration(days: 400)),
        ),
      ]),
    );

    expect((await importer.importBacklog()).saved, 1);
    final int accountId = (await db.getAccounts()).single['id'] as int;
    expect(
      await balanceOf(accountId),
      1000,
      reason: 'أرشيف سنين مش بيتخصم من رصيد النهارده',
    );
  });
}
