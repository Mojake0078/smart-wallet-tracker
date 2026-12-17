// تخزين الميزانيات والأهداف: الجداول، والقراءة، والكتابة.
//
// الجداول هنا إضافة بس: `CREATE TABLE IF NOT EXISTS` على نفس ملف قاعدة
// البيانات اللي التطبيق بيفتحه، فالتطبيق اللي عنده بيانات مابيتغيّرش عنده
// حاجة، ومفيش نسخة تانية من الحدود في مكان تاني.
//
// حدود التصنيفات بتتقرا وتتكتب في جدول `category_budgets` اللي موجود أصلًا
// (شاشة ميزانية الشهر بتكتب فيه). الحد اللي بيتحدد من هنا هو نفسه اللي
// بيظهر هناك، والعكس — مفيش رقمين لنفس الميزانية.
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import 'budget_rules.dart';

/// اللي بيجيب قاعدة البيانات. الاختبارات بتحط قاعدة في الذاكرة، والتطبيق
/// بيفتح ملف التطبيق.
typedef BudgetDatabaseProvider = Future<Database> Function();

/// اسم ملف قاعدة بيانات التطبيق، زي ما `DatabaseService` بيفتحه.
const String kAppDatabaseFileName = 'smart_wallet_egypt_approved.db';

/// قاعدة بيانات التطبيق نفسها.
///
/// `singleInstance: true` (الافتراضي) بيرجّع نفس المقبض المفتوح في التطبيق،
/// فمفيش اتصالين بيكتبوا على نفس الملف.
Future<Database> openAppDatabase() async {
  final String path = p.join(await getDatabasesPath(), kAppDatabaseFileName);
  return openDatabase(path);
}

/// مخزن الميزانيات والأهداف.
class BudgetStore {
  BudgetStore({BudgetDatabaseProvider? database})
      : _database = database ?? openAppDatabase;

  final BudgetDatabaseProvider _database;
  bool _schemaReady = false;

  Future<Database> _db() async {
    final Database db = await _database();
    if (!_schemaReady) {
      await _createSchema(db);
      _schemaReady = true;
    }
    return db;
  }

  /// الجداول اللي المسار ده محتاجها. كلها إضافة، وكلها `IF NOT EXISTS`.
  static Future<void> _createSchema(DatabaseExecutor db) async {
    // نفس تعريف التطبيق بالظبط: الحد الشهري لتصنيف واحد.
    await db.execute('''
      CREATE TABLE IF NOT EXISTS category_budgets (
        category_id TEXT PRIMARY KEY,
        monthly_limit REAL NOT NULL,
        updated_at TEXT
      )
    ''');
    // أولوية التصنيف اللي المستخدم غيّرها بنفسه.
    await db.execute('''
      CREATE TABLE IF NOT EXISTS budget_priorities (
        category_id TEXT PRIMARY KEY,
        priority TEXT NOT NULL,
        updated_at TEXT
      )
    ''');
    // التنبيهات اللي اتبعتت: مفتاح واحد لكل تصنيف وشهر ونوع.
    await db.execute('''
      CREATE TABLE IF NOT EXISTS budget_alert_log (
        alert_key TEXT PRIMARY KEY,
        sent_at TEXT NOT NULL
      )
    ''');
    // إعدادات الميزانية: نسبة التنبيه، وهل التنبيهات شغالة.
    await db.execute('''
      CREATE TABLE IF NOT EXISTS budget_settings (
        key TEXT PRIMARY KEY,
        value TEXT NOT NULL
      )
    ''');
    // قاعدة الإسناد: المتجر ده بيتصنّف تحت التصنيف الفرعي ده.
    await db.execute('''
      CREATE TABLE IF NOT EXISTS subcategory_rules (
        merchant_key TEXT PRIMARY KEY,
        category_id TEXT NOT NULL,
        created_at TEXT NOT NULL
      )
    ''');
    // الأهداف، وصندوق الطوارئ كهدف من نوع تاني.
    await db.execute('''
      CREATE TABLE IF NOT EXISTS savings_goals (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        kind TEXT NOT NULL,
        target REAL NOT NULL,
        monthly_deposit REAL NOT NULL,
        deposit_day INTEGER NOT NULL,
        target_date TEXT,
        opening_balance REAL NOT NULL DEFAULT 0,
        archived INTEGER NOT NULL DEFAULT 0,
        created_at TEXT NOT NULL
      )
    ''');
    // إيداعات الهدف: المستحق، واللي اتعرف عليه من معاملة.
    await db.execute('''
      CREATE TABLE IF NOT EXISTS savings_deposits (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        goal_id INTEGER NOT NULL,
        due_at TEXT NOT NULL,
        amount REAL NOT NULL,
        status TEXT NOT NULL,
        matched_transaction_id INTEGER,
        matched_at TEXT,
        note TEXT,
        UNIQUE(goal_id, due_at)
      )
    ''');
  }

  // ---- الحدود ----

