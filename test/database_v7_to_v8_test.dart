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

  /// الصف كامل الأعمدة اللي كانت موجودة في 7 بس.
  ///
  /// الملف بيتقرّد لسكيما 7 قبل الترقية، فأي عمود اتضاف بعد كده بيرجع NULL
  /// بعد الترقية (البيانات بتاعته اتشالت مع العمود نفسه في الملف، وده بالظبط
  /// اللي بيحصل في ملف 7 حقيقي). المقارنة لازم تكون على أعمدة 7.
  List<Map<String, Object?>> project(
    List<Map<String, dynamic>> rows,
    List<String> columns,
  ) => rows
      .map(
        (Map<String, dynamic> row) => <String, Object?>{
          for (final String column in columns) column: row[column],
        },
      )
      .toList();

  test('قاعدة 7 بتتفتح على الإصدار الحالي: الصفوف والأرصدة زي ما هي، والجدول الجديد فاضي', () async {
    final DatabaseService svc = DatabaseService.instance;

    // 1) ملف نسخة 7 حقيقي: سكيما 7 بالظبط، يعني من غير كل حاجة اتضافت بعدها.
    //
    // الفرق مهم: لو سبت أعمدة 10 و11 و12 في الملف وسألت الترقية تشتغل من 7،
    // هتحاول تضيف category_rule وهو موجود، والاختبار بيموت بـ duplicate column
    // قبل ما يقيس أي حاجة. النسخة 7 الحقيقية مش فيها الأعمدة دي.
    final Database db = await svc.database;
    expect(await db.getVersion(), 20);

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
      await svc.processIncomingSms(
        'CIB',
        'Your Credit Card ending with 6520 was used for EGP 1,240.50 at CARREFOUR EGYPT on 10-DEC-2026 18:20. Available credit limit is EGP 48,759.50.',
      ),
      isTrue,
    );
    expect(
      await svc.processIncomingSms(
        'NBE',
        'تم خصم مبلغ 2,500.00 جم من حسابك رقم ***4512 بتاريخ 10/12/2026 الساعة 14:30 سحب نقدي من ماكينة ATM فرع الهرم. رصيدك المتاح هو 18,450.00 جم.',
      ),
      isTrue,
    );

    // 3) الصفوف والأرصدة اللي المفروض تعدّي الترقية زي ما هي، مقروءة من
    // مسار التطبيق نفسه وهو لسه على السكيما الكاملة.
    final List<Map<String, dynamic>> accountsBefore = await svc.getAccounts();
    final List<Map<String, dynamic>> txsBefore = await svc.getTransactions();
    expect(accountsBefore, hasLength(2));
    expect(txsBefore, hasLength(2));
    final Map<int, double> balancesBefore = <int, double>{
      for (final Map<String, dynamic> a in accountsBefore)
        a['id'] as int: (a['balance'] as num).toDouble(),
    };
    // الرصيد اتحرك فعلًا بالمعاملتين، فالمقارنة بعد الترقية ليها معنى.
    // 18,450.00 − 2,500.00: الخصم بينقص الرصيد (نفس اللي بيحصل على الشاشة).
    expect(balancesBefore.values, contains(15950.0));

    // 4) الملف يتقرّد لسكيما 7 قبل ما يتقفل: نشيل الجداول والأعمدة اللي
    // اتضافت بعد 7. لازم يحصل بعد ما الصفوف اتكتبت، لأن مسار الكتابة في
    // التطبيق بيكتب wallet_number وهو لسه مش موجود في ملف 7.
    await db.execute('DROP TABLE sms_review_queue');
    await db.execute('DROP TRIGGER simulator_transaction_linked');
    await db.execute('DROP TRIGGER simulator_transaction_deleted');
    await db.execute('DROP TABLE simulator_transactions');
    await db.execute('DROP TABLE merchant_rules');
    // جداول ١٣ و١٤ كمان: الملف المفروض يبقى نسخة ٧، مش نسخة النهاردة ناقصة
    // شوية جداول.
    for (final String table in <String>[
      'category_budgets',
      'subscription_dismissals',
      'instalment_payments',
      'instalment_plans',
      'subscriptions',
    ]) {
      await db.execute('DROP TABLE IF EXISTS $table');
    }
    for (final String column in <String>[
      'category_rule',
      'account_tail',
      'counterparty',
      'reference',
    ]) {
      await db.execute('ALTER TABLE transactions DROP COLUMN $column');
    }
    await db.execute('ALTER TABLE accounts DROP COLUMN wallet_number');

    // الملف كان لسه بيقول 7 وهو شايل أعمدة الفلوس `INTEGER` بالقرش، لأن
    // الملف نفسه اتعمل من سكيما النهاردة وبعدين اتقرّد. ملف 7 حقيقي أعمدة
    // الفلوس فيه `REAL` بالجنيه، والفرق مش شكلي: التحويل للقرش بيقرر إنه
    // اشتغل خلاص من نوع العمود، فملف بالقرش متسمّى 7 كان بيعدّي الترقية من
    // غير ما يحوّل حاجة — الاختبار كان بيعدّي وهو مش بيختبر التحويل أصلاً.
    // الترقية بقت بترفض تشتغل على قاعدة بالقرش (الحاجز في
    // `convertCardBalancesToDebt`)، فالسكيما هنا لازم تبقى سكيما 7 بجد.
    await retypeAsPounds(db, 'accounts');
    await retypeAsPounds(db, 'transactions');
    await db.execute(
      'CREATE UNIQUE INDEX IF NOT EXISTS transactions_dedupe_key '
      'ON transactions(dedupe_key)',
    );

    await db.rawQuery('PRAGMA user_version = 7');
    expect(
      await db.getVersion(),
      7,
      reason: 'الملف لازم يقول 7 قبل ما نفتحه بالكود الجديد، وإلا الترقية مش بتشتغل',
    );
    final List<String> txColumnsBefore = columnsOf(
      await db.rawQuery('PRAGMA table_info(transactions)'),
    );
    final List<String> accountColumnsBefore = columnsOf(
      await db.rawQuery('PRAGMA table_info(accounts)'),
    );

    // 5) نقفل الاتصال ونفتح نفس الملف بالكود الجديد.
    await svc.closeForTesting();
    final Database upgraded = await svc.database;
    expect(await upgraded.getVersion(), 20);

    // جدول خصومات الاشتراكات وعمودين التذكير بيتولدوا في الترقية كمان، مش
    // في التثبيت الجديد بس.
    final List<Map<String, Object?>> chargeTable = await upgraded.rawQuery(
      "SELECT name FROM sqlite_master WHERE type = 'table' AND name = 'subscription_charges'",
    );
    expect(chargeTable, hasLength(1));
    final List<String> subscriptionColumns = columnsOf(
      await upgraded.rawQuery('PRAGMA table_info(subscriptions)'),
    );
    expect(
      subscriptionColumns,
      containsAll(<String>['reminder_enabled', 'reminder_days_before']),
    );

    // الصفوف والأرصدة زي ما هي، صف صف.
    final List<Map<String, dynamic>> accountsAfter = await svc.getAccounts();
    final List<Map<String, dynamic>> txsAfter = await svc.getTransactions();
    expect(accountsAfter, hasLength(2));
    expect(txsAfter, hasLength(2));
    for (final Map<String, dynamic> a in accountsAfter) {
      expect(
        balancesBefore[a['id'] as int],
        (a['balance'] as num).toDouble(),
        reason: 'رصيد الحساب ${a['last4']} اتغيّر في الترقية',
      );
    }
    expect(
      project(txsAfter, txColumnsBefore),
      project(txsBefore, txColumnsBefore),
      reason: 'صفوف المعاملات لازم تفضل بنفس القيم بعد الترقية',
    );
    final List<String> txColumnsAfter = columnsOf(
      await upgraded.rawQuery('PRAGMA table_info(transactions)'),
    );
    expect(
      txColumnsAfter,
      containsAll(txColumnsBefore),
      reason: 'الترقية مش بتشيل عمود كان في 7 من transactions',
    );
    expect(
      txColumnsAfter,
      containsAll(<String>[
        'category_rule',
        'account_tail',
        'counterparty',
        'reference',
      ]),
      reason: 'أعمدة 10 و11 و12 لازم تتضاف على ملف 7',
    );
    final List<String> accountColumnsAfter = columnsOf(
      await upgraded.rawQuery('PRAGMA table_info(accounts)'),
    );
    expect(
      accountColumnsAfter,
      containsAll(accountColumnsBefore),
      reason: 'الترقية مش بتشيل عمود كان في 7 من accounts',
    );
    expect(
      accountColumnsAfter,
      contains('wallet_number'),
      reason: 'رقم المحفظة اتضاف في 12',
    );

    // الوحدة نفسها: العمود بقى `INTEGER` والقيمة المخزنة قرش، مش جنيه.
    // من غير السطرين دول الاختبار بيثبت إن الأرقام زي ما هي بس مش إن
    // التحويل حصل، وده الفرق بين اختبار بيمسك الوحدة واختبار بيمرّرها.
    final List<Map<String, Object?>> balanceInfo = await upgraded.rawQuery(
      'PRAGMA table_info(accounts)',
    );
    expect(
      balanceInfo.firstWhere(
        (Map<String, Object?> row) => row['name'] == 'balance',
      )['type'],
      'INTEGER',
      reason: 'عمود الرصيد لازم يبقى قرش بعد الترقية',
    );
    final List<Map<String, Object?>> rawBalance = await upgraded.rawQuery(
      'SELECT balance FROM accounts WHERE last4 = ?',
      <Object?>['4512'],
    );
    expect(
      (rawBalance.single['balance'] as num).toInt(),
      1595000,
      reason: '15,950.00 جنيه = 1,595,000 قرش في العمود',
    );

    // الجدول الجديد موجود، فاضي، وقابل للكتابة.
    final List<Map<String, Object?>> table = await upgraded.rawQuery(
      "SELECT name FROM sqlite_master WHERE type = 'table' AND name = 'sms_review_queue'",
    );
    expect(table, hasLength(1), reason: 'جدول المراجعة مش موجود بعد الترقية');
    expect(await upgraded.query('sms_review_queue'), isEmpty);
    expect(await svc.pendingReviewCount(), 0);
    expect(await upgraded.query('simulator_transactions'), isEmpty);
    expect((await svc.previewSimulatorCleanup()).ids, isEmpty);
  });
}

