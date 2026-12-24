// Table policy for portable wallet snapshots. Names are source-controlled,
// never supplied by the backup file. Keep the ordering parent-first.
import 'package:sqflite/sqflite.dart';

const List<String> coreBackupTables = <String>[
  'accounts',
  'account_tails',
  'custom_categories',
  'merchant_rules',
  'keywords',
  'transactions',
  'sms_review_queue',
  'simulator_transactions',
  'category_budgets',
  'subscriptions',
  'subscription_dismissals',
  'subscription_charges',
  'instalment_plans',
  'instalment_payments',
  'app_meta',
];

const List<String> obligationsBackupTables = <String>[
  'ora_obligation_marks',
  'ora_card_terms',
  'ora_gameyas',
  'ora_gameya_members',
  'ora_loans',
  'ora_loan_events',
  'ora_splits',
  'ora_split_shares',
];

// Optional feature tables whose source schema was audited on the ORA Budgets
// and Wealth branches. Restore can create these on a clean install without
// opening their screens; the feature-owned declarations must stay compatible.
// The newer goals schema uses piastres, while Wealth's current schema still
// stores EGP columns as pounds. Geometry/weights are not currency.
const Map<String, String> optionalBackupSchemas = <String, String>{
  'budget_priorities': '''
    CREATE TABLE IF NOT EXISTS budget_priorities (
        category_id TEXT PRIMARY KEY,
        priority TEXT NOT NULL,
        updated_at TEXT
    )
  ''',
  'budget_alert_log': '''
    CREATE TABLE IF NOT EXISTS budget_alert_log (
        alert_key TEXT PRIMARY KEY,
        sent_at TEXT NOT NULL
    )
  ''',
  'budget_settings': '''
    CREATE TABLE IF NOT EXISTS budget_settings (
        key TEXT PRIMARY KEY,
        value TEXT NOT NULL
    )
  ''',
  'subcategory_rules': '''
    CREATE TABLE IF NOT EXISTS subcategory_rules (
        merchant_key TEXT PRIMARY KEY,
        category_id TEXT NOT NULL,
        created_at TEXT NOT NULL
    )
  ''',
  'savings_goals': '''
    CREATE TABLE IF NOT EXISTS savings_goals (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        kind TEXT NOT NULL,
        target INTEGER NOT NULL CHECK (typeof(target) = 'integer'),
        monthly_deposit INTEGER NOT NULL CHECK (typeof(monthly_deposit) = 'integer'),
        deposit_day INTEGER NOT NULL,
        target_date TEXT,
        opening_balance INTEGER NOT NULL DEFAULT 0 CHECK (typeof(opening_balance) = 'integer'),
        archived INTEGER NOT NULL DEFAULT 0,
        created_at TEXT NOT NULL
    )
  ''',
  'savings_deposits': '''
    CREATE TABLE IF NOT EXISTS savings_deposits (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        goal_id INTEGER NOT NULL,
        due_at TEXT NOT NULL,
        amount INTEGER NOT NULL CHECK (typeof(amount) = 'integer'),
        status TEXT NOT NULL,
        matched_transaction_id INTEGER,
        matched_at TEXT,
        note TEXT,
        UNIQUE(goal_id, due_at)
    )
  ''',
  'ora_wealth_assets': '''
    CREATE TABLE IF NOT EXISTS ora_wealth_assets (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        kind TEXT NOT NULL,
        name TEXT NOT NULL,
        value_egp REAL NOT NULL,
        note TEXT,
        created_at TEXT NOT NULL
    )
  ''',
  'ora_wealth_gold': '''
    CREATE TABLE IF NOT EXISTS ora_wealth_gold (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        karat INTEGER NOT NULL,
        grams REAL NOT NULL,
        note TEXT,
        created_at TEXT NOT NULL
    )
  ''',
  'ora_wealth_purchases': '''
    CREATE TABLE IF NOT EXISTS ora_wealth_purchases (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        amount_egp REAL NOT NULL,
        grams REAL NOT NULL,
        karat INTEGER NOT NULL,
        photo_path TEXT,
        making_charge REAL,
        note TEXT,
        at TEXT NOT NULL,
        created_at TEXT NOT NULL
    )
  ''',
  'ora_wealth_settings': '''
    CREATE TABLE IF NOT EXISTS ora_wealth_settings (
        key TEXT PRIMARY KEY,
        value TEXT NOT NULL,
        updated_at TEXT NOT NULL
    )
  ''',
  'ora_wealth_snapshots': '''
    CREATE TABLE IF NOT EXISTS ora_wealth_snapshots (
        day TEXT PRIMARY KEY,
        net_egp REAL NOT NULL,
        assets_egp REAL NOT NULL,
        debts_egp REAL NOT NULL,
        created_at TEXT NOT NULL
    )
  ''',
  'ora_wealth_zakat_choice': '''
    CREATE TABLE IF NOT EXISTS ora_wealth_zakat_choice (
        asset_key TEXT PRIMARY KEY,
        included INTEGER NOT NULL
    )
  ''',
};

final List<String> coveredBackupTables = List<String>.unmodifiable(<String>[
  ...coreBackupTables,
  ...obligationsBackupTables,
  ...optionalBackupSchemas.keys,
]);

const Map<String, String> excludedBackupTables = <String, String>{
  'sqlite_sequence':
      'SQLite internals; portable per-table counters are exported separately.',
  'sqlite_stat1':
      'Derived SQLite query-planner statistics, regenerated as needed.',
  'sqlite_stat4': 'Derived SQLite histogram statistics, regenerated as needed.',
  // على الجهاز الحقيقي سكليت بيعمل الجدول ده لوحده ويحط فيه لغة القاعدة.
  // مش بيانات مستخدم، ومابيتنسخش ومابيتستعادش — بس لازم يتعرف هنا، وإلا
  // التصدير بيرمي «No backup policy for tables: android_metadata»
  // (اتشافت على الإيميوليتر في رن 51570879967).
  'android_metadata':
      'Android/SQLite internals: the database locale row, recreated by the platform.',
};

// app_meta contains both portable data and device-specific settings. Export
// only these known user records. Other keys (permission state, app-lock and
// backup scheduling, last backup path, progress/cursors) stay on this device.
const Set<String> portableBackupMetaKeys = <String>{
  'user_name',
  'payday_day',
  'ora_insight_day_close_v1',
  'ora.data.recon.v1',
};

Future<Set<String>> assertBackupSchemaCovered(DatabaseExecutor db) async {
  final tables = (await db.rawQuery(
    "SELECT name FROM sqlite_master WHERE type = 'table'",
  )).map((row) => row['name'] as String).toSet();
  final unknown = tables.difference(<String>{
    ...coveredBackupTables,
    ...excludedBackupTables.keys,
  });
  if (unknown.isNotEmpty) {
    throw StateError('No backup policy for tables: ${unknown.join(', ')}');
  }
  final missing = coreBackupTables.toSet().difference(tables);
  if (missing.isNotEmpty) {
    throw StateError(
      'Required backup tables are missing: ${missing.join(', ')}',
    );
  }
  return tables;
}