  Future<List<BudgetLimit>> limits() async {
    final Database db = await _db();
    final List<Map<String, Object?>> rows =
        await db.query('category_budgets', orderBy: 'category_id');
    return <BudgetLimit>[
      for (final Map<String, Object?> row in rows)
        BudgetLimit(
          categoryId: '${row['category_id']}',
          monthlyLimit: (row['monthly_limit'] as num?)?.toDouble() ?? 0,
        ),
    ];
  }

  /// بيحفظ حد. صفر أو أقل = شيل الحد.
  Future<void> setLimit(String categoryId, double monthlyLimit) async {
    final Database db = await _db();
    if (monthlyLimit <= 0) {
      await db.delete('category_budgets',
          where: 'category_id = ?', whereArgs: <Object?>[categoryId]);
      return;
    }
    await db.insert(
      'category_budgets',
      <String, Object?>{
        'category_id': categoryId,
        'monthly_limit': monthlyLimit,
        'updated_at': DateTime.now().toIso8601String(),
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  // ---- الأولويات ----

  Future<Map<String, SpendingPriority>> priorities() async {
    final Database db = await _db();
    final List<Map<String, Object?>> rows = await db.query('budget_priorities');
    final Map<String, SpendingPriority> out = <String, SpendingPriority>{};
    for (final Map<String, Object?> row in rows) {
      final String name = '${row['priority']}';
      for (final SpendingPriority priority in SpendingPriority.values) {
        if (priority.name == name) out['${row['category_id']}'] = priority;
      }
    }
    return out;
  }

  Future<void> setPriority(String categoryId, SpendingPriority priority) async {
    final Database db = await _db();
    await db.insert(
      'budget_priorities',
      <String, Object?>{
        'category_id': categoryId,
        'priority': priority.name,
        'updated_at': DateTime.now().toIso8601String(),
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  // ---- إعدادات التنبيه ----

  /// نسبة التنبيه (٠٫٨ افتراضيًا) وهل التنبيهات شغالة.
  Future<({double threshold, bool enabled})> alertSettings() async {
    final Database db = await _db();
    final List<Map<String, Object?>> rows = await db.query('budget_settings');
    double threshold = kDefaultAlertThreshold;
    bool enabled = true;
    for (final Map<String, Object?> row in rows) {
      final String key = '${row['key']}';
      final String value = '${row['value']}';
      if (key == 'threshold') {
        threshold = double.tryParse(value) ?? threshold;
      } else if (key == 'alerts_enabled') {
        enabled = value == '1';
      }
    }
    return (threshold: threshold, enabled: enabled);
  }

  Future<void> setAlertSetting(String key, String value) async {
    final Database db = await _db();
    await db.insert(
      'budget_settings',
      <String, Object?>{'key': key, 'value': value},
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  /// التنبيهات اللي اتبعتت في شهر [month]، بمفاتيحها.
  Future<Set<String>> sentAlertKeys(DateTime month) async {
    final Database db = await _db();
    final List<Map<String, Object?>> rows = await db.query(
      'budget_alert_log',
      where: 'alert_key LIKE ?',
      whereArgs: <Object?>['%|${monthKey(month)}'],
    );
    return <String>{for (final Map<String, Object?> row in rows) '${row['alert_key']}'};
  }

  Future<void> markAlertSent(String alertKey, DateTime at) async {
    final Database db = await _db();
    await db.insert(
      'budget_alert_log',
      <String, Object?>{'alert_key': alertKey, 'sent_at': at.toIso8601String()},
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  // ---- إسناد الفئة الفرعية ----

  Future<List<SubcategoryRule>> subcategoryRules() async {
    final Database db = await _db();
    final List<Map<String, Object?>> rows = await db.query('subcategory_rules');
    return <SubcategoryRule>[
      for (final Map<String, Object?> row in rows)
        SubcategoryRule(
          merchantKey: '${row['merchant_key']}',
          categoryId: '${row['category_id']}',
          createdAt: DateTime.tryParse('${row['created_at']}'),
        ),
    ];
  }

  Future<void> setSubcategoryRule(String merchantKey, String categoryId) async {
    final Database db = await _db();
    await db.insert(
      'subcategory_rules',
      <String, Object?>{
        'merchant_key': merchantKey,
        'category_id': categoryId,
        'created_at': DateTime.now().toIso8601String(),
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  /// بيغيّر تصنيف معاملة واحدة. ده نفس اللي المستخدم بيعمله من ورقة
  /// المعاملة، وبيتحفظ بنفس العمود، فمفيش نسخة تانية للتصنيف.
  Future<void> setTransactionCategory(int transactionId, String categoryId) async {
    final Database db = await _db();
    await db.update(
      'transactions',
      <String, Object?>{'category': categoryId},
      where: 'id = ?',
      whereArgs: <Object?>[transactionId],
    );
  }

  // ---- المعاملات ----

  /// كل المعاملات، بنفس ترتيب شاشة التحليلات.
  Future<List<Map<String, dynamic>>> transactions() async {
    final Database db = await _db();
    final List<Map<String, Object?>> rows = await db.query(
      'transactions',
      orderBy: 'COALESCE(received_at, created_at) DESC, id DESC',
    );
    return <Map<String, dynamic>>[
      for (final Map<String, Object?> row in rows) Map<String, dynamic>.of(row),
    ];
  }

  // ---- الأهداف ----

  Future<List<SavingsGoal>> goals({bool includeArchived = false}) async {
    final Database db = await _db();
    final List<Map<String, Object?>> rows = await db.query(
      'savings_goals',
      where: includeArchived ? null : 'archived = 0',
      orderBy: 'created_at ASC',
    );
    return <SavingsGoal>[
      for (final Map<String, Object?> row in rows) _goalFromRow(row),
    ];
  }

  Future<int> saveGoal(SavingsGoal goal) async {
    final Database db = await _db();
    final Map<String, Object?> values = <String, Object?>{
      'name': goal.name,
      'kind': goal.kind.name,
      'target': goal.target,
      'monthly_deposit': goal.monthlyDeposit,
      'deposit_day': goal.depositDay,
      'target_date': goal.targetDate?.toIso8601String(),
      'opening_balance': goal.openingBalance,
      'archived': goal.archived ? 1 : 0,
      'created_at': goal.createdAt.toIso8601String(),
    };
    if (goal.id == null) {
      return db.insert('savings_goals', values);
    }
    await db.update('savings_goals', values,
        where: 'id = ?', whereArgs: <Object?>[goal.id]);
    return goal.id!;
  }

  Future<void> archiveGoal(int id) async {
    final Database db = await _db();
    await db.update('savings_goals', <String, Object?>{'archived': 1},
        where: 'id = ?', whereArgs: <Object?>[id]);
  }

  Future<List<GoalDeposit>> deposits() async {
    final Database db = await _db();
    final List<Map<String, Object?>> rows =
        await db.query('savings_deposits', orderBy: 'due_at ASC');
    return <GoalDeposit>[
      for (final Map<String, Object?> row in rows) _depositFromRow(row),
    ];
  }

  /// بيضيف إيداع مستحق. لو موجود بالفعل (نفس الهدف ونفس اليوم) مابيعملش حاجة.
  Future<void> addDeposit(GoalDeposit deposit) async {
    final Database db = await _db();
    await db.insert(
      'savings_deposits',
      <String, Object?>{
        'goal_id': deposit.goalId,
        'due_at': deposit.dueAt.toIso8601String(),
        'amount': deposit.amount,
        'status': deposit.status.name,
        'matched_transaction_id': deposit.matchedTransactionId,
        'matched_at': deposit.matchedAt?.toIso8601String(),
        'note': deposit.note,
      },
      conflictAlgorithm: ConflictAlgorithm.ignore,
    );
  }

  Future<void> updateDeposit(GoalDeposit deposit) async {
    if (deposit.id == null) return;
    final Database db = await _db();
    await db.update(
      'savings_deposits',
      <String, Object?>{
        'status': deposit.status.name,
        'matched_transaction_id': deposit.matchedTransactionId,
        'matched_at': deposit.matchedAt?.toIso8601String(),
        'note': deposit.note,
      },
      where: 'id = ?',
      whereArgs: <Object?>[deposit.id],
    );
  }

  static SavingsGoal _goalFromRow(Map<String, Object?> row) {
    GoalKind kind = GoalKind.savings;
    for (final GoalKind candidate in GoalKind.values) {
      if (candidate.name == '${row['kind']}') kind = candidate;
    }
    return SavingsGoal(
      id: (row['id'] as num?)?.toInt(),
      name: '${row['name']}',
      kind: kind,
      target: (row['target'] as num?)?.toDouble() ?? 0,
      monthlyDeposit: (row['monthly_deposit'] as num?)?.toDouble() ?? 0,
      depositDay: (row['deposit_day'] as num?)?.toInt() ?? 1,
      targetDate: DateTime.tryParse('${row['target_date']}'),
      openingBalance: (row['opening_balance'] as num?)?.toDouble() ?? 0,
      archived: ((row['archived'] as num?)?.toInt() ?? 0) != 0,
      createdAt:
          DateTime.tryParse('${row['created_at']}') ?? DateTime(2026, 1, 1),
    );
  }

  static GoalDeposit _depositFromRow(Map<String, Object?> row) {
    DepositStatus status = DepositStatus.due;
    for (final DepositStatus candidate in DepositStatus.values) {
      if (candidate.name == '${row['status']}') status = candidate;
    }
    return GoalDeposit(
      id: (row['id'] as num?)?.toInt(),
      goalId: (row['goal_id'] as num?)?.toInt() ?? 0,
      dueAt: DateTime.tryParse('${row['due_at']}') ?? DateTime(2026, 1, 1),
      amount: (row['amount'] as num?)?.toDouble() ?? 0,
      status: status,
      matchedTransactionId: (row['matched_transaction_id'] as num?)?.toInt(),
      matchedAt: DateTime.tryParse('${row['matched_at']}'),
      note: row['note'] == null ? null : '${row['note']}',
    );
  }
}
