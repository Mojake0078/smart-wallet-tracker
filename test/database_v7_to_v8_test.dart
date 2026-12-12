// الترقية من 7 لـ8 على قاعدة موجودة، مش على جهاز نضيف.
//
// `CREATE TABLE IF NOT EXISTS` بيتنفّذ في الحالتين، فاختبار التثبيت الجديد
// ما بيثبتش إن قاعدة صاحب المشروع اللي فيها صفوف وأرصدة بتعدي الترقية زي ما هي.
// الاختبار ده بيعمل ملف نسخة 7 حقيقي (نفس السكيما من غير جدول المراجعة،
// و`user_version` مساوية 7)، بيحط فيه حسابات ومعاملات بأرصدة معروفة، بيقفل
// الاتصال، وبيفتحه تاني بالكود الجديد — ساعتها `onUpgrade` هي اللي بتشتغل.
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/main.dart';
import 'package:sqflite/sqflite.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'db_isolation.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;
  setUpAll(isolateTestDatabases);

  setUp(() async {
    await DatabaseService.closeSingletonForTesting();
  });

  List<String> columnsOf(List<Map<String, Object?>> pragma) =>
      pragma.map((Map<String, Object?> row) => row['name'] as String).toList()
        ..sort();

  test('قاعدة 7 بتتفتح على الإصدار الحالي: الصفوف والأرصدة زي ما هي، والجدول الجديد فاضي', () async {
    final DatabaseService svc = DatabaseService.instance;

    // 1) ملف نسخة 7 حقيقي: السكيما الجديدة من غير جدول المراجعة، ورقم النسخة 7.
    final Database db = await svc.database;
    expect(await db.getVersion(), 10);
    await db.execute('DROP TABLE sms_review_queue');
    await db.rawQuery('PRAGMA user_version = 7');
    expect(await db.getVersion(), 7,
        reason: 'الملف لازم يقول 7 قبل ما نفتحه بالكود الجديد، وإلا الترقية مش بتشتغل');

    // 2) صفوف وأرصدة معروفة قبل الترقية، مكتوبة من مسار التطبيق نفسه.
    await svc.addAccount(
      bankName: 'CIB',
      accountType: 'credit_card',
      last4: '6520',
      initialBalance: 48759.50,
    );
    await svc.addAccount(
      bankName: 'NBE الأهلي',
      accountType: 'debit_card',
      last4: '4512',
      initialBalance: 18450.00,
    );
    expect(
      await svc.processIncomingSms('CIB',
          'Your Credit Card ending with 6520 was used for EGP 1,240.50 at CARREFOUR EGYPT on 10-DEC-2026 18:20. Available credit limit is EGP 48,759.50.'),
      isTrue,
    );
    expect(
      await svc.processIncomingSms('NBE',
          'تم خصم مبلغ 2,500.00 جم من حسابك رقم ***4512 بتاريخ 10/12/2026 الساعة 14:30 سحب نقدي من ماكينة ATM فرع الهرم. رصيدك المتاح هو 18,450.00 جم.'),
      isTrue,
    );

    await db.execute('DROP TRIGGER simulator_transaction_linked');
    await db.execute('DROP TRIGGER simulator_transaction_deleted');
    await db.execute('DROP TABLE simulator_transactions');

    await db.execute('ALTER TABLE accounts DROP COLUMN credit_checked_at_ms');

    final List<Map<String, dynamic>> accountsBefore = await svc.getAccounts();
    final List<Map<String, dynamic>> txsBefore = await svc.getTransactions();
    final List<String> txColumnsBefore =
        columnsOf(await db.rawQuery('PRAGMA table_info(transactions)'));
    final List<String> accountColumnsBefore =
        columnsOf(await db.rawQuery('PRAGMA table_info(accounts)'));
    expect(accountsBefore, hasLength(2));
    expect(txsBefore, hasLength(2));
    final Map<int, double> balancesBefore = <int, double>{
      for (final Map<String, dynamic> a in accountsBefore)
        a['id'] as int: (a['balance'] as num).toDouble(),
    };
    // الرصيد اتحرك فعلًا بالمعاملتين، فالمقارنة بعد الترقية ليها معنى.
    // 18,450.00 − 2,500.00: الخصم بينقص الرصيد (نفس اللي بيحصل على الشاشة).
    expect(balancesBefore.values, contains(15950.0));

    // 3) نقفل الاتصال ونفتح نفس الملف بالكود الجديد.
    await svc.closeForTesting();
    final Database upgraded = await svc.database;
    expect(await upgraded.getVersion(), 10);

    // الصفوف والأرصدة زي ما هي، صف صف.
    final List<Map<String, dynamic>> accountsAfter = await svc.getAccounts();
    final List<Map<String, dynamic>> txsAfter = await svc.getTransactions();
    expect(accountsAfter, hasLength(2));
    expect(txsAfter, hasLength(2));
    for (final Map<String, dynamic> a in accountsAfter) {
      expect(balancesBefore[a['id'] as int], (a['balance'] as num).toDouble(),
          reason: 'رصيد الحساب ${a['last4']} اتغيّر في الترقية');
    }
    expect(txsAfter, txsBefore,
        reason: 'صفوف المعاملات لازم تفضل بنفس القيم بعد الترقية');
    expect(columnsOf(await upgraded.rawQuery('PRAGMA table_info(transactions)')),
        txColumnsBefore,
        reason: 'الترقية مش بتشيل عمود ولا بتضيفه في transactions');
    expect(columnsOf(await upgraded.rawQuery('PRAGMA table_info(accounts)')),
        <String>[...accountColumnsBefore, 'credit_checked_at_ms']..sort(),
        reason: 'الترقية مش بتشيل عمود ولا بتضيفه في accounts');

    // الجدول الجديد موجود، فاضي، وقابل للكتابة.
    final List<Map<String, Object?>> table = await upgraded.rawQuery(
        "SELECT name FROM sqlite_master WHERE type = 'table' AND name = 'sms_review_queue'");
    expect(table, hasLength(1), reason: 'جدول المراجعة مش موجود بعد الترقية');
    expect(await upgraded.query('sms_review_queue'), isEmpty);
    expect(await svc.pendingReviewCount(), 0);
    expect(accountsAfter.every((a) => a['credit_checked_at_ms'] == null), isTrue);
    expect(await upgraded.query('simulator_transactions'), isEmpty);
    expect((await svc.previewSimulatorCleanup()).ids, isEmpty);
  });
}