/// بيرجّع جدول من سكيما النهاردة لسكيما 7: نفس الأعمدة، وأعمدة الفلوس `REAL`
/// بالجنيه زي ما كانت قبل تحويل القرش، والقيم مقسومة على ١٠٠ مرة واحدة.
Future<void> retypeAsPounds(Database db, String table) async {
  const Set<String> money = <String>{'balance', 'credit_limit', 'amount'};
  final List<Map<String, Object?>> info = await db.rawQuery(
    'PRAGMA table_info($table)',
  );
  final List<String> names = <String>[
    for (final Map<String, Object?> row in info) row['name'] as String,
  ];
  final List<String> defs = <String>[
    for (final Map<String, Object?> row in info)
      <String>[
        '${row['name']}',
        money.contains(row['name']) ? 'REAL' : '${row['type']}',
        if ((row['pk'] as int) == 1) 'PRIMARY KEY AUTOINCREMENT',
        if ((row['notnull'] as int) == 1) 'NOT NULL',
        if (row['dflt_value'] != null) 'DEFAULT ${row['dflt_value']}',
      ].join(' '),
  ];
  final String tmp = '${table}_v7';
  await db.execute('CREATE TABLE $tmp (${defs.join(', ')})');
  final String select = names
      .map((String name) => money.contains(name) ? '($name / 100.0)' : name)
      .join(', ');
  await db.execute(
    'INSERT INTO $tmp (${names.join(', ')}) SELECT $select FROM $table',
  );
  await db.execute('DROP TABLE $table');
  await db.execute('ALTER TABLE $tmp RENAME TO $table');
}
