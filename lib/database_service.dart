// خدمة قاعدة البيانات: المخطّط، الترقيات، والاستيراد/التصدير. اتقالت من
// lib/main.dart في بند ٥٦ مرحلة ٣ زي ما هي، وmain بيعمل import+export.

import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';

import 'account_variants.dart';
import 'account_sync.dart';
import 'app_lock.dart';
import 'auto_backup.dart';
import 'full_wallet_backup.dart';
import 'tracks/obligations/store.dart' show SqliteObligationsRepository;
import 'bank_directory.dart';
import 'build_flags.dart';
import 'categories.dart';
import 'digits.dart';
import 'inbox_backlog.dart';
import 'last4.dart';
import 'legacy_title.dart';
import 'merchant_rules.dart';
import 'money_format.dart';
import 'money_storage.dart';
import 'piastres.dart';
import 'operation_label.dart';
import 'tracks/budgets/budget_rules.dart' as budget_rules;
import 'raw_messages_export.dart';
import 'instalments.dart';

import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart' as p;

import 'subscription_link.dart';
import 'subscriptions.dart';
import 'keywords.dart';
import 'keywords_store.dart';
import 'review_queue.dart';
import 'sms_benchmark_fixtures.dart';
import 'simulated_transactions_page.dart';
import 'simulator_cleanup.dart';
import 'promo_text.dart';
import 'sms_inbox.dart';
import 'transfer_rules.dart';
import 'wallet_topup.dart';
import 'unlinked_transactions.dart';
import 'user_name.dart';
import 'sms_parser.dart';

class DatabaseService
    implements InboxImportStore, LockKeyValueStore, BackupMetaStore {
  static final DatabaseService instance = DatabaseService._init();
  // Per-instance handle so a test can open an isolated database without
  // touching the singleton the running app uses.
  Database? _database;
  DatabaseService._init();

  Future<Database> get database async {
    if (_database != null) return _database!;
    final dbPath = await getDatabasesPath();
    _database = await _openAt(p.join(dbPath, 'smart_wallet_egypt_approved.db'));
    return _database!;
  }

  /// طابور الكتابة: كل كتابة في القاعدة بتعدّي من هنا واحد ورا التاني،
  /// ولو القاعدة كانت مشغولة (كاتب تاني، أو نسخة احتياطية) بتعيد المحاولة
  /// بفاصل قصير بدل ما ترمي «database is locked» في وش المستخدم.
  ///
  /// ده مش بديل عن WAL: WAL بيمنع تعارض القارئ مع الكاتب، والطابور بيمنع
  /// تعارض كاتبين جوه نفس العملية.
  static Future<void> _writeTail = Future<void>.value();

  static const List<int> _writeRetryDelaysMs = <int>[40, 120, 300, 700, 1500];

  Future<T> serializedWrite<T>(Future<T> Function() action) {
    final Completer<T> done = Completer<T>();
    _writeTail = _writeTail.then((_) async {
      Object? lastError;
      for (int attempt = 0; attempt <= _writeRetryDelaysMs.length; attempt++) {
        try {
          done.complete(await action());
          return;
        } catch (error) {
          lastError = error;
          final String text = '$error'.toLowerCase();
          final bool busy = text.contains('locked') || text.contains('busy');
          if (!busy || attempt == _writeRetryDelaysMs.length) break;
          await Future<void>.delayed(
            Duration(milliseconds: _writeRetryDelaysMs[attempt]),
          );
        }
      }
      done.completeError(lastError!);
    });
    // الخطأ بيتسلّم للمستدعي، والطابور بيكمّل للكتابة اللي بعده.
    _writeTail = _writeTail.catchError((Object _) {});
    return done.future;
  }

  static Future<Database> _openAt(
    String path, {
    bool singleInstance = true,
  }) => openDatabase(
    path,
    version: 20,
    // Tests open the same in-memory path more than once and must get a
    // separate database each time; the app keeps one cached handle.
    singleInstance: singleInstance,
    // Two test files can reach the same database file at once, and the app
    // itself can import SMS while a backup is running. Without a busy
    // timeout SQLite fails the second writer immediately with "database is
    // locked" instead of waiting for the first one to finish.
    onConfigure: (db) async {
      // PRAGMA لازم rawQuery: على Android، execute بيرمي
      // «Queries can be performed using SQLiteDatabase query or rawQuery
      // methods only» وده بيمنع فتح قاعدة البيانات على الجهاز خالص.
      //
      // WAL: القارئ مايتقفلش وقت الكتابة، والكتابة بتبقى أسرع لأن الـfsync
      // بيتعمل مرة على الـ-wal مش على القاعدة كلها. القرار ده من صاحب المشروع
      // (2026-12-19) بعد ما قياس الضغط طلّع إن الكاتب التاني بياخد
      // «database is locked» فوراً في وضع journal.
      // قاعدة in-memory (وبعض اختبارات الفتح المتكرر) مابتدعمش WAL؛
      // الفشل هنا مش فشل فتح، فبنكمّل بالوضع الافتراضي.
      try {
        await db.rawQuery('PRAGMA journal_mode = WAL');
      } catch (error) {
        debugPrint('WAL unavailable, keeping the default journal: $error');
      }
      await db.rawQuery('PRAGMA busy_timeout = 5000');
    },
    onCreate: (db, version) async {
      await db.execute('''
          CREATE TABLE accounts (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            bank_name TEXT NOT NULL,
            account_type TEXT NOT NULL,
            last4 TEXT NOT NULL,
            balance REAL NOT NULL,
            closed_at TEXT,
            wallet_number TEXT,
            credit_limit REAL,
            statement_day INTEGER,
            due_day INTEGER,
            legacy_available INTEGER NOT NULL DEFAULT 0
          )
        ''');

      await createAccountTails(db);

      await _createCustomCategories(db);

      // مفتاح/قيمة لبيانات التطبيق اللي مش حساب ولا معاملة: دلوقتي علامة
      // آخر استيراد من صندوق الرسائل.
      await createAppMeta(db);

      // رسايل المحلّل رفضها: جدول إضافة بس، فمفيش صف قديم بيتلمس.
      await createReviewQueue(db);

      // قواعد التصنيف اللي التطبيق بيتعلمها من تعديلات المستخدم.
      await createMerchantRules(db);

      // كلمات المستخدم: الكلمة اللي بتقرر الرسالة دي حركة مالية ولا لأ،
      // ومصروف ولا دخل، وتروح على أي حساب.
      await createKeywordsTable(db);

      // ميزانيات التصنيفات والاشتراكات المثبتة.
      await createBudgetsAndSubscriptions(db);
      await createInstalmentTables(db);
      await createSubscriptionCharges(db);
      await addSubscriptionReminderColumns(db);

      await db.execute('''
          CREATE TABLE transactions (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            account_id INTEGER,
            title TEXT NOT NULL,
            type TEXT NOT NULL,
            amount REAL NOT NULL,
            category TEXT NOT NULL,
            raw_sms TEXT NOT NULL,
            source_sender TEXT,
            received_at TEXT,
            dedupe_key TEXT UNIQUE,
            created_at TEXT NOT NULL,
            manual_account_choice INTEGER NOT NULL DEFAULT 0,
            sync_balance_excluded INTEGER NOT NULL DEFAULT 0,
            category_rule TEXT,
            account_tail TEXT,
            counterparty TEXT,
            reference TEXT,
            keyword_word TEXT
          )
        ''');
      await _createSimulationProvenance(db);
      await migrateLedgerToPiastres(db);
    },
    onUpgrade: (db, oldVersion, newVersion) async {
      if (oldVersion < 2) {
        await migrateV1ToV2(db);
      }
      if (oldVersion < 3) {
        // الحساب المقفول بيفضل موجود بمعاملاته، وclosed_at هي اللي بتعلّمه.
        await db.execute('ALTER TABLE accounts ADD COLUMN closed_at TEXT');
      }
      if (oldVersion < 4) {
        // تصنيفات المستخدم في جدول لوحدها. إضافة بس: مفيش عمود بيتغيّر
        // ومفيش صف بيتلمس، فأي حساب قديم بيفتح زي ما هو.
        await _createCustomCategories(db);
      }
      if (oldVersion < 5) {
        // إضافة جدول بس: مفيش صف قديم بيتلمس. علامة آخر استيراد بتتولد
        // عند أول فتح بعد الترقية، فالصندوق القديم بيفضل أرشيف.
        await createAppMeta(db);
      }
      if (oldVersion < 6) {
        // ترحيل عناوين الصفوف القديمة على القاعدة الجديدة. بيشتغل مرة واحدة
        // هنا، فمستحيل يتكرر مع كل فتحة.
        await backfillOperationLabels(db);
      }
      if (oldVersion < 7) {
        await db.execute(
          'ALTER TABLE transactions ADD COLUMN '
          'manual_account_choice INTEGER NOT NULL DEFAULT 0',
        );
        await db.execute(
          'ALTER TABLE transactions ADD COLUMN '
          'sync_balance_excluded INTEGER NOT NULL DEFAULT 0',
        );
      }
      if (oldVersion < 8) {
        // جدول جديد بس. الرسايل اللي اتقريت قبل الترقية مش موجودة فيه،
        // فالقايمة بتبدأ من أول رسالة تترفض بعد التحديث.
        await createReviewQueue(db);
      }
      if (oldVersion < 9) await _createSimulationProvenance(db);
      if (oldVersion < 10) {
        // جدول القواعد + عمود على المعاملات بيقول الصف ده اتسجل بقاعدة
        // أنهي متجر. الاتنين إضافة: مفيش صف قديم بيتغيّر، وكل الصفوف
        // القديمة category_rule فيها NULL (يعني تصنيف تلقائي).
        await createMerchantRules(db);
        await db.execute(
          'ALTER TABLE transactions ADD COLUMN category_rule TEXT',
        );
      }
      if (oldVersion < 11) {
        // آخر أربع خانات زي ما الرسالة كتبتهم، وفيهم المقنّع (X675).
        // إضافة: الصفوف القديمة NULL وبتكمل بعرض رقم الحساب المرتبط.
        await db.execute(
          'ALTER TABLE transactions ADD COLUMN account_tail TEXT',
        );
      }
      if (oldVersion < 13) {
        // جداول جديدة بس: مفيش عمود بيتغيّر ومفيش صف قديم بيتلمس.
        await createBudgetsAndSubscriptions(db);
      }
      if (oldVersion < 14) {
        // جداول الأقساط، وأربع أعمدة على الاشتراكات المثبتة. كله إضافة:
        // مفيش صف قديم بيتغيّر، والاشتراكات الموجودة بتكمل شغالة بمفتاح
        // المتجر بتاعها. بيتنفّذ بعد بلوك ١٣ عشان جدول الاشتراكات يكون
        // موجود قبل الأعمدة الجديدة عليه.
        await createInstalmentTables(db);
      }
      if (oldVersion < 12) {
        // رقم الطرف التاني في تحويل المحفظة، ورقم محفظته هو على الحساب.
        // الاتنين إضافة: الصفوف والحسابات القديمة NULL وبتكمل زي ما هي.
        await db.execute(
          'ALTER TABLE transactions ADD COLUMN counterparty TEXT',
        );
        await db.execute('ALTER TABLE accounts ADD COLUMN wallet_number TEXT');
        await db.execute('ALTER TABLE transactions ADD COLUMN reference TEXT');
      }
      if (oldVersion < 16) {
        // كتابات الحساب في جدول لوحده. إضافة بس: مفيش عمود بيتغيّر،
        // و`accounts.last4` بيفضل الكتابة الأولى، والتعبئة بتعمل صف واحد
        // لكل حساب موجود من نفس العمود.
        await createAccountTails(db);
        await backfillAccountTails(db);
      }
      if (oldVersion < 17) {
        // إصلاح الذيل اللي اتخزن من قدام الرقم. بيشتغل مرة واحدة هنا،
        // وبيصلّح بس اللي الدليل عليه موجود في القاعدة نفسها.
        await repairWalletTailPrefixes(db);
      }
      if (oldVersion < 15) {
        // إضافة بس: تلات أعمدة على الحسابات (حد الكارت، ويوم الكشف، ويوم
        // السداد) واتنين على الخطط (المبلغ الممول والنسبة). كلها NULL في
        // الصفوف القديمة، وNULL معناها «لسه مش متسجل» مش صفر.
        await addCardAndRateColumns(db);
      }
      if (oldVersion < 16) {
        // إضافة بس: جدول خصومات الاشتراكات، وعمودين للتذكير على
        // الاشتراكات. الاشتراكات القديمة بتفتح بتذكير مقفول، فمحدش بيفاجأ
        // بتنبهات هو ماطلبهاش.
        await createSubscriptionCharges(db);
        await addSubscriptionReminderColumns(db);
      }
      if (oldVersion < 18) {
        // رصيد الكارت كان «الحد المتاح» قبل 1.8.0 وبقى «اللي عليه». الرقم
        // نفسه بمعنى مقلوب، فبيتحوّل مرة واحدة هنا (شوف
        // convertCardBalancesToDebt). بيشتغل بعد بلوك ١٥ عشان عمود الحد
        // يكون موجود قبل ما نقراه.
        await addLegacyAvailableColumn(db);
        await convertCardBalancesToDebt(db);
      }
      if (oldVersion < 19) {
        // إضافة بس: جدول كلمات المستخدم، وعمود على المعاملات بيقول الكلمة
        // اللي قررت الصف. الصفوف القديمة `keyword_word` فيها NULL، وده
        // معناه «اتقرر من غير كلمة» — مفيش صف بيتغيّر ومفيش رصيد بيتحرك.
        await createKeywordsTable(db);
        await addKeywordWordColumn(db);
      }
      if (oldVersion < 20) await migrateLedgerToPiastres(db);
    },
  );

  /// أعمدة الكارت (الحد، يوم الكشف، يوم السداد) وأعمدة طريقة الفايدة على
  /// الخطط (المبلغ الممول، النسبة). كلها nullable وبتتضاف بس لو الجدول موجود
  /// والعمود ناقص — نفس حراسة الاشتراكات، عشان قاعدة قديمة ماتفشلش في الفتح.
  /// إصلاح الذيل اللي اتخزن من قدام الرقم.
  ///
  /// قبل الإصلاح كانت خانة الرقم بتقص أول أربع خانات، فحساب اتكتب برقم تليفون
  /// كامل اتحفظ بذيل زي «0101» ومستحيل يطابق أي رسالة. الإصلاح بيمشي على
  /// الحسابات اللي عندها رقم محفظة متسجل، وبيصلّح الذيل بس لما الذيل المخزَّن
  /// يبقى بادئة للرقم ده — يعني الدليل موجود في القاعدة نفسها. أي حساب مالوش
  /// رقم، أو ذيله مش بادئة لأي رقم، بيتساب زي ما هو ويتصلح من شاشة التعديل.
  /// ترحيل بيخمّن أسوأ من حساب بيتصلح مرة بإيد صاحبه.
  @visibleForTesting
  static Future<void> repairWalletTailPrefixes(DatabaseExecutor db) async {
    final List<Map<String, Object?>> rows = await db.query(
      'accounts',
      columns: <String>['id', 'last4', 'wallet_number'],
    );
    for (final Map<String, Object?> row in rows) {
      final String number = digitsOnly('${row['wallet_number'] ?? ''}');
      if (number.length < 5) continue;
      final String stored = normalizeLast4('${row['last4'] ?? ''}');
      final String tail = number.substring(number.length - 4);
      if (stored.isEmpty || stored == tail) continue;
      if (!number.startsWith(stored)) continue;
      await db.update(
        'accounts',
        <String, Object?>{'last4': tail},
        where: 'id = ?',
        whereArgs: <Object?>[row['id']],
      );
    }
  }

  /// عمود علامة «الرصيد لسه حد متاح»: القيمة 1 معناها إن `accounts.balance`
  /// للكارت ده لسه رقم «الحد الائتماني المتاح» اللي 1.7.1 كتبه، مش المديونية.
  ///
  /// إضافة عمود بس، زي إصلاح الذيل: مفيش صف قديم بيتغيّر هنا، والصفوف
  /// الجديدة بتاخده صفر من نفسه.
  @visibleForTesting
  static Future<void> addLegacyAvailableColumn(DatabaseExecutor db) async {
    final List<Map<String, Object?>> info = await db.rawQuery(
      'PRAGMA table_info(accounts)',
    );
    final Set<String> present = <String>{
      for (final Map<String, Object?> row in info) '${row['name']}',
    };
    if (present.contains('legacy_available')) return;
    await db.execute(
      'ALTER TABLE accounts ADD COLUMN '
      'legacy_available INTEGER NOT NULL DEFAULT 0',
    );
  }

  /// من 1.8.0 رصيد الكارت بقى اللي عليه (مديونية)، وقبل كده كان «الحد
  /// الائتماني المتاح» اللي الرسالة بتقوله (1.7.1: `updated =
  /// parsed.newAvailableCredit`). نفس الرقم بمعنى مقلوب، والقاعدة مش بتعرف
  /// تفرّق، فالتحويل بيحصل مرة واحدة هنا.
  ///
  /// الحد معروف: المديونية = الحد − المتاح، وده حساب من رقمين الاتنين
  /// موجودين في القاعدة نفسها.
  ///
  /// الحد مجهول: مفيش تحويل ممكن، فمفيش رقم بيتألف. الرصيد بيتساب زي ما هو
  /// والكارت بياخد علامة `legacy_available`، و`needsCreditLimit` بيطلبه الحد
  /// زي أي كارت جديد من غير حد. والشاشة بتسمّي الرقم باسمه القديم لحد ما
  /// الحد يتسجل، وأول ما يتسجل بيتحوّل بنفس الحساب اللي فوق
  /// (شوف [saveAccountCreditLimit]).
  ///
  /// الكاش والحسابات المقفولة مابتتلمسش: المقفول رصيده جزء من سجله القديم
  /// ومش داخل في أي إجمالي.
  @visibleForTesting
  static Future<void> convertCardBalancesToDebt(DatabaseExecutor db) async {
    // القاعدة دي بتشتغل على الجنيه: بتحسب «الحد − الرصيد» وتكتب الناتج.
    // على قاعدة schema 20 العمودين قرش، والطرح نفسه هيطلع صح بالقرش بس
    // المعنى مقلوب — والمكتوب double في عمود integer. عشان كده بترفض تشتغل
    // أصلاً على قاعدة اتصلحت، بدل ما تعتمد على ترتيب onUpgrade (بلوك ١٨
    // قبل بلوك ٢٠) للأبد: لو حد ناداها بعد الترقية أو غيّر الترتيب، الوقفة
    // دي بتمنع تلف الأرصدة بدل ما تسيبه يحصل بالصمت.
    await _refuseOnPiastreLedger(db, 'accounts', 'balance');
    final List<Map<String, Object?>> cards = await db.query(
      'accounts',
      columns: <String>['id', 'balance', 'credit_limit'],
      where: "account_type = 'credit_card' AND closed_at IS NULL",
    );
    for (final Map<String, Object?> card in cards) {
      final double? limit = (card['credit_limit'] as num?)?.toDouble();
      final double stored = (card['balance'] as num?)?.toDouble() ?? 0;
      if (limit != null && limit > 0) {
        await db.update(
          'accounts',
          <String, Object?>{'balance': limit - stored, 'legacy_available': 0},
          where: 'id = ?',
          whereArgs: <Object?>[card['id']],
        );
      } else {
        await db.update(
          'accounts',
          <String, Object?>{'legacy_available': 1},
          where: 'id = ?',
          whereArgs: <Object?>[card['id']],
        );
      }
    }
  }

  /// بترمي لو الجدول اللي هيتم تحويله بقى بالقرش (schema 20). بتقرا نوع
  /// العمود من `PRAGMA table_info` — نفس الطريقة اللي `migrateLedgerToPiastres`
  /// بتعرف بيها إنها اشتغلت قبل كده.
  static Future<void> _refuseOnPiastreLedger(
    DatabaseExecutor db,
    String table,
    String column,
  ) async {
    final List<Map<String, Object?>> info = await db.rawQuery(
      'PRAGMA table_info("$table")',
    );
    for (final Map<String, Object?> field in info) {
      if (field['name'] != column) continue;
      if ('${field['type']}'.toUpperCase() == 'INTEGER') {
        throw StateError(
          'Refusing to convert $table.$column: the ledger is already stored '
          'in piastres',
        );
      }
      return;
    }
  }

  static Future<void> addCardAndRateColumns(DatabaseExecutor db) async {
    Future<void> add(String table, List<String> columns) async {
      final List<Map<String, Object?>> found = await db.rawQuery(
        "SELECT name FROM sqlite_master WHERE type = 'table' AND name = ?",
        <Object?>[table],
      );
      if (found.isEmpty) return;
      final List<Map<String, Object?>> info = await db.rawQuery(
        'PRAGMA table_info($table)',
      );
      final Set<String> present = <String>{
        for (final Map<String, Object?> row in info) '${row['name']}',
      };
      for (final String column in columns) {
        final String name = column.split(' ').first;
        if (present.contains(name)) continue;
        await db.execute('ALTER TABLE $table ADD COLUMN $column');
      }
    }

    await add('accounts', <String>[
      'credit_limit REAL',
      'statement_day INTEGER',
      'due_day INTEGER',
    ]);
    await add('instalment_plans', <String>[
      'financed_amount REAL',
      'rate_percent REAL',
    ]);
  }

  /// خصومات الاشتراكات: صف لكل خصم اتطابق مع اشتراك مثبّت.
  ///
  /// `transaction_id` فريد، وده اللي بيمنع الخصم الواحد يتحسب مرتين: الرسالة
  /// لو وصلت تاني بتترفض «مكررة» قبل ما توصل هنا، ولو وصلت لأي سبب تاني
  /// القيد الفريد بيرفض الصف التاني. والربط بيتم جوّا نفس المعاملة اللي
  /// بتسجل الخصم، فمستحيل يبقى فيه خصم من غير معاملة أو العكس.
  static Future<void> createSubscriptionCharges(DatabaseExecutor db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS subscription_charges (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        subscription_id INTEGER NOT NULL,
        transaction_id INTEGER NOT NULL UNIQUE,
        amount REAL NOT NULL,
        expected_amount REAL NOT NULL,
        status TEXT NOT NULL,
        charged_at TEXT NOT NULL,
        created_at TEXT NOT NULL
      )
    ''');
    await db.execute('''
      CREATE INDEX IF NOT EXISTS subscription_charges_sub
      ON subscription_charges(subscription_id, charged_at)
    ''');
  }

  /// عمودين التذكير على الاشتراكات، بحراسة نفس جدول الاشتراكات (قاعدة قديمة
  /// جداً مش فيها الجدول ده أصلاً، والـALTER عليها كان بيفشل الفتح كله).
  static Future<void> addSubscriptionReminderColumns(
    DatabaseExecutor db,
  ) async {
    final List<Map<String, Object?>> tables = await db.rawQuery(
      "SELECT name FROM sqlite_master WHERE type = 'table' AND name = 'subscriptions'",
    );
    if (tables.isEmpty) return;
    final List<Map<String, Object?>> columns = await db.rawQuery(
      'PRAGMA table_info(subscriptions)',
    );
    final Set<String> present = <String>{
      for (final Map<String, Object?> row in columns) '${row['name']}',
    };
    for (final String column in <String>[
      'reminder_enabled INTEGER NOT NULL DEFAULT 0',
      'reminder_days_before INTEGER NOT NULL DEFAULT 2',
    ]) {
      final String name = column.split(' ').first;
      if (present.contains(name)) continue;
      await db.execute('ALTER TABLE subscriptions ADD COLUMN $column');
    }
  }

  /// ميزانية شهرية لكل تصنيف، والاشتراكات اللي المستخدم ثبّتها أو رفضها.
  /// إضافة بس: تلات جداول جديدة، ومفيش حاجة قديمة بتتغيّر.
  static Future<void> createBudgetsAndSubscriptions(DatabaseExecutor db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS category_budgets (
        category_id TEXT PRIMARY KEY,
        monthly_limit REAL NOT NULL,
        updated_at TEXT
      )
    ''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS subscriptions (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        merchant_key TEXT NOT NULL UNIQUE,
        label TEXT NOT NULL,
        amount REAL NOT NULL,
        cadence_days INTEGER NOT NULL,
        next_due_at TEXT,
        created_at TEXT NOT NULL
      )
    ''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS subscription_dismissals (
        merchant_key TEXT PRIMARY KEY,
        dismissed_at TEXT
      )
    ''');
  }

  /// جداول الأقساط، والأعمدة اللي الاشتراك محتاجها عشان يبقى ليه اسم وعلامة
  /// ويوم خصم وتشغيل/إيقاف.
  ///
  /// إضافة بس: جدولين جديدين، وأربع أعمدة على `subscriptions` اللي اتولدت في
  /// ١٣. الصفوف القديمة بتاخد الافتراضيات (مفعّل، لون ٠، مفيش يوم خصم)، وده
  /// مش تخمين بيغيّر رقم فلوس.
  static Future<void> createInstalmentTables(DatabaseExecutor db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS instalment_plans (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        provider_name TEXT NOT NULL,
        provider_mark TEXT NOT NULL,
        monthly_amount REAL NOT NULL,
        instalment_count INTEGER NOT NULL,
        paid_count INTEGER NOT NULL DEFAULT 0,
        start_date TEXT NOT NULL,
        status TEXT NOT NULL DEFAULT 'active',
        purchase_price REAL,
        down_payment REAL,
        financed_amount REAL,
        rate_percent REAL,
        category_id TEXT,
        reminder_enabled INTEGER NOT NULL DEFAULT 1,
        reminder_days_before INTEGER NOT NULL DEFAULT 2,
        color_index INTEGER NOT NULL DEFAULT 0,
        created_at TEXT NOT NULL
      )
    ''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS instalment_payments (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        plan_id INTEGER NOT NULL,
        instalment_index INTEGER NOT NULL,
        paid_at TEXT NOT NULL,
        amount REAL NOT NULL
      )
    ''');
    await db.execute('''
      CREATE INDEX IF NOT EXISTS instalment_payments_plan
      ON instalment_payments(plan_id, instalment_index)
    ''');
    // الأعمدة دي بتتضاف بس لو الجدول موجود والعمود ناقص. قاعدة قديمة (قبل
    // ١٣) مابيكونش فيها جدول `subscriptions` أصلاً، والـALTER عليها كان
    // بيفشل الفتح كله: «no such table: subscriptions».
    final List<Map<String, Object?>> tables = await db.rawQuery(
      "SELECT name FROM sqlite_master WHERE type = 'table' AND name = 'subscriptions'",
    );
    if (tables.isEmpty) return;
    final List<Map<String, Object?>> columns = await db.rawQuery(
      'PRAGMA table_info(subscriptions)',
    );
    final Set<String> present = <String>{
      for (final Map<String, Object?> row in columns) '${row['name']}',
    };
    for (final String column in <String>[
      'mark TEXT',
      'billing_day INTEGER',
      'enabled INTEGER NOT NULL DEFAULT 1',
      'color_index INTEGER NOT NULL DEFAULT 0',
    ]) {
      final String name = column.split(' ').first;
      if (present.contains(name)) continue;
      await db.execute('ALTER TABLE subscriptions ADD COLUMN $column');
    }
  }

  static Future<void> _createSimulationProvenance(DatabaseExecutor db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS simulator_transactions (
        transaction_id INTEGER PRIMARY KEY,
        ever_linked INTEGER NOT NULL CHECK (ever_linked IN (0, 1))
      )
    ''');
    // Cover manual assignment, automatic sync and future SQLite link paths.
    // Never re-enable cleanup after any link, even if later undone.
    await db.execute('''
      CREATE TRIGGER IF NOT EXISTS simulator_transaction_linked
      AFTER UPDATE OF account_id ON transactions WHEN NEW.account_id IS NOT NULL
      BEGIN
        UPDATE simulator_transactions SET ever_linked = 1 WHERE transaction_id = NEW.id;
      END
    ''');
    await db.execute('''
      CREATE TRIGGER IF NOT EXISTS simulator_transaction_deleted
      AFTER DELETE ON transactions
      BEGIN
        DELETE FROM simulator_transactions WHERE transaction_id = OLD.id;
      END
    ''');
  }

  /// مفتاح علامة ترحيل العناوين القديمة في جدول app_meta. قيمته بتحمل عدّاد
  /// الترحيل نفسه، فالسطر في السجل بيبقى رقم على ورق مش كلام في شات.
  static const String labelsBackfillKey = 'labels_backfill_1_3_0';

  /// ترحيل عنوان كل صف قديم على القاعدة الجديدة، بشرط واحد:
  /// العنوان المحفوظ لازم يكون بالظبط اللي القاعدة القديمة كانت هتكتبه لنفس نص
  /// الرسالة. لو مختلف، يبقى واحد كتبه بإيده، ويفضل زي ما هو.
  ///
  /// بيشتغل من `onUpgrade` لما قاعدة البيانات تبقى 6، وعلامة `app_meta` بتقفل
  /// الباب على أي تشغيل تاني. الصفوف اللي مالهاش مرسل محفوظ (اتكتبت قبل الإصدار
  /// التاني من القاعدة) بتتعدّ وتتساب زي ما هي: القاعدة القديمة كانت بتستخدم
  /// المرسل كاسم افتراضي، فمن غيره مفيش دليل.
  ///
  /// التكلفة: قراءة الصفوف مرة، وحساب بسيط لكل صف، وكتابة للصفوف اللي اتغيّرت
  /// بس — جوّه نفس الترحيل. ألف صف بتاخد أجزاء من الثانية.
  @visibleForTesting
  static Future<Map<String, int>> backfillOperationLabels(
    DatabaseExecutor db,
  ) async {
    final List<Map<String, Object?>> marker = await db.query(
      'app_meta',
      columns: <String>['value'],
      where: 'key = ?',
      whereArgs: <Object?>[labelsBackfillKey],
      limit: 1,
    );
    if (marker.isNotEmpty) {
      return const <String, int>{'changed': 0, 'kept': 0, 'no_sender': 0};
    }

    final List<Map<String, Object?>> rows = await db.query(
      'transactions',
      columns: <String>['id', 'title', 'raw_sms', 'source_sender', 'type'],
    );
    int changed = 0;
    int kept = 0;
    int noSender = 0;
    for (final Map<String, Object?> row in rows) {
      final String title = (row['title'] ?? '').toString().trim();
      final String body = (row['raw_sms'] ?? '').toString();
      final String type = (row['type'] ?? 'debit').toString();
      final LegacyTitle? legacy = legacyTitleFor(
        body,
        row['source_sender']?.toString(),
      );
      if (legacy == null) {
        noSender++;
        continue;
      }
      // المقارنة من غير حالة الحروف: المرسل بيتخزن بحروف صغيرة، والقاعدة
      // القديمة كانت بتكتبه زي ما وصل.
      if (legacy.title.toLowerCase() != title.toLowerCase()) {
        kept++;
        continue;
      }
      final bool own = isOwnAccountTransferText(body);
      final OperationLabel label = operationLabelFor(
        body: body,
        type: type,
        namedParty: legacy.namedParty,
        ownAccountTransfer: own,
      );
      if (label.title == title) {
        kept++;
        continue;
      }
      await db.update(
        'transactions',
        <String, Object?>{
          'title': label.title,
          'category': EgyptSmsParser.categoryForLabel(
            label,
            label.title,
            body,
            type,
            own,
          ),
        },
        where: 'id = ?',
        whereArgs: <Object?>[row['id']],
      );
      changed++;
    }
    await db.insert('app_meta', <String, Object?>{
      'key': labelsBackfillKey,
      'value':
          'changed=$changed; kept=$kept; no_sender=$noSender; '
          'at=${DateTime.now().toIso8601String()}',
    }, conflictAlgorithm: ConflictAlgorithm.replace);
    return <String, int>{
      'changed': changed,
      'kept': kept,
      'no_sender': noSender,
    };
  }

  /// جدول مفتاح/قيمة لبيانات التطبيق الصغيرة اللي مالهاش مكان في جدول
  /// الحسابات أو المعاملات. عامة عشان اختبار الترقية يشغّل نفس الخطوة على
  /// قاعدة v4 زي ما التطبيق بيعمل بالظبط.
  @visibleForTesting
  /// كتابات الحساب: كل حساب بيوصل في رسائل البنك بأكتر من شكل («6520»،
  /// «x6520»، «x520»)، وكل شكل صف. الإضافة بس: مفيش عمود بيتغيّر،
  /// و`accounts.last4` بيفضل الكتابة الأولى اللي الشاشة بتعرضها.
  static Future<void> createAccountTails(DatabaseExecutor db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS account_tails (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        account_id INTEGER NOT NULL,
        tail TEXT NOT NULL,
        created_at TEXT NOT NULL,
        UNIQUE(account_id, tail)
      )
    ''');
    await db.execute(
      'CREATE INDEX IF NOT EXISTS account_tails_account '
      'ON account_tails(account_id)',
    );
  }

  /// تعبئة الكتابات من العمود القديم: صف واحد لكل حساب موجود، مرة واحدة في
  /// الترقية. الحسابات المقفولة كمان، عشان تاريخها يفضل مقروء.
  static Future<void> backfillAccountTails(DatabaseExecutor db) async {
    await db.execute('''
      INSERT OR IGNORE INTO account_tails (account_id, tail, created_at)
      SELECT id, last4, strftime('%Y-%m-%dT%H:%M:%fZ', 'now') FROM accounts
    ''');
  }

  static Future<void> createAppMeta(DatabaseExecutor db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS app_meta (
        key TEXT PRIMARY KEY,
        value TEXT NOT NULL
      )
    ''');
  }

  /// مفتاح علامة آخر استيراد من صندوق الرسائل في جدول app_meta.
  static const String lastInboxImportKey = 'last_inbox_import_at';

  @override
  Future<DateTime?> lastInboxImportAt() async {
    final db = await database;
    final List<Map<String, Object?>> rows = await db.query(
      'app_meta',
      columns: <String>['value'],
      where: 'key = ?',
      whereArgs: <Object?>[lastInboxImportKey],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return DateTime.tryParse((rows.first['value'] ?? '').toString());
  }

  @override
  Future<void> setLastInboxImportAt(DateTime value) async {
    final db = await database;
    await db.insert('app_meta', <String, Object?>{
      'key': lastInboxImportKey,
      'value': value.toIso8601String(),
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  // ---------------------------------------------------------------------
  // قواعد التصنيف اللي التطبيق بيتعلمها من تعديلات المستخدم.

  /// جدول القواعد: مفتاح متجر واحد لكل صف، والتصنيف اللي المستخدم اختاره.
  static Future<void> createMerchantRules(DatabaseExecutor db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS merchant_rules (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        merchant_key TEXT NOT NULL UNIQUE,
        category TEXT NOT NULL,
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL
      )
    ''');
  }

  /// كل القواعد، آخر واحدة اتعدّلت الأول.
  Future<List<MerchantRule>> merchantRules() async {
    final db = await database;
    final List<Map<String, Object?>> rows = await db.query(
      'merchant_rules',
      orderBy: 'updated_at DESC, id DESC',
    );
    return <MerchantRule>[
      for (final Map<String, Object?> row in rows) MerchantRule.fromRow(row),
    ];
  }

  /// عدد القواعد — اللي بيظهر على صفها في الإعدادات.
  Future<int> merchantRuleCount() async {
    final db = await database;
    final List<Map<String, Object?>> rows = await db.rawQuery(
      'SELECT COUNT(*) AS c FROM merchant_rules',
    );
    return (rows.first['c'] as int?) ?? 0;
  }

  Future<MerchantRule?> merchantRuleFor(String key) async {
    final db = await database;
    final List<Map<String, Object?>> rows = await db.query(
      'merchant_rules',
      where: 'merchant_key = ?',
      whereArgs: <Object?>[key],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return MerchantRule.fromRow(rows.first);
  }

  /// بيتعلم قاعدة من تعديل المستخدم، وبيرجّع التصنيف اللي كان محفوظ قبلها
  /// (null يعني مفيش قاعدة كانت موجودة) عشان «تراجع» يقدر يرجّعها زي ما كانت.
  ///
  /// الاسم اللي مش صالح (فاضي) بيرجع null من غير ما يكتب حاجة: قاعدة على
  /// مفتاح فاضي كانت هتمسك كل رسالة من غير اسم.
  Future<String?> learnMerchantRule({
    required String merchant,
    required String category,
  }) async {
    final String? key = ruleKeyFor(merchant);
    if (key == null || category.trim().isEmpty) return null;
    final db = await database;
    return db.transaction<String?>((Transaction txn) async {
      final List<Map<String, Object?>> existing = await txn.query(
        'merchant_rules',
        columns: <String>['category'],
        where: 'merchant_key = ?',
        whereArgs: <Object?>[key],
        limit: 1,
      );
      final String now = DateTime.now().toIso8601String();
      if (existing.isEmpty) {
        await txn.insert('merchant_rules', <String, Object?>{
          'merchant_key': key,
          'category': category.trim(),
          'created_at': now,
          'updated_at': now,
        });
        return null;
      }
      final String previous = (existing.first['category'] ?? '').toString();
      await txn.update(
        'merchant_rules',
        <String, Object?>{'category': category.trim(), 'updated_at': now},
        where: 'merchant_key = ?',
        whereArgs: <Object?>[key],
      );
      return previous;
    });
  }

  /// بيرجّع القاعدة لحالتها قبل التعلّم: تصنيف قديم، أو مفيش قاعدة خالص.
  Future<void> restoreMerchantRule(String key, String? previousCategory) async {
    final db = await database;
    if (previousCategory == null) {
      await db.delete(
        'merchant_rules',
        where: 'merchant_key = ?',
        whereArgs: <Object?>[key],
      );
      return;
    }
    await db.update(
      'merchant_rules',
      <String, Object?>{
        'category': previousCategory,
        'updated_at': DateTime.now().toIso8601String(),
      },
      where: 'merchant_key = ?',
      whereArgs: <Object?>[key],
    );
  }

  /// مسح قاعدة. الرسايل الجديدة بترجع للتصنيف التلقائي، والصفوف القديمة
  /// بتفضل بتصنيفها زي ما هي.
  Future<void> deleteMerchantRule(String key) async {
    final db = await database;
    await db.delete(
      'merchant_rules',
      where: 'merchant_key = ?',
      whereArgs: <Object?>[key],
    );
  }

  // ---------------------------------------------------------------------
  // قايمة المراجعة: الرسايل اللي المحلّل رفضها.

  /// جدول الرسايل اللي المحلّل ما قدرش يحوّلها لمعاملة.
  ///
  /// `message_key` هو معرّف صندوق الرسائل، والـUNIQUE هو اللي بيمنع نفس
  /// الرسالة تدخل مرتين: الرسالة المرفوضة بتفضل في الصندوق (التطبيق ما
  /// بيشيلهاش)، فكل فتحة بتشوفها تاني — والصف بيتكتب مرة واحدة.
  ///
  /// `body` هو نص الرسالة زي ما وصل، ومفيش أي عملية بتعدّله: المعاملة اللي
  /// بتتعمل منه بتاخده هو نفسه في raw_sms.
  static Future<void> createReviewQueue(DatabaseExecutor db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS sms_review_queue (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        message_key TEXT NOT NULL UNIQUE,
        sender TEXT NOT NULL,
        body TEXT NOT NULL,
        received_at TEXT,
        created_at TEXT NOT NULL,
        status TEXT NOT NULL DEFAULT 'pending',
        dismiss_reason TEXT,
        resolved_at TEXT
      )
    ''');
  }

  /// بتحفظ الرسايل اللي المحلّل رفضها، وبترجّع عدد الرسايل اللي بقى ليها صف
  /// في القاعدة (اللي اتكتب دلوقتي + اللي كان ليها صف من فتحة سابقة).
  ///
  /// الفرق عن المسار القديم اللي كان بيسيب رسايل الكلمات مقصود:
  /// - الرسالة اللي قايمة الكلمات شايفاها «مش فلوس» بتتسجل هنا كمان، بحالة
  ///   `ignored`: مابنعرضهاش في قايمة المراجعة (مش معقولة يشيل ٤٦ كود تحقق
  ///   بإيده)، بس نسخة منها بتفضل موجودة. الرسالة اللي مش مقروءة ولسه ممكن
  ///   تكون فلوس بتتسجل `pending` زي الأول.
  /// - العدّاد هنا معناه «النسخة موجودة»، مش «اتضاف صف جديد». ده اللي بيخلي
  ///   إعادة المحاولة بعد فشل التأكيد تنفع: الصفوف موجودة، فالعدّاد بيساوي
  ///   العدد اللي اتبعت، والدفعة تتفك.
  ///
  /// الطابور بيعتمد على الرقم ده: ما بيفكش الدفعة غير لما كل رسالة فيها تبقى
  /// ليها نسخة، لأن ملف الانتظار هو النسخة الوحيدة.
  Future<int> quarantineRejectedMessages(List<InboxSms> messages) async {
    if (messages.isEmpty) return 0;
    final db = await database;
    return db.transaction<int>((Transaction txn) async {
      final List<KeywordEntry> keywords = await KeywordsStore(txn).entries();
      var stored = 0;
      for (final InboxSms message in messages) {
        final List<Map<String, Object?>> existing = await txn.query(
          'sms_review_queue',
          columns: <String>['id'],
          where: 'message_key = ?',
          whereArgs: <Object?>[message.id],
          limit: 1,
        );
        if (existing.isNotEmpty) {
          // ليها صف بالفعل (حتى لو المستخدم شاله): النسخة موجودة.
          stored++;
          continue;
        }
        final KeywordVerdict verdict = decideByKeywords(
          message.body,
          keywords,
          hasAmount: true,
        );
        // الإعلان بيتحفظ «ignored» زي الكلمة المانعة: نسخة موجودة، ومابتزحمش
        // قايمة المراجعة اللي بيشتغل عليها.
        final bool ignored =
            (verdict.entry != null && !verdict.isMovement) ||
            classifyPromotional(message.body) == PromoVerdict.promotional;
        await txn.insert('sms_review_queue', <String, Object?>{
          'message_key': message.id,
          'sender': message.sender,
          'body': message.body,
          'received_at': message.receivedAt,
          'created_at': DateTime.now().toIso8601String(),
          'status': ignored ? 'ignored' : 'pending',
        });
        stored++;
      }
      return stored;
    });
  }

  /// الرسايل اللي لسه محتاجة مراجعة، الأحدث الأول.
  Future<List<ReviewMessage>> pendingReviewMessages() async {
    final db = await database;
    final List<Map<String, Object?>> rows = await db.query(
      'sms_review_queue',
      where: "status = 'pending'",
      orderBy: "COALESCE(received_at, created_at) DESC, id DESC",
    );
    return <ReviewMessage>[
      for (final Map<String, Object?> row in rows) ReviewMessage.fromRow(row),
    ];
  }

  /// عدد كلمات المستخدم في القايمة (الجاهزة مش محسوبة).
  Future<int> keywordCount() async {
    final db = await database;
    final List<Map<String, Object?>> rows = await db.rawQuery(
      'SELECT COUNT(*) AS c FROM keywords',
    );
    return (rows.first['c'] as num?)?.toInt() ?? 0;
  }

  /// كلمات المستخدم: القراءة والإضافة والشيل وعدد الرسايل اللي الكلمة
  /// قبلتها. القاعدة بتحمل كلماته هو بس، والجاهزة بتيجي من `keywords.dart`.
  Future<KeywordsStore> keywordsStore() async => KeywordsStore(await database);

  /// بيسجّل رسالة شبه مكررة في قايمة المراجعة، من غير أي أثر مالي.
  ///
  /// المفتاح بيبدأ بـ`possible_duplicate|` عشان مايتصادمش مع صف رسالة
  /// حقيقية، والقيد UNIQUE بيمنع صف تاني لنفس الرسالة لو اتقرت كذا مرة.
  static Future<void> _queuePossibleDuplicate(
    DatabaseExecutor txn, {
    required String senderKey,
    required String rawSms,
    required DateTime eventTime,
    required String dedupeKey,
  }) async {
    await txn.insert('sms_review_queue', <String, Object?>{
      'message_key': 'possible_duplicate|$dedupeKey',
      'sender': senderKey,
      'body': rawSms,
      'received_at': eventTime.toIso8601String(),
      'created_at': DateTime.now().toIso8601String(),
      'status': 'possible_duplicate',
    }, conflictAlgorithm: ConflictAlgorithm.ignore);
  }

  /// الرسايل اللي شبه مكررة ومستنية قراره، الأحدث الأول.
  Future<List<ReviewMessage>> possibleDuplicateReviewMessages() async {
    final db = await database;
    final List<Map<String, Object?>> rows = await db.query(
      'sms_review_queue',
      where: "status = 'possible_duplicate'",
      orderBy: "COALESCE(received_at, created_at) DESC, id DESC",
    );
    return <ReviewMessage>[
      for (final Map<String, Object?> row in rows) ReviewMessage.fromRow(row),
    ];
  }

  /// وصف المعاملة اللي كل رسالة شبه مكررة شبه ليها: المتجر والمبلغ.
  ///
  /// بيتحسب عند الفتح من الصفوف نفسها، مش بيتخزن: الرسالة اللي جاية بعد
  /// إصلاح أو مسح للمعاملة الأصلية مالهاش وصف، وساعتها السطر مايظهرش.
  Future<Map<int, String>> possibleDuplicateLabels() async {
    final db = await database;
    final List<Map<String, Object?>> rows = await db.query(
      'sms_review_queue',
      where: "status = 'possible_duplicate'",
    );
    final Map<int, String> out = <int, String>{};
    for (final Map<String, Object?> row in rows) {
      final DateTime? at = DateTime.tryParse(
        (row['received_at'] ?? '').toString(),
      );
      // القاعدة بتحمل المبلغ بالقرش، واللي بيتعرض هنا جنيه — فالقراءة
      // بتعدّي على حدود الجنيه زي باقي الشاشات (`queryPounds`). قراءة خام
      // هنا كانت هتطبع المبلغ ١٠٠ ضعف في «ممكن تكون مكررة».
      final List<Map<String, Object?>> match = await db.queryPounds(
        'transactions',
        columns: <String>['title', 'amount', 'received_at'],
        where: at == null ? 'source_sender = ? AND raw_sms = ?' : 'source_sender = ? AND raw_sms = ? AND received_at BETWEEN ? AND ?',
        whereArgs: <Object?>[
          (row['sender'] ?? '').toString(),
          (row['body'] ?? '').toString(),
          if (at != null)
            at.subtract(const Duration(seconds: 90)).toIso8601String(),
          if (at != null) at.add(const Duration(seconds: 90)).toIso8601String(),
        ],
        orderBy: 'id DESC',
        limit: 1,
      );
      if (match.isEmpty) continue;
      final Map<String, Object?> tx = match.first;
      final String title = (tx['title'] ?? '').toString();
      final double amount = ((tx['amount'] as num?) ?? 0).toDouble();
      final DateTime? when = DateTime.tryParse(
        (tx['received_at'] ?? '').toString(),
      );
      out[row['id'] as int] =
          '$title · ${formatMoney(amount)}'
          '${when == null ? '' : ' · ${when.day}/${when.month}'}';
    }
    return out;
  }

  /// الرسايل اللي اتحفظت كنسخة ومش محتاجة شغل (حالة `ignored`)، الأحدث الأول.
  ///
  /// مش في قايمة المراجعة عن قصد: دي رسالة كلمة من كلمات «مش فلوس» بتمنعها،
  /// ووجودها هنا معناه إن ليها نسخة تفضل في التطبيق حتى بعد ما الملف المنتظر
  /// بيتفك. بتتعرض مطوية في شاشة المراجعة عشان تبقى موجودة ومش مزحومة.
  Future<List<ReviewMessage>> ignoredReviewMessages() async {
    final db = await database;
    final List<Map<String, Object?>> rows = await db.query(
      'sms_review_queue',
      where: "status = 'ignored'",
      orderBy: "COALESCE(received_at, created_at) DESC, id DESC",
    );
    return <ReviewMessage>[
      for (final Map<String, Object?> row in rows) ReviewMessage.fromRow(row),
    ];
  }

  /// عدد الرسايل اللي محتاجة مراجعة — اللي بيظهر على صف الإعدادات.
  /// عدد اللي مستني قراره: الرسايل اللي المحلّل ما قدرش يقراها **وشبه
  /// المكررة**.
  ///
  /// شبه المكررة داخلة في العدد عن قصد: الصف اللي لازم المستخدم يدوّر عليه
  /// هو صف مش هيلاقيه، وقراره (١٧ ديسمبر) كان إن الرسالة التانية ما تختفيش.
  /// البادچ هو الباب، والشاشة هي اللي بتفرّق بين القسمين.
  Future<int> pendingReviewCount() async {
    final db = await database;
    final List<Map<String, Object?>> rows = await db.rawQuery(
      "SELECT COUNT(*) AS c FROM sms_review_queue "
      "WHERE status IN ('pending', 'possible_duplicate')",
    );
    return (rows.first['c'] as int?) ?? 0;
  }

  /// بيشيل رسالة من القايمة بسبب مكتوب. الصف بيفضل موجود بحالته الجديدة،
  /// فلو نفس الرسالة اتقرت تاني من الصندوق ما بترجعش.
  Future<void> dismissReviewMessage(int id, String reason) async {
    final db = await database;
    await db.update(
      'sms_review_queue',
      <String, Object?>{
        'status': 'dismissed',
        'dismiss_reason': reason.trim().isEmpty ? 'بدون سبب' : reason.trim(),
        'resolved_at': DateTime.now().toIso8601String(),
      },
      where: "id = ? AND status IN ('pending', 'possible_duplicate')",
      whereArgs: <Object?>[id],
    );
  }

  /// بيسجّل معاملة من رسالة في القايمة، وبيعلّم الرسالة إنها اتسجلت في نفس
  /// الترانزاكشن: يا الاتنين يحصلوا يا ولا حاجة.
  ///
  /// نص الرسالة بيتكتب في `raw_sms` زي ما هو، والمعاملة بتاخد مفتاح تكرار
  /// من معرّف الرسالة نفسها، فمستحيل تتسجل مرتين لو المستخدم داس مرتين.
  Future<int> createTransactionFromReviewMessage({
    required int reviewId,
    required String title,
    required String type,
    required double amount,
    required String category,
    required DateTime date,
    int? accountId,
  }) async {
    final db = await database;
    return db.transaction<int>((Transaction txn) async {
      final List<Map<String, Object?>> rows = await txn.query(
        'sms_review_queue',
        where: 'id = ?',
        whereArgs: <Object?>[reviewId],
        limit: 1,
      );
      if (rows.isEmpty) {
        throw StateError('الرسالة مش موجودة');
      }
      final Map<String, Object?> row = rows.first;
      // شبه المكررة بتتسجل من نفس المسار: القرار واحد، والقيد على الحالة
      // بيمنع التسجيل مرتين.
      final String status = (row['status'] ?? '').toString();
      if (status != 'pending' && status != 'possible_duplicate') {
        throw StateError('الرسالة اتعالجت بالفعل');
      }
      final String messageKey = (row['message_key'] ?? '').toString();
      final String dedupeKey = 'review|$messageKey';
      final List<Map<String, Object?>> duplicate = await txn.queryPounds(
        'transactions',
        columns: <String>['id'],
        where: 'dedupe_key = ?',
        whereArgs: <Object?>[dedupeKey],
        limit: 1,
      );
      if (duplicate.isNotEmpty) {
        throw StateError('الرسالة اتسجلت بالفعل');
      }

      // وقت العملية: تاريخ المستخدم + وقت وصول الرسالة لو معروف، وإلا
      // الظهر. تاريخ لوحده كان بيخلي الصف الساعة 00:00 لكل رسالة.
      final DateTime? received = DateTime.tryParse(
        (row['received_at'] ?? '').toString(),
      );
      final DateTime eventTime = DateTime(
        date.year,
        date.month,
        date.day,
        received?.hour ?? 12,
        received?.minute ?? 0,
      );

      final int txId = await txn.insertPounds('transactions', <String, Object?>{
        'account_id': accountId,
        'title': title.trim(),
        'type': type,
        'amount': amount,
        'category': category,
        'raw_sms': (row['body'] ?? '').toString(),
        'source_sender': (row['sender'] ?? '').toString().trim().toLowerCase(),
        'received_at': eventTime.toIso8601String(),
        'dedupe_key': dedupeKey,
        'created_at': DateTime.now().toIso8601String(),
        'manual_account_choice': accountId == null ? 0 : 1,
      }, conflictAlgorithm: ConflictAlgorithm.abort);
      if (accountId != null) {
        await _shiftBalance(txn, accountId, balanceEffectOf(type, amount));
      }
      await txn.update(
        'sms_review_queue',
        <String, Object?>{
          'status': 'created',
          'resolved_at': DateTime.now().toIso8601String(),
        },
        where: 'id = ?',
        whereArgs: <Object?>[reviewId],
      );
      return txId;
    });
  }

  /// بيسجّل الرسالة على أكتر من حساب: صف معاملة لكل حساب اختاره المستخدم،
  /// وكل حساب رصيده بيتحرك زي ما هو مكتوب في الصف.
  ///
  /// ده قرار المستخدم وقت المراجعة، مش استنتاج التطبيق: الرسالة اللي بتطابق
  /// حسابين بيختار هو واحد أو الاتنين، والمبلغ بيتطبّق على كل حساب اختاره.
  /// مفتاح التكرار فيه معرّف الحساب، فصفين لنفس الرسالة مش تكرار.
  Future<List<int>> createTransactionFromReviewMessageOnAccounts({
    required int reviewId,
    required List<int> accountIds,
    required String title,
    required String type,
    required double amount,
    required String category,
    required DateTime date,
  }) async {
    final db = await database;
    return db.transaction<List<int>>((Transaction txn) async {
      final List<Map<String, Object?>> rows = await txn.query(
        'sms_review_queue',
        where: 'id = ?',
        whereArgs: <Object?>[reviewId],
        limit: 1,
      );
      if (rows.isEmpty) throw StateError('الرسالة مش موجودة');
      final Map<String, Object?> row = rows.first;
      // شبه المكررة بتتسجل من نفس المسار: القرار واحد، والقيد على الحالة
      // بيمنع التسجيل مرتين.
      final String status = (row['status'] ?? '').toString();
      if (status != 'pending' && status != 'possible_duplicate') {
        throw StateError('الرسالة اتعالجت بالفعل');
      }
      final String messageKey = (row['message_key'] ?? '').toString();
      final DateTime? received = DateTime.tryParse(
        (row['received_at'] ?? '').toString(),
      );
      final DateTime eventTime = DateTime(
        date.year,
        date.month,
        date.day,
        received?.hour ?? 12,
        received?.minute ?? 0,
      );
      final List<int> created = <int>[];
      for (final int accountId in accountIds) {
        final String dedupeKey = 'review|$messageKey|$accountId';
        final List<Map<String, Object?>> duplicate = await txn.queryPounds(
          'transactions',
          columns: <String>['id'],
          where: 'dedupe_key = ?',
          whereArgs: <Object?>[dedupeKey],
          limit: 1,
        );
        if (duplicate.isNotEmpty) continue;
        final int txId = await txn.insertPounds(
          'transactions',
          <String, Object?>{
            'account_id': accountId,
            'title': title.trim(),
            'type': type,
            'amount': amount,
            'category': category,
            'raw_sms': (row['body'] ?? '').toString(),
            'source_sender': (row['sender'] ?? '')
                .toString()
                .trim()
                .toLowerCase(),
            'received_at': eventTime.toIso8601String(),
            'dedupe_key': dedupeKey,
            'created_at': DateTime.now().toIso8601String(),
            'manual_account_choice': 1,
          },
          conflictAlgorithm: ConflictAlgorithm.abort,
        );
        await _shiftBalance(txn, accountId, balanceEffectOf(type, amount));
        created.add(txId);
      }
      if (created.isEmpty) throw StateError('الرسالة اتسجلت بالفعل');
      await txn.update(
        'sms_review_queue',
        <String, Object?>{
          'status': 'created',
          'resolved_at': DateTime.now().toIso8601String(),
        },
        where: 'id = ?',
        whereArgs: <Object?>[reviewId],
      );
      return created;
    });
  }

  // ---------------------------------------------------------------------
  // مفتاح/قيمة للتطبيق نفسه (إعدادات القفل). نفس جدول app_meta.

  @override
  Future<String?> readMeta(String key) async {
    final db = await database;
    final List<Map<String, Object?>> rows = await db.query(
      'app_meta',
      columns: <String>['value'],
      where: 'key = ?',
      whereArgs: <Object?>[key],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return rows.first['value']?.toString();
  }

  @override
  Future<void> writeMeta(String key, String value) async {
    final db = await database;
    await db.insert('app_meta', <String, Object?>{
      'key': key,
      'value': value,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  /// هل التطبيق ده اشتغل قبل كده؟ (فيه حساب أو معاملة واحدة على الأقل)
  ///
  /// شاشة «الجديد» بتسأل السؤال ده في حالة واحدة بس: مستخدم عنده بيانات من
  /// نسخة قديمة، ومفيش عنده علامة «آخر نسخة اتشافت» لأن الخاصية نفسها لسه
  /// جديدة. من غير السؤال ده، أول إصدار فيه الشاشة كان هيعدّي عليه من غير ما
  /// يشوف حاجة، والخاصية تبان مش شغالة.
  Future<bool> hasExistingUserData() async {
    final db = await database;
    final List<Map<String, Object?>> rows = await db.rawQuery(
      'SELECT (SELECT COUNT(*) FROM accounts) + '
      '(SELECT COUNT(*) FROM transactions) AS n',
    );
    if (rows.isEmpty) return false;
    final Object? value = rows.first['n'];
    final int count = value is int ? value : int.tryParse('$value') ?? 0;
    return count > 0;
  }

  /// جدول تصنيفات المستخدم. معرّف التصنيف المخصص بيبقى `custom_<id>` عشان
  /// مايتلخبطش مع أي معرّف من الافتراضيين.
  static Future<void> _createCustomCategories(DatabaseExecutor db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS custom_categories (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL UNIQUE,
        icon_code INTEGER,
        parent TEXT,
        created_at TEXT NOT NULL
      )
    ''');
  }

  /// كل التصنيفات اللي المستخدم ضافها، الأحدث الأول.
  Future<List<Map<String, dynamic>>> customCategories() async {
    final db = await database;
    return db.query('custom_categories', orderBy: 'id DESC');
  }

  /// بيضيف تصنيف باسم المستخدم. الاسم المتكرر بيرجع الصف الموجود بدل ما
  /// يرمي استثناء، فمستخدم بيضيف نفس الاسم مرتين مابيشوفش خطأ.
  Future<int> addCustomCategory(String name, {String? parent}) async {
    final db = await database;
    final String clean = name.trim();
    if (clean.isEmpty) {
      throw ArgumentError.value(name, 'name', 'اسم التصنيف ما ينفعش يبقى فاضي');
    }
    final List<Map<String, dynamic>> existing = await db.query(
      'custom_categories',
      columns: <String>['id'],
      where: 'name = ?',
      whereArgs: <Object?>[clean],
      limit: 1,
    );
    if (existing.isNotEmpty) return existing.first['id'] as int;
    return db.insert('custom_categories', <String, Object?>{
      'name': clean,
      'parent': parent,
      'created_at': DateTime.now().toIso8601String(),
    });
  }

  /// Opens a database that belongs to this instance alone. Tests use an
  /// in-memory database by default so they never read or write the user's
  /// real accounts.
  @visibleForTesting
  static Future<DatabaseService> openForTesting({String? path}) async {
    final service = DatabaseService._init();
    service._database = await _openAt(
      path ?? inMemoryDatabasePath,
      singleInstance: path != null,
    );
    return service;
  }

  /// الاختبارات اللي بتشغّل الشاشة الحقيقية بتستخدم نفس الـinstance، والـffi
  /// بيحط ملف قاعدة البيانات في مسار واحد ثابت لكل الاختبارات. فلما سويتين
  /// يشتغلوا في نفس الوقت (flutter test -j N) كل واحد فيهم بيمسح صفوف التاني
  /// وهو شغال، واللقطة بتصوّر شاشة فاضية أو أرقام حد تاني. اللي بيشغّل
  /// الشاشة بينادي الدالة دي في الأول، فكل سويت بيقعد على قاعدة في الذاكرة
  /// لوحده ومفيش ملف مشترك خالص.
  @visibleForTesting
  static Future<void> useInMemoryDatabaseForTesting() async {
    instance._database = await _openAt(
      inMemoryDatabasePath,
      singleInstance: false,
    );
    // قاعدة في الذاكرة بتبدأ نضيفة، يعني من غير علامة سؤال الاسم — والحوار
    // كان بيقعد فوق الشاشة في كل اختبار بيصوّر التطبيق. الاختبار اللي معناه
    // بالسؤال (user_name_test) بيمسح العلامة بنفسه.
    await markUserNameAsked(instance);
  }

  @visibleForTesting
  Future<void> createAccount({
    required String bankName,
    required String accountType,
    required String last4,
    required double initialBalance,
  }) => addAccount(
    bankName: bankName,
    accountType: accountType,
    last4: last4,
    initialBalance: initialBalance,
  );

  @visibleForTesting
  Future<void> closeForTesting() async {
    await _database?.close();
    _database = null;
  }

  /// بتقفل اتصال السنجلتون وتسيبه يتفتح من جديد — بتستخدمها الاختبارات عشان
  /// تحاكي أول تشغيل على جهاز نضيف. الاتصال بقى per-instance عشان الاختبار
  /// يفتح قاعدة معزولة، فالثابت ده بيقفل النسخة اللي التطبيق شغال عليها.
  @visibleForTesting
  static Future<void> closeSingletonForTesting() async {
    await instance.closeForTesting();
  }

  @visibleForTesting
  static Future<void> migrateV1ToV2(DatabaseExecutor db) async {
    await db.execute('ALTER TABLE accounts RENAME TO accounts_v1');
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
      INSERT INTO accounts (id, bank_name, account_type, last4, balance)
      SELECT id, bank_name, account_type, last4, balance FROM accounts_v1
    ''');
    await db.execute('DROP TABLE accounts_v1');

    // Rebuild transactions: raw message text alone is not a safe global key.
    await db.execute('ALTER TABLE transactions RENAME TO transactions_v1');
    await db.execute('''
      CREATE TABLE transactions (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        account_id INTEGER,
        title TEXT NOT NULL,
        type TEXT NOT NULL,
        amount REAL NOT NULL,
        category TEXT NOT NULL,
        raw_sms TEXT NOT NULL,
        source_sender TEXT,
        received_at TEXT,
        dedupe_key TEXT UNIQUE,
        created_at TEXT NOT NULL
      )
    ''');
    await db.execute('''
      INSERT INTO transactions
        (id, account_id, title, type, amount, category, raw_sms, received_at, created_at)
      SELECT id, account_id, title, type, amount, category, raw_sms, created_at, created_at
      FROM transactions_v1
    ''');
    await db.execute('DROP TABLE transactions_v1');
  }

  Future<void> addAccount({
    required String bankName,
    required String accountType,
    required String last4,
    required double initialBalance,
    String? walletNumber,
    double? creditLimit,
    List<String>? tails,
  }) async {
    final db = await database;
    final normalizedLast4 = trailingLast4(last4);
    // أول كتابة هي اللي بتتحفظ في العمود القديم، والباقي في جدول الكتابات.
    final List<String> writings = <String>[
      normalizedLast4,
      if (tails != null) ...tails,
    ];
    final existing = await db.queryPounds(
      'accounts',
      columns: ['id'],
      where: 'bank_name = ? AND account_type = ? AND last4 = ?',
      whereArgs: [bankName.trim(), accountType, normalizedLast4],
      limit: 1,
    );
    if (existing.isNotEmpty) {
      final int id = existing.first['id'] as int;
      await db.updatePounds(
        'accounts',
        <String, Object?>{
          'balance': initialBalance,
          // الحد الائتماني بيتكتب بس لما يتبعت: تعديل رصيد كارت من غير
          // حد ما بيمسحش الحد اللي اتسجل قبل كده.
          if (creditLimit != null) 'credit_limit': creditLimit,
        },
        where: 'id = ?',
        whereArgs: [id],
      );
      // الكتابات بتتضاف على اللي موجود، مش بتستبدله: الحساب اللي ليه كتابة
      // قديمة مابيخسرهاش لما يتكتب من الشاشة تاني.
      final List<Map<String, Object?>> current = await db.query(
        'account_tails',
        columns: <String>['tail'],
        where: 'account_id = ?',
        whereArgs: <Object?>[id],
      );
      await saveAccountTails(db, id, <String>[
        for (final Map<String, Object?> row in current) '${row['tail']}',
        ...writings,
      ]);
    } else {
      final int id = await db.insertPounds('accounts', {
        'bank_name': bankName.trim(),
        'account_type': accountType,
        'last4': normalizedLast4,
        'balance': initialBalance,
        'wallet_number': walletNumber,
        'credit_limit': creditLimit,
      });
      await saveAccountTails(db, id, writings);
    }
  }

  /// كتابات الحساب المحفوظة، والأساسية (اللي في `accounts.last4`) أول واحدة.
  Future<List<String>> accountWritings(int accountId) async {
    final db = await database;
    final List<Map<String, Object?>> rows = await db.query(
      'account_tails',
      columns: <String>['tail'],
      where: 'account_id = ?',
      whereArgs: <Object?>[accountId],
      orderBy: 'id',
    );
    final List<Map<String, Object?>> account = await db.queryPounds(
      'accounts',
      columns: <String>['last4'],
      where: 'id = ?',
      whereArgs: <Object?>[accountId],
      limit: 1,
    );
    final String primary = account.isEmpty
        ? ''
        : normalizeAccountTail('${account.first['last4']}');
    final List<String> out = <String>[
      if (primary.isNotEmpty) primary,
      for (final Map<String, Object?> row in rows)
        if (normalizeAccountTail('${row['tail']}') != primary)
          normalizeAccountTail('${row['tail']}'),
    ];
    return out;
  }

  /// عدد الرسايل المحفوظة اللي الكتابة دي كانت مطابقة ليها على الحساب.
  ///
  /// بيتقال للمستخدم قبل ما يشيل كتابة: الرسايل دي مابتتشالش، بس هو لازم
  /// يعرف إن الكتابة كانت شغّالة.
  Future<int> messagesMatchedByWriting(int accountId, String writing) async {
    final String value = normalizeAccountTail(writing);
    if (value.isEmpty) return 0;
    final db = await database;
    final List<Map<String, Object?>> rows = await db.rawQuery(
      'SELECT COUNT(*) AS n FROM transactions '
      'WHERE account_id = ? AND account_tail IS NOT NULL',
      <Object?>[accountId],
    );
    final int linked = (rows.first['n'] as num?)?.toInt() ?? 0;
    if (linked == 0) return 0;
    final List<Map<String, Object?>> matched = await db.rawQuery(
      'SELECT account_tail FROM transactions '
      'WHERE account_id = ? AND account_tail IS NOT NULL',
      <Object?>[accountId],
    );
    var count = 0;
    for (final Map<String, Object?> row in matched) {
      if (normalizeAccountTail('${row['account_tail']}') == value) count++;
    }
    return count;
  }

  /// بيحفظ كتابات الحساب من شاشة التعديل.
  ///
  /// أول كتابة بتفضل `accounts.last4` زي ما هي — الشاشات القديمة والمطابقة
  /// بتقرا منها. مفيش صف معاملة بيتغيّر: الكتابة اللي اتشالت بتسيب رسايلها
  /// مربوطة بالحساب زي ما هي.
  Future<void> saveAccountWritings(int accountId, List<String> writings) async {
    final db = await database;
    final List<Map<String, Object?>> account = await db.queryPounds(
      'accounts',
      columns: <String>['last4'],
      where: 'id = ?',
      whereArgs: <Object?>[accountId],
      limit: 1,
    );
    if (account.isEmpty) return;
    final String primary = normalizeAccountTail('${account.first['last4']}');
    final List<String> ordered = <String>[
      if (primary.isNotEmpty) primary,
      for (final String raw in writings)
        if (normalizeAccountTail(raw) != primary) raw,
    ];
    await saveAccountTails(db, accountId, ordered);
  }

  /// الحد الائتماني لكارت. null = مفيش حد مسجّل، وده اللي بيخلّي الصف يطلب
  /// من المستخدم يحدده.
  Future<void> saveAccountCreditLimit(int accountId, double? limit) async {
    final db = await database;
    // كارت جاي من 1.7.1 ورصيده لسه «حد متاح»: أول ما الحد يتسجل، المديونية =
    // الحد − المتاح، والعلامة بتتشال. من غير كده الرقم كان هيتقرا بالمعنى
    // الجديد وهو مكتوب بالقديم.
    final List<Map<String, Object?>> rows = await db.queryPounds(
      'accounts',
      columns: <String>['balance', 'legacy_available'],
      where: 'id = ?',
      whereArgs: <Object?>[accountId],
      limit: 1,
    );
    final Map<String, Object?>? row = rows.isEmpty ? null : rows.first;
    final bool legacy = ((row?['legacy_available'] as num?)?.toInt() ?? 0) == 1;
    final Map<String, Object?> values = <String, Object?>{
      'credit_limit': limit,
    };
    if (limit != null && limit > 0 && legacy) {
      final double stored = (row?['balance'] as num?)?.toDouble() ?? 0;
      values['balance'] = poundsFromPiastres(
        piastresFromPounds(limit) - piastresFromPounds(stored),
      );
      values['legacy_available'] = 0;
    }
    await db.updatePounds(
      'accounts',
      values,
      where: 'id = ?',
      whereArgs: <Object?>[accountId],
    );
  }

  /// تعديل رصيد/اسم حساب من غير ما نلمس أرقامه.
  /// رقم المحفظة الكامل. فاضي معناه «مفيش رقم» (NULL)، مش صفر ولا نص فاضي
  /// بيتخزن: المطابقة بتقرا العمود ده مباشرة.
  Future<void> saveAccountWalletNumber(
    int accountId,
    String? walletNumber,
  ) async {
    final db = await database;
    final String trimmed = (walletNumber ?? '').trim();
    await db.updatePounds(
      'accounts',
      <String, Object?>{'wallet_number': trimmed.isEmpty ? null : trimmed},
      where: 'id = ?',
      whereArgs: <Object?>[accountId],
    );
  }

  Future<void> updateAccountDetails({
    required int accountId,
    required String bankName,
    required double balance,
  }) async {
    final db = await database;
    await db.updatePounds(
      'accounts',
      {'bank_name': bankName.trim(), 'balance': balance},
      where: 'id = ?',
      whereArgs: [accountId],
    );
  }

  /// تغيير أرقام تعريف الحساب: بيقفل القديم (بمعاملاته التاريخية زي ما هي) ويفتح
  /// حساب جديد بنفس الرصيد. بيرجّع id الحساب الجديد.
  Future<int> replaceAccountWithNewIdentity({
    required int accountId,
    required String bankName,
    required String accountType,
    required String last4,
    required double balance,
    double? creditLimit,
    String? walletNumber,
  }) async {
    final db = await database;
    return db.transaction<int>((txn) async {
      final String newTail = trailingLast4(last4);
      final List<Map<String, Object?>> previous = await txn.query(
        'account_tails',
        columns: <String>['tail'],
        where: 'account_id = ?',
        whereArgs: <Object?>[accountId],
      );
      final Map<String, Object?> oldRow = (await txn.queryPounds(
        'accounts',
        columns: <String>['last4', 'legacy_available'],
        where: 'id = ?',
        whereArgs: <Object?>[accountId],
        limit: 1,
      )).first;
      final String oldTail = normalizeLast4('${oldRow['last4']}');
      // كارت جاي من 1.7.1 لسه رصيده «حد متاح»: الهوية الجديدة بتاخد نفس
      // المعنى. لو الحد بقى معروف في نفس الشاشة، بيتحول لمديونية هنا زي
      // ما `saveAccountCreditLimit` بيعمل.
      final bool legacy =
          ((oldRow['legacy_available'] as num?)?.toInt() ?? 0) == 1;
      final bool converts = legacy && creditLimit != null && creditLimit > 0;
      final double newBalance = converts
          ? poundsFromPiastres(
              piastresFromPounds(creditLimit) - piastresFromPounds(balance),
            )
          : balance;
      await txn.updatePounds(
        'accounts',
        {'closed_at': DateTime.now().toIso8601String()},
        where: 'id = ? AND closed_at IS NULL',
        whereArgs: [accountId],
      );
      final int newId = await txn.insertPounds('accounts', {
        'bank_name': bankName.trim(),
        'account_type': accountType,
        'last4': newTail,
        'balance': newBalance,
        // الحد الائتماني بيمشي مع الهوية الجديدة، وإلا كان ضاع مع تغيير رقم.
        'credit_limit': creditLimit,
        'legacy_available': (legacy && !converts) ? 1 : 0,
        // ورقم المحفظة كمان: هو هوية المطابقة بتاعتها.
        'wallet_number': walletNumber,
      });
      // الكتابات بتنتقل مع الحساب: القديمة اللي كانت عليه (ماعدا الرقم اللي
      // اتغيّر) + الرقم الجديد. غير كده شغله في الشاشة كان بيضيع في صمت.
      await saveAccountTails(txn, newId, <String>[
        newTail,
        for (final Map<String, Object?> row in previous)
          if (normalizeLast4('${row['tail']}') != oldTail) '${row['tail']}',
      ]);
      return newId;
    });
  }

  /// عدد المعاملات المرتبطة بحساب — بتتعرض في تأكيد الحذف قبل ما المستخدم
  /// يوافق، عشان يعرف حجم اللي بيروح.
  Future<int> countTransactionsForAccount(int accountId) async {
    final db = await database;
    final rows = await db.rawQuery(
      'SELECT COUNT(*) AS c FROM transactions WHERE account_id = ?',
      [accountId],
    );
    return (rows.first['c'] as int?) ?? 0;
  }

  /// بتحذف الحساب **بس**. رسايله المحفوظة (معاملاته) مابتتمسحش: بتفصل عنه
  /// وبتبقى «من غير حساب»، وبتفضل داخلة في مجاميع الصرف والدخل زي ما هي.
  ///
  /// ده قرار المستخدم: الرسالة مش ملك الحساب، وضياعها مع الحساب كان بيخلي
  /// حساب جديد بنفس البنك والرقم مايلاقيش حاجة يزامنها. الرسايل بتفضل، وأي
  /// حساب جديد يطابقها بيلاقيها في أول مزامنة.
  ///
  /// العلامتين اللي بيمنعوا المزامنة من إنها تعرض الصف تاني بيتشالوا كمان:
  /// الصف مابقاش على حساب، والاختيار القديم كان لحساب مش موجود، وكان هيخلّي
  /// المزامنة تسيبه للأبد وتسكت.
  ///
  /// وبترجّع عدد المعاملات اللي اتفصلت عن الحساب.
  Future<int> deleteAccountCascade(int accountId) async {
    final db = await database;
    return db.transaction<int>((txn) async {
      final rows = await txn.rawQuery(
        'SELECT COUNT(*) AS c FROM transactions WHERE account_id = ?',
        [accountId],
      );
      final count = (rows.first['c'] as int?) ?? 0;
      await txn.updatePounds(
        'transactions',
        <String, Object?>{
          'account_id': null,
          'manual_account_choice': 0,
          'sync_balance_excluded': 0,
        },
        where: 'account_id = ?',
        whereArgs: <Object?>[accountId],
      );
      await txn.delete('accounts', where: 'id = ?', whereArgs: [accountId]);
      return count;
    });
  }

  /// Imports one SMS. True when it was stored as a new transaction.
  Future<bool> processIncomingSms(
    String sender,
    String rawSms, {
    DateTime? receivedAt,
    bool isHistoricalImport = false,
  }) async {
    final InboxImportOutcome outcome = await importSms(
      sender,
      rawSms,
      receivedAt: receivedAt,
      isHistoricalImport: isHistoricalImport,
    );
    return outcome == InboxImportOutcome.saved;
  }

  /// Conservative identity rules shared by import and account sync.
  /// الحساب اللي الرسالة بتروح له. لو أكتر من حساب طابق، بيرجع null:
  /// الرسالة الغامضة مابتتربطش لوحدها: الحركة بتتسجل من غير حساب
  /// (account_id فاضي) وبتظهر في «معاملات من غير حساب» لحد ما المستخدم يحدد
  /// الحساب. قايمة المراجعة مش مكانها — دي للرسايل اللي المحلّل رفضها بس
  /// (`quarantineRejectedMessages`).
  static Map<String, Object?>? _resolveSmsAccount(
    String sender,
    ParsedSmsResult parsed,
    Iterable<Map<String, Object?>> accounts,
  ) {
    final List<Map<String, Object?>> matches = _matchingAccounts(
      sender,
      parsed,
      accounts,
    );
    return matches.length == 1 ? matches.single : null;
  }

  /// كل الحسابات اللي الرسالة دي بتطابقها. واحد معناها ربط، واتنين أو أكتر
  /// معناها غموض: الحركة بتتسجل من غير حساب وبتظهر في «معاملات من غير حساب»،
  /// مش في قايمة المراجعة.
  static List<Map<String, Object?>> _matchingAccounts(
    String sender,
    ParsedSmsResult parsed,
    Iterable<Map<String, Object?>> accounts,
  ) {
    final open = accounts.where((account) => account['closed_at'] == null);
    // الشبكات المعروفة مش بنوك: لو الرسالة طبعت ذيل، هو اللي بيحدد الحساب.
    // غير كده، مسار البنك/المحفظة يفضل بنفس الترتيب والقواعد.
    final String? printedTail = parsed.last4Digits;
    if (printedTail != null && isTailLinkingNetworkSender(sender)) {
      return _accountsMatchingTail(open, printedTail).toList();
    }
    // هوية المرسل من نفس السجل اللي البادچ بيتحسب منه. الجدول واحد، فمستحيل
    // الصف يعرض «NBE» والقاعدة ترفض الربط لأنه مش عارف إن المرسل هو نفسه.
    final BankEntry? senderBank = bankEntryFor(sender);
    bool sameBank(Map<String, Object?> account) {
      final BankEntry? accountBank = bankEntryFor(
        '${account['bank_name'] ?? ''}',
      );
      if (senderBank != null && accountBank != null) {
        return senderBank.number == accountBank.number;
      }
      // واحد من الاتنين مش على السجل: المقارنة الحرفية بس، مفيش تخمين.
      final String bank = (account['bank_name'] ?? '')
          .toString()
          .trim()
          .toLowerCase();
      final String senderKey = sender.trim().toLowerCase();
      return bank.isNotEmpty && bank == senderKey;
    }

    // محفظة ليها رقم مسجّل: الرقم الكامل هو الهوية، ومابيتطابقش بآخر أربع.
    // آخر أربع أرقام مش هوية — محفظتين مختلفتين ممكن يتقفلوا على نفس الأربع.
    final Set<String> messageNumbers = walletNumberKeysIn(
      '${parsed.normalizedRawSms}',
    ).where(isEgyptianMobileKey).toSet();
    if (messageNumbers.isNotEmpty) {
      final List<Map<String, Object?>> byNumber = open
          .where((a) {
            if (a['account_type'] != 'wallet') return false;
            final String key = walletNumberKey('${a['wallet_number'] ?? ''}');
            return key.length >= 8 && messageNumbers.contains(key);
          })
          .where(sameBank)
          .toList();
      // الرقم الكامل بيغلب أي ذيل، حتى لو حسابين بنفس آخر أربع.
      if (byNumber.isNotEmpty) return byNumber;
      // الرقم اللي في الرسالة مش بتاع أي حساب: مابنقفلش الرسالة عليه،
      // وبنكمّل بالذيل والبنك زي الأول. رسايل المحافظ بتحمل رقم الطرف التاني
      // (اللي حوّل أو اللي اتحوّل له) بشكل عادي، والرقم ده مش هوية حسابنا.
    }

    if (printedTail != null) {
      return _accountsMatchingTail(open, printedTail).where(sameBank).toList();
    }
    // محفظة: المرسل محفظة على السجل، والحساب اللي عليها محفظة من نفس المحفظة.
    if (senderBank != null && senderBank.number >= 101) {
      final wallets = open.where((a) {
        if (a['account_type'] != 'wallet') return false;
        final BankEntry? accountBank = bankEntryFor('${a['bank_name'] ?? ''}');
        return accountBank != null && accountBank.number == senderBank.number;
      }).toList();
      if (wallets.isEmpty) return const <Map<String, Object?>>[];
      // رقم المحفظة المسجل على الحساب هو رقمه هو. لو الرسالة ذكرته، دي أقوى
      // إشارة وبترجّح حساب واحد حتى لو فيه أكتر من محفظة لنفس المحفظة.
      // و`counterparty` في تحويل المحفظة هو رقم **الطرف التاني** مش رقمه،
      // فمقارنته برقم الحساب كانت هتخلّي التحويل الصحيح ما يتربطش. عشان كده
      // بنقارن الرقم بنص الرسالة كلها.
      final String digits = digitsOnly(
        '${parsed.counterparty ?? ''} ${parsed.normalizedRawSms}',
      );
      final matches = wallets.where((a) {
        final String stored = normalizeWalletNumber(
          '${a['wallet_number'] ?? ''}',
        );
        return stored.length >= 9 && digits.contains(stored);
      }).toList();
      if (matches.length == 1) return matches;
      return wallets;
    }
    return const <Map<String, Object?>>[];
  }

  /// كل حساب بيتحسب مرة، حتى لو أكتر من كتابة من كتاباته طابقت.
  static Iterable<Map<String, Object?>> _accountsMatchingTail(
    Iterable<Map<String, Object?>> accounts,
    String printedTail,
  ) {
    final String tail = normalizeAccountTail(printedTail);
    return accounts.where((account) {
      final List<String> tails = account['tails'] is List
          ? (account['tails']! as List).map((Object? t) => '$t').toList()
          : <String>[normalizeLast4('${account['last4'] ?? ''}')];
      return tails.any((stored) => tailMatchesVariant(stored, tail));
    });
  }

  /// اسم البنك اللي بيتقال في شاشة المزامنة لمُرسل مش لاقي حساب.
  ///
  /// من سجل البنك المركزي نفسه اللي البادچ واللوجو بيقروا منه، فالمستخدم
  /// بيقرا نفس الاسم اللي شايفه في القايمة. المُرسل اللي مش على السجل بيتكتب
  /// زي ما هو بدل ما نخترعله اسم بنك.
  static String _syncBankLabel(String sender) {
    final BankEntry? entry = bankEntryFor(sender);
    if (entry == null) return sender.trim().toUpperCase();
    final String name = bankDisplayName(entry.nameAr);
    final String code = entry.codes.isEmpty ? '' : entry.codes.first;
    if (code.isEmpty || name.contains(code)) return name;
    return '$name ($code)';
  }

  /// كل الحسابات اللي الرسالة بتطابقها، للاختبارات ولقايمة المراجعة.
  static Future<List<Map<String, Object?>>> matchingAccountsForSms(
    String sender,
    String rawSms,
  ) async {
    final ParsedSmsResult? parsed = EgyptSmsParser.parse(sender, rawSms);
    if (parsed == null) return const <Map<String, Object?>>[];
    final DatabaseExecutor db = await instance.database;
    return _matchingAccounts(sender, parsed, await accountsWithTails(db));
  }

  /// المطابقة زي ما الاستيراد بيعملها بالظبط، من غير كتابة: للاختبارات.
  @visibleForTesting
  static Future<Map<String, Object?>?> matchAccountForSms(
    String sender,
    String rawSms,
  ) async {
    final ParsedSmsResult? parsed = EgyptSmsParser.parse(sender, rawSms);
    if (parsed == null) return null;
    final DatabaseExecutor db = await instance.database;
    return _resolveSmsAccount(sender, parsed, await accountsWithTails(db));
  }

  /// Imports one SMS and says what happened to it.
  ///
  /// The queue has to tell a duplicate from a record it could not read: a
  /// duplicate is safe to acknowledge, a rejected record is not.
  @override
  Future<InboxImportOutcome> importSms(
    String sender,
    String rawSms, {
    DateTime? receivedAt,
    bool? isHistoricalImport,
  }) {
    // كل رسالة بتتحفظ من خلال طابور الكتابة: استيرادان في نفس اللحظة
    // بيتنفذوا واحد ورا التاني بدل ما يتخانقوا على القاعدة.
    return serializedWrite(
      () => _storeSms(
        sender,
        rawSms,
        receivedAt: receivedAt,
        isHistoricalImport: isHistoricalImport,
      ),
    );
  }

  Future<bool> simulateSms(String sender, String body) async {
    if (!kShowTestMenu) throw StateError('SMS simulation is disabled');
    return await _storeSms(sender, body, simulator: true) ==
        InboxImportOutcome.saved;
  }

  /// بيسجّل شحن المحفظة كحركة واحدة بين حسابين، أو بيرجّع null لو الحسابين
  /// مش موجودين (وساعتها الرسالة بتكمل على المسار العادي: مصروف على الكارت).
  ///
  /// الصفين نوعهم `transfer`: مش دخل ومش مصروف، والتحليلات بتستثنيهم.
  static Future<InboxImportOutcome?> _bookWalletTopUp(
    Transaction txn, {
    required String sender,
    required ParsedSmsResult parsed,
    required WalletTopUp topUp,
    required DateTime eventTime,
    required DateTime arrivalTime,
    required String senderKey,
    required String dedupeKey,
    required bool historical,
  }) async {
    final List<Map<String, Object?>> accounts = await accountsWithTails(txn);
    final List<Map<String, Object?>> open = accounts
        .where((Map<String, Object?> a) => a['closed_at'] == null)
        .toList();

    // المحفظة: حساب محفظة من نفس المحفظة اللي بعتت الرسالة.
    final BankEntry? senderBank = bankEntryFor(sender);
    final List<Map<String, Object?>> wallets = open.where((
      Map<String, Object?> a,
    ) {
      if (a['account_type'] != 'wallet') return false;
      final BankEntry? accountBank = bankEntryFor('${a['bank_name'] ?? ''}');
      return senderBank != null &&
          accountBank != null &&
          accountBank.number == senderBank.number;
    }).toList();

    // المصدر: الحساب اللي آخر أرقامه زي ما الرسالة كتبت.
    final String tail = normalizeAccountTail(topUp.sourceTail);
    final List<Map<String, Object?>> sources = open.where((
      Map<String, Object?> a,
    ) {
      final List<String> tails = a['tails'] is List
          ? (a['tails']! as List).map((Object? t) => '$t').toList()
          : <String>[normalizeLast4('${a['last4'] ?? ''}')];
      for (final String stored in tails) {
        if (tailMatchesVariant(stored, tail)) return true;
      }
      return false;
    }).toList();

    if (wallets.length != 1 || sources.length != 1) return null;
    final Map<String, Object?> wallet = wallets.single;
    final Map<String, Object?> source = sources.single;
    if (wallet['id'] == source['id']) return null;

    final String now = arrivalTime.toIso8601String();
    final Map<String, Object?> row = <String, Object?>{
      'title': parsed.merchant,
      'type': 'transfer',
      'amount': parsed.amount,
      'category': 'تحويلات',
      'raw_sms': parsed.normalizedRawSms,
      'account_tail': parsed.last4Digits,
      'source_sender': senderKey,
      'received_at': eventTime.toIso8601String(),
      'created_at': now,
    };
    await txn.insertPounds('transactions', <String, Object?>{
      ...row,
      'account_id': source['id'],
      'dedupe_key': dedupeKey,
    }, conflictAlgorithm: ConflictAlgorithm.abort);
    await txn.insertPounds('transactions', <String, Object?>{
      ...row,
      'account_id': wallet['id'],
      // المفتاح التاني بيقفل التكرار برضه: الرسالة الواحدة ما بتتسجلش مرتين.
      'dedupe_key': '$dedupeKey|wallet',
    }, conflictAlgorithm: ConflictAlgorithm.abort);

    if (!historical) {
      final int amount = piastresFromPounds(parsed.amount);
      await shiftBalancePiastres(txn, source['id'] as int, -amount);
      await shiftBalancePiastres(txn, wallet['id'] as int, amount);
    }
    return InboxImportOutcome.saved;
  }

  /// الحساب اللي كلمة المستخدم بتشاور عليه، بشرط إنه موجود ومفتوح.
  ///
  /// الكلمة ما بتنشئش حساب: الحساب اللي اتشال أو ما كانش موجود بيرجع null،
  /// والحركة بتفضل من غير حساب وبتظهر في «معاملات من غير حساب».
  static Future<Map<String, Object?>?> _openAccountById(
    DatabaseExecutor db,
    int id,
  ) async {
    final List<Map<String, Object?>> rows = await db.queryPounds(
      'accounts',
      where: 'id = ? AND closed_at IS NULL',
      whereArgs: <Object?>[id],
      limit: 1,
    );
    return rows.isEmpty ? null : rows.first;
  }

  Future<InboxImportOutcome> _storeSms(
    String sender,
    String rawSms, {
    DateTime? receivedAt,
    bool? isHistoricalImport,
    bool simulator = false,
  }) async {
    final bool historical = isHistoricalImport ?? false;
    final db = await database;
    return db.transaction((txn) async {
      // الإعلان بيتقفل قبل أي حاجة: النص اللي فيه نسبة أو «بحد أقصى» أو كلمة
      // عرض هو عرض، حتى لو فيه رقم جنبه عملة. «خصم» لوحدها مش علامة عرض.
      if (classifyPromotional(rawSms) == PromoVerdict.promotional) {
        return InboxImportOutcome.rejected;
      }
      // وبعد كده قايمة الكلمات بتحكم. الرسالة اللي فيها كلمة «مش فلوس» ما
      // بتوصلش للمحلّل أصلاً: مفيش معاملة، ومفيش صف في المراجعة، ومفيش رصيد
      // بيتحرك. ده اللي بيمنع إشعار رصيد إنه ينزل الرصيد بـ٥٤ ألف.
      final List<KeywordEntry> keywords = await KeywordsStore(txn).entries();
      final KeywordVerdict keyword = decideByKeywords(
        rawSms,
        keywords,
        hasAmount: true,
      );
      if (keyword.entry != null && !keyword.isMovement) {
        return InboxImportOutcome.rejected;
      }

      final parsed = EgyptSmsParser.parse(sender, rawSms);
      if (parsed == null) return InboxImportOutcome.rejected;

      // كلمة المستخدم بتقرر المعنى (مصروف ولا دخل)، إلا لو الرسالة تحويل بين
      // حساباته: التحويل الداخلي أقوى من أي كلمة، لأنه مش مصروف ولا دخل.
      final KeywordEntry? deciding = keyword.entry;
      String type = parsed.type;
      if (deciding != null &&
          !deciding.builtIn &&
          (keyword.meaning == KeywordMeaning.income ||
              keyword.meaning == KeywordMeaning.expense) &&
          !isOwnAccountTransferText(parsed.normalizedRawSms)) {
        type = keyword.meaning == KeywordMeaning.income ? 'credit' : 'debit';
      }
      // قاعدة المتجر بتغلب تصنيف المحلّل. الصف بيحمل مفتاح القاعدة عشان
      // الورقة تقدر تقول التصنيف جه منين.
      final String? ruleKey = ruleKeyFor(parsed.merchant);
      String category = parsed.category;
      String? appliedRule;
      if (ruleKey != null) {
        final List<Map<String, Object?>> rule = await txn.query(
          'merchant_rules',
          columns: <String>['category'],
          where: 'merchant_key = ?',
          whereArgs: <Object?>[ruleKey],
          limit: 1,
        );
        final String ruleCategory = rule.isEmpty
            ? ''
            : (rule.first['category'] ?? '').toString();
        if (ruleCategory.isNotEmpty) {
          category = ruleCategory;
          appliedRule = ruleKey;
        }
      }
      // receivedAt is the SMS event timestamp supplied by Android/inbox.
      // created_at records when this app actually imported the message.
      final arrivalTime = DateTime.now();
      // وقت وصول الرسالة من النظام هو الأصل. لما الصندوق ما يدّيش وقت،
      // بنستخدم الوقت اللي الرسالة نفسها كتبته بدل «دلوقتي» اللي بيحط
      // الرسالة القديمة في أول القايمة.
      final eventTime = receivedAt ?? parsed.eventAt ?? arrivalTime;
      final senderKey = sender.trim().toLowerCase();
      final namespace = simulator ? 'simulator|' : '';
      final dedupeKey =
          '$namespace$senderKey|${parsed.normalizedRawSms}|'
          '${eventTime.millisecondsSinceEpoch ~/ 60000}';
      final windowStart = eventTime
          .subtract(const Duration(seconds: 90))
          .toIso8601String();
      final windowEnd = eventTime
          .add(const Duration(seconds: 90))
          .toIso8601String();
      final sourceFilter = simulator ? 'IN' : 'NOT IN';
      // نفس السجل بالظبط (نفس المفتاح): إعادة قراءة، مش حركة تانية. مفيش
      // صف مراجعة هنا، وإلا كل إعادة محاولة لدفعة كانت هتزوّد القايمة.
      final sameRecord = await txn.query(
        'transactions',
        columns: ['id'],
        where: 'dedupe_key = ?',
        whereArgs: [dedupeKey],
        limit: 1,
      );
      if (sameRecord.isNotEmpty) return InboxImportOutcome.duplicate;
      // شبه مكررة: نفس المرسل والنص جوّه ±٩٠ ثانية بس مش نفس الدقيقة.
      // دي الحالة اللي بيقررها المستخدم: ممكن تكون حركة تانية، وممكن تكون
      // إشعار مكرر.
      final existing = await txn.queryPounds(
        'transactions',
        columns: ['id'],
        where:
            '(source_sender = ? AND raw_sms = ? AND received_at BETWEEN ? AND ? '
            'AND id $sourceFilter (SELECT transaction_id FROM simulator_transactions))',
        whereArgs: [senderKey, parsed.normalizedRawSms, windowStart, windowEnd],
        limit: 1,
      );
      if (existing.isNotEmpty) {
        // مكررة محتملة: بتتحفظ وتتعرض للمستخدم بدل ما تتشال في صمت. مش
        // معاملة، فمش داخلة في أي مجموع ولا رصيد لحد ما يقرر — قراره هو
        // (١٧ ديسمبر): اتنين قهوة بنفس السعر حركتين، والإشعار المتكرر واحد.
        if (!simulator) {
          await _queuePossibleDuplicate(
            txn,
            senderKey: senderKey,
            rawSms: parsed.normalizedRawSms,
            eventTime: eventTime,
            dedupeKey: dedupeKey,
          );
        }
        return InboxImportOutcome.duplicate;
      }
      if (!simulator) {
        // Legacy rows have no sender identity. Only suppress a matching body
        // when its preserved creation time is near this SMS.
        final legacy = await txn.queryPounds(
          'transactions',
          columns: ['id'],
          where: 'raw_sms = ? AND source_sender IS NULL AND created_at BETWEEN ? AND ?',
          whereArgs: [parsed.normalizedRawSms, windowStart, windowEnd],
          limit: 1,
        );
        if (legacy.isNotEmpty) {
          await _queuePossibleDuplicate(
            txn,
            senderKey: senderKey,
            rawSms: parsed.normalizedRawSms,
            eventTime: eventTime,
            dedupeKey: dedupeKey,
          );
          return InboxImportOutcome.duplicate;
        }
      }

      // شحن المحفظة: لو المحفظة والحساب اللي خرجت منه الفلوس الاتنين عند
      // المستخدم، دي حركة واحدة بين حسابين — ناقص من المصدر وزايد في المحفظة،
      // ومش مصروف. ولو المحفظة مش متسجلة، الرسالة بتكمل زي ما هي: مصروف على
      // الكارت، وده قراره هو (١٥ ديسمبر).
      final WalletTopUp? topUp = parseWalletTopUp(parsed.normalizedRawSms);
      if (topUp != null) {
        final InboxImportOutcome? booked = await _bookWalletTopUp(
          txn,
          sender: sender,
          parsed: parsed,
          topUp: topUp,
          eventTime: eventTime,
          arrivalTime: arrivalTime,
          senderKey: senderKey,
          dedupeKey: dedupeKey,
          historical: historical,
        );
        if (booked != null) return booked;
      }

      // المطابقة بالبنك وآخر الأرقام أقوى من الكلمة: لو الرسالة بتطابق حساب
      // واحد، الكلمة ما تغيّرش الحساب. الكلمة بتحكم بس لما المطابقة ما تلاقيش
      // حاجة، ووقتها بتشاور على حساب موجود ومفتوح — الكلمة ما بتنشئش حساب،
      // والحساب المش موجود بيخلي الحركة من غير حساب، فبتظهر في «معاملات من
      // غير حساب».
      Map<String, Object?>? matchedAccount = _resolveSmsAccount(
        sender,
        parsed,
        await accountsWithTails(txn),
      );
      // ذيل مطبوع من شبكة معروفة: مفيش ربط بالكلمة لو الذيل ما طابقش
      // حساب واحد بس. الحركة تفضل من غير حساب لحد اختيار المستخدم.
      if (matchedAccount == null &&
          deciding?.accountId != null &&
          !(parsed.last4Digits != null && isTailLinkingNetworkSender(sender))) {
        matchedAccount = await _openAccountById(txn, deciding!.accountId!);
      }

      final txId = await txn.insertPounds('transactions', {
        'account_id': matchedAccount?['id'],
        'keyword_word': deciding != null && !deciding.builtIn
            ? deciding.word
            : null,
        'title': parsed.merchant,
        'type': type,
        'amount': parsed.amount,
        'category': category,
        'category_rule': appliedRule,
        'raw_sms': parsed.normalizedRawSms,
        'account_tail': parsed.last4Digits,
        'counterparty': parsed.counterparty,
        'reference': parsed.reference,
        'source_sender': senderKey,
        'received_at': eventTime.toIso8601String(),
        'dedupe_key': dedupeKey,
        'created_at': arrivalTime.toIso8601String(),
      }, conflictAlgorithm: ConflictAlgorithm.abort);

      if (simulator) {
        await txn.insert('simulator_transactions', {
          'transaction_id': txId,
          'ever_linked': matchedAccount == null ? 0 : 1,
        });
      }

      // خصم اشتراك مثبّت: بيتربط بالاشتراك جوّا نفس المعاملة اللي اتسجل فيها،
      // ومابيتمسحش ولا بيتمدّد تاريخه لو مفيش تطابق. الحاجة اللي بتتغيّر هي
      // تاريخ الخصم الجاي بس، وبيتقدّم للأمام.
      await _linkSubscriptionCharge(txn, txId, <String, dynamic>{
        'id': txId,
        'title': parsed.merchant,
        'type': type,
        'amount': parsed.amount,
        'received_at': eventTime.toIso8601String(),
        'raw_sms': parsed.normalizedRawSms,
      });

      // Only the explicit historical inbox-sync path skips balance mutation.
      // A delayed live SMS must still be applied; event age alone cannot tell
      // whether its effect is already reflected in the current balance.
      if (matchedAccount != null && !historical) {
        final accountId = matchedAccount['id'] as int;
        final int current = rowPoundsToPiastres(matchedAccount['balance']);
        final int amount = piastresFromPounds(parsed.amount);
        final int? smsBalance = nullablePiastresFromPounds(parsed.newBalance);
        final isCreditCard = matchedAccount['account_type'] == 'credit_card';
        int? updated = current + (type == 'credit' ? amount : -amount);
        if (isCreditCard) {
          // رصيد الكارت هو اللي عليه (مديونية)، مش المتاح. الرسالة اللي
          // بتقول «المتاح» مابقتش تتكتب في الرصيد زي ما هي.
          final int? available = nullablePiastresFromPounds(
            parsed.newAvailableCredit,
          );
          final int? limit = nullablePiastresFromPounds(
            matchedAccount['credit_limit'] as num?,
          );
          // كارت لسه بمعنى 1.7.1: رصيده «حد متاح» ومافيش حد مسجّل، فالرسالة
          // بنفس المعنى القديم — المتاح بيتكتب زي ما هو، والشراء بيقلله
          // والسداد بيزيده. أول ما الحد يتسجل بيتحول لمديونية.
          final bool legacy =
              ((matchedAccount['legacy_available'] as num?)?.toInt() ?? 0) == 1;
          if (legacy) {
            updated = available != null && available >= 0
                ? available
                : current + (type == 'debit' ? -amount : amount);
          } else if (available != null &&
              available >= 0 &&
              limit != null &&
              limit > 0) {
            // الحد والمتاح معلومين: المديونية = الحد − المتاح.
            updated = limit - available;
          } else if (available != null && available >= 0) {
            // المتاح معلوم والحد مش معلوم: مفيش رقم صح نكتبه، فمابنكتبش رقم
            // غلط. الرصيد بيفضل زي ما هو، والكارت بيتعلّم إنه محتاج حده
            // (credit_limit فاضل NULL) عشان يطلب الحد منه مرة واحدة.
            updated = null;
          } else {
            // من غير رقم متاح: الشراء بيزوّد المديونية، والسداد بيقلّلها.
            updated = current + (type == 'debit' ? amount : -amount);
          }
        } else if (matchedAccount['account_type'] == 'wallet' &&
            smsBalance != null &&
            smsBalance >= 0) {
          // المحفظة بتقول رصيدها هي في نفس الرسالة («رصيدك الحالي في فودافون
          // كاش هو 1,499»)، وده مرجع مباشر مش استنتاج: بياخده زي ما هو، زي
          // لقطة رصيد البطاقة. شرط الاتفاق (±5) للبنوك بس، لأن رصيد البنك في
          // الرسالة ممكن يكون قديم لو الرسالة اتأخرت.
          updated = smsBalance;
        } else if (smsBalance != null && smsBalance >= 0) {
          // Accept the SMS balance only when it closely agrees with the
          // balance derived from this transaction. A broad amount-based
          // tolerance can silently import stale balances from old messages.
          final diff = (smsBalance - updated).abs();
          if (diff <= 500) updated = smsBalance;
        }
        if (updated != null) {
          await txn.update(
            'accounts',
            {'balance': updated},
            where: 'id = ?',
            whereArgs: [accountId],
          );
        }
      }
      return txId > 0 ? InboxImportOutcome.saved : InboxImportOutcome.rejected;
    });
  }

  Future<AccountSyncPreview> previewAccountSync() async {
    final db = await database;
    return db.transaction(_planAccountSync);
  }

  /// المزامنة بتبص على **كل** الرسايل المخزّنة كل مرة، مش على الجديدة بس.
  ///
  /// الصف اللي من غير حساب وماتعرضش له سبب بيتسجل في `skipped` عشان الشاشة
  /// تقول للمستخدم ليه، بدل ما تقول «مفيش معاملات جديدة» وهو شايف ٢٥ رسالة
  /// في «معاملات من غير حساب».
  Future<AccountSyncPreview> _planAccountSync(Transaction db) async {
    final accounts = await accountsWithTails(db, orderBy: 'id');
    final rows = await db.query(
      'transactions',
      columns: [
        'id',
        'account_id',
        'source_sender',
        'raw_sms',
        'type',
        'amount',
        'manual_account_choice',
        'sync_balance_excluded',
      ],
      orderBy: 'id',
    );
    final links = <int, int>{};
    final totals = <int, int>{};
    final deltas = <int, int>{};
    final counts = <int, int>{};
    final skipped = <AccountSyncSkip, int>{};
    // مفتاح المجموعة «البنك|آخر الأرقام» بعدد رسايلها، عشان الشاشة تقول
    // للمستخدم أي حساب ناقص مش بس كام رسالة اتخطت.
    final unmatchedByBank = <String, int>{};
    final unmatchedLabel = <String, List<String>>{};
    var linkedMessages = 0;
    for (final row in rows) {
      final effect = balanceEffectPiastres(
        row['type'] as String,
        row['amount'] as int,
      );
      final existingId = row['account_id'] as int?;
      if (existingId != null) {
        linkedMessages++;
        totals.update(
          existingId,
          (value) => value + effect,
          ifAbsent: () => effect,
        );
        continue;
      }
      if (row['manual_account_choice'] == 1 ||
          row['sync_balance_excluded'] == 1) {
        skipped.update(
          AccountSyncSkip.byHand,
          (value) => value + 1,
          ifAbsent: () => 1,
        );
        continue;
      }
      final sender = (row['source_sender'] as String?)?.trim() ?? '';
      if (sender.isEmpty) {
        skipped.update(
          AccountSyncSkip.unreadable,
          (value) => value + 1,
          ifAbsent: () => 1,
        );
        continue;
      }
      final parsed = EgyptSmsParser.parse(sender, row['raw_sms'] as String);
      if (parsed == null) {
        skipped.update(
          AccountSyncSkip.unreadable,
          (value) => value + 1,
          ifAbsent: () => 1,
        );
        continue;
      }
      // قايمة المطابقات كلها، مش `_resolveSmsAccount`: الفرق بين «مفيش حساب»
      // و«أكتر من حساب» هو اللي بيتقال للمستخدم.
      final matches = _matchingAccounts(sender, parsed, accounts);
      if (matches.isEmpty) {
        skipped.update(
          AccountSyncSkip.noAccount,
          (value) => value + 1,
          ifAbsent: () => 1,
        );
        final String bank = _syncBankLabel(sender);
        final String tail = parsed.last4Digits == null
            ? ''
            : normalizeAccountTail(parsed.last4Digits!);
        final String key = '$bank|$tail';
        unmatchedLabel[key] = <String>[bank, tail];
        unmatchedByBank.update(key, (value) => value + 1, ifAbsent: () => 1);
        continue;
      }
      if (matches.length > 1) {
        skipped.update(
          AccountSyncSkip.ambiguous,
          (value) => value + 1,
          ifAbsent: () => 1,
        );
        continue;
      }
      final id = matches.single['id'] as int;
      links[row['id'] as int] = id;
      totals.update(id, (value) => value + effect, ifAbsent: () => effect);
      counts.update(id, (value) => value + 1, ifAbsent: () => 1);
      deltas.update(id, (value) => value + effect, ifAbsent: () => effect);
    }
    final unmatched =
        <AccountSyncUnmatched>[
          for (final entry in unmatchedByBank.entries)
            AccountSyncUnmatched(
              bank: unmatchedLabel[entry.key]!.first,
              tail: unmatchedLabel[entry.key]!.last,
              count: entry.value,
            ),
        ]..sort((a, b) {
          final byCount = b.count.compareTo(a.count);
          return byCount != 0 ? byCount : a.bank.compareTo(b.bank);
        });
    return AccountSyncPreview(
      links: links,
      storedMessages: rows.length,
      linkedMessages: linkedMessages,
      skipped: skipped,
      unmatched: unmatched,
      accounts: [
        for (final account in accounts)
          if (account['closed_at'] == null)
            AccountSyncAccount(
              id: account['id'] as int,
              name: account['bank_name'] as String,
              last4: account['last4'] as String,
              tails: account['tails'] is List
                  ? (account['tails']! as List)
                        .map((Object? t) => '$t')
                        .toList()
                  : <String>['${account['last4']}'],
              isCreditCard: account['account_type'] == 'credit_card',
              balance: (account['balance'] as num).toDouble(),
              delta: poundsFromPiastres(deltas[account['id']] ?? 0),
              transactionNet: poundsFromPiastres(totals[account['id']] ?? 0),
              links: counts[account['id']] ?? 0,
            ),
      ],
    );
  }

  /// Returns null if the confirmation is stale. Checking and writing use the
  /// same SQLite transaction so an import or a manual link can't race this.
  Future<AccountSyncReceipt?> applyAccountSync(
    AccountSyncPreview preview,
    AccountSyncMode mode,
  ) async {
    final db = await database;
    return db.transaction((txn) async {
      final current = await _planAccountSync(txn);
      if (current.links.isEmpty ||
          !mapEquals(preview.links, current.links) ||
          jsonEncode(preview.accounts.map((a) => a.snapshot).toList()) !=
              jsonEncode(current.accounts.map((a) => a.snapshot).toList())) {
        return null;
      }
      final oldBalances = <int, double>{};
      for (final link in current.links.entries) {
        await txn.updatePounds(
          'transactions',
          {
            'account_id': link.value,
            if (mode == AccountSyncMode.linkOnly) 'sync_balance_excluded': 1,
          },
          where: 'id = ? AND account_id IS NULL',
          whereArgs: [link.key],
        );
      }
      if (mode == AccountSyncMode.linkAndAdjust) {
        for (final a in current.accounts.where((a) => a.delta != 0)) {
          oldBalances[a.id] = a.balance;
          await _shiftBalance(txn, a.id, a.delta);
        }
      }
      return AccountSyncReceipt(
        preview: current,
        accountStateAfter: await _accountSyncState(
          txn,
          current.links.values.toSet(),
        ),
        oldBalances: oldBalances,
      );
    });
  }

  Future<String> _accountSyncState(Transaction db, Set<int> ids) async {
    // Filter in memory rather than hitting SQLite's parameter limit.
    final accounts = (await db.queryPounds(
      'accounts',
      orderBy: 'id',
    )).where((a) => ids.contains(a['id'])).toList();
    final rows = (await db.queryPounds(
      'transactions',
      orderBy: 'id',
    )).where((row) => ids.contains(row['account_id'])).toList();
    return jsonEncode([accounts, rows]);
  }

  Future<bool> undoAccountSync(AccountSyncReceipt receipt) async {
    final db = await database;
    return db.transaction((txn) async {
      if (receipt.preview.links.isEmpty ||
          receipt.accountStateAfter !=
              await _accountSyncState(
                txn,
                receipt.preview.links.values.toSet(),
              )) {
        return false;
      }
      for (final id in receipt.preview.links.keys) {
        await txn.updatePounds(
          'transactions',
          {'account_id': null, 'sync_balance_excluded': 0},
          where: 'id = ?',
          whereArgs: [id],
        );
      }
      for (final balance in receipt.oldBalances.entries) {
        await txn.updatePounds(
          'accounts',
          {'balance': balance.value},
          where: 'id = ?',
          whereArgs: [balance.key],
        );
      }
      return true;
    });
  }

  Future<UnlinkedSnapshot> loadUnlinkedTransactions() async {
    final db = await database;
    return db.transaction(
      (txn) async => UnlinkedSnapshot(
        await txn.queryPounds(
          'transactions',
          where: 'account_id IS NULL',
          orderBy: 'COALESCE(received_at, created_at) DESC, id DESC',
        ),
        await txn.queryPounds(
          'accounts',
          where: 'closed_at IS NULL',
          orderBy: 'id',
        ),
      ),
    );
  }

  Future<TransactionRow?> _manualAssignmentRow(
    Transaction txn,
    String table,
    int id,
  ) async {
    final rows = await txn.queryPounds(table, where: 'id = ?', whereArgs: [id]);
    return rows.isEmpty ? null : rows.single;
  }

  Future<String> _manualAssignmentState(
    Transaction txn,
    List<TransactionRow> rows,
    int? accountId,
  ) async => jsonEncode([
    if (accountId != null) await _accountSyncState(txn, {accountId}),
    for (final row in rows)
      await _manualAssignmentRow(txn, 'transactions', row['id'] as int),
  ]);

  /// All selected rows must still be exactly as shown, or nothing changes.
  Future<ManualAccountReceipt?> assignUnlinkedTransactions(
    List<TransactionRow> selected,
    TransactionRow? account,
  ) async {
    final rows = selected
        .where((row) => account != null || row['manual_account_choice'] != 1)
        .toList();
    final ids = rows.map((row) => row['id'] as int).toSet();
    if (ids.isEmpty || ids.length != rows.length) return null;
    final accountId = account?['id'] as int?;
    final db = await database;
    return db.transaction((txn) async {
      if (accountId != null) {
        final target = await _manualAssignmentRow(txn, 'accounts', accountId);
        if (target == null ||
            target['closed_at'] != null ||
            !mapEquals(target, account)) {
          return null;
        }
      }
      for (final row in rows) {
        final current = await _manualAssignmentRow(
          txn,
          'transactions',
          row['id'] as int,
        );
        if (current == null ||
            current['account_id'] != null ||
            !mapEquals(current, row)) {
          return null;
        }
      }
      for (final row in rows) {
        await _writeTransactionFieldsIn(txn, row['id'] as int, {
          'account_id': accountId,
          'manual_account_choice': 1,
          // This confirmation explicitly includes the balance adjustment.
          if (accountId != null) 'sync_balance_excluded': 0,
        });
      }
      return ManualAccountReceipt(
        List.unmodifiable(rows),
        account,
        await _manualAssignmentState(txn, rows, accountId),
      );
    });
  }

  Future<bool> undoManualAssignment(ManualAccountReceipt receipt) async {
    final accountId = receipt.accountBefore?['id'] as int?;
    final db = await database;
    return db.transaction((txn) async {
      if (receipt.stateAfter !=
          await _manualAssignmentState(txn, receipt.rowsBefore, accountId)) {
        return false;
      }
      for (final row in receipt.rowsBefore) {
        await txn.updatePounds(
          'transactions',
          {
            'account_id': null,
            'manual_account_choice': row['manual_account_choice'],
            'sync_balance_excluded': row['sync_balance_excluded'],
          },
          where: 'id = ?',
          whereArgs: [row['id']],
        );
      }
      if (accountId != null) {
        await txn.updatePounds(
          'accounts',
          {'balance': receipt.accountBefore!['balance']},
          where: 'id = ?',
          whereArgs: [accountId],
        );
      }
      return true;
    });
  }

  Future<List<Map<String, dynamic>>> getAccounts() async {
    final db = await database;
    return await db.queryPounds('accounts');
  }

  /// الحسابات ومعاها كتاباتها. المطابقة بتحتاج كل الكتابات، مش `last4` بس،
  /// والحساب اللي مالهوش صفوف في الجدول بيتعامل بكتابته الأولى.
  static Future<List<Map<String, Object?>>> accountsWithTails(
    DatabaseExecutor db, {
    String? orderBy,
  }) async {
    final List<Map<String, Object?>> accounts = await db.queryPounds(
      'accounts',
      orderBy: orderBy,
    );
    final List<Map<String, Object?>> tails = await db.query('account_tails');
    final Map<int, List<String>> byAccount = <int, List<String>>{};
    for (final Map<String, Object?> row in tails) {
      final Object? id = row['account_id'];
      if (id is! int) continue;
      byAccount.putIfAbsent(id, () => <String>[]).add('${row['tail']}');
    }
    return <Map<String, Object?>>[
      for (final Map<String, Object?> account in accounts)
        <String, Object?>{
          ...account,
          'tails':
              byAccount[account['id']] ??
              <String>[normalizeLast4('${account['last4'] ?? ''}')],
        },
    ];
  }

  /// كتابة الحساب كلها في مكانها: القايمة القديمة بتتمسح والجديدة بتتكتب في
  /// نفس المعاملة، فمستحيل يبقى للحساب كتابة قديمة وكتابة جديدة في نفس الوقت.
  static Future<void> saveAccountTails(
    DatabaseExecutor db,
    int accountId,
    List<String> tails,
  ) async {
    final List<String> normalized = <String>[];
    for (final String raw in tails) {
      final String value = normalizeAccountTail(raw);
      if (value.isEmpty || normalized.contains(value)) continue;
      normalized.add(value);
    }
    if (normalized.isEmpty) return;
    await db.delete(
      'account_tails',
      where: 'account_id = ?',
      whereArgs: <Object?>[accountId],
    );
    final String now = DateTime.now().toIso8601String();
    for (final String tail in normalized) {
      await db.insert('account_tails', <String, Object?>{
        'account_id': accountId,
        'tail': tail,
        'created_at': now,
      }, conflictAlgorithm: ConflictAlgorithm.ignore);
    }
  }

  /// حركات آخر ٦٠ يوم بس. «تقدر تصرف النهاردة» بيقرا منها صرفك المعتاد،
  /// ومش محتاج الجدول كله: حساب عمره سنتين معندوش سبب يتحمّل مع أول رسم.
  ///
  /// المقارنة على اليوم نفسه مش على النص الكامل: `received_at` جاي من صيغ
  /// رسايل مختلفة، والتاريخ لوحده هو اللي بيتقارن.
  Future<List<Map<String, dynamic>>> transactionsSince(DateTime from) async {
    final db = await database;
    final String day =
        '${from.year.toString().padLeft(4, '0')}-'
        '${from.month.toString().padLeft(2, '0')}-'
        '${from.day.toString().padLeft(2, '0')}';
    return db.queryPounds(
      'transactions',
      where: "strftime('%Y-%m-%d', COALESCE(received_at, created_at)) >= ?",
      whereArgs: <Object?>[day],
      orderBy: 'COALESCE(received_at, created_at) DESC, id DESC',
    );
  }

  Future<List<Map<String, dynamic>>> getTransactions() async {
    final db = await database;
    // Historical imports may arrive after newer messages; show event chronology,
    // not insertion order. Legacy rows fall back to their preserved created_at.
    return await db.queryPounds(
      'transactions',
      orderBy: "COALESCE(received_at, created_at) DESC, id DESC",
    );
  }

  /// شرط الـWHERE المشترك بين صفحة القايمة وعدّها، عشان الاتنين ما يفترقوش.
  static (String, List<Object?>) _txWhere({
    required String type,
    required DateTime? month,
    required int? accountId,
    required bool unlinkedOnly,
    DateTime? from,
    DateTime? to,
  }) {
    final List<String> clauses = <String>[];
    final List<Object?> args = <Object?>[];
    if (unlinkedOnly) {
      clauses.add('account_id IS NULL');
    } else if (accountId != null) {
      clauses.add('account_id = ?');
      args.add(accountId);
    }
    if (type != 'all') {
      clauses.add('type = ?');
      args.add(type);
    }
    if (from != null && to != null) {
      // فترة حرة (كشف الحساب لما البداية تكون يوم المرتب): من [from] لـ[to]
      // من غير ما تحتويه. باقي الشاشات بتفضل على الشهر الميلادي.
      clauses.add('COALESCE(received_at, created_at) >= ?');
      args.add(from.toIso8601String());
      clauses.add('COALESCE(received_at, created_at) < ?');
      args.add(to.toIso8601String());
    } else if (month != null) {
      clauses.add("strftime('%Y-%m', COALESCE(received_at, created_at)) = ?");
      args.add('${month.year}-${month.month.toString().padLeft(2, '0')}');
    }
    return (clauses.isEmpty ? '' : 'WHERE ${clauses.join(' AND ')}', args);
  }

  static String _txOrder(String sort) => switch (sort) {
    'oldest' => 'COALESCE(received_at, created_at) ASC, id ASC',
    'amount' => 'amount DESC, COALESCE(received_at, created_at) DESC, id DESC',
    _ => 'COALESCE(received_at, created_at) DESC, id DESC',
  };

  /// صفحة واحدة من المعاملات: التصفية والترتيب والحد في القاعدة نفسها.
  ///
  /// القايمة ما بتحمّلش الجدول كله: الصفحة الأولى بس هي اللي بتيجي عند الفتح،
  /// والباقي لما المستخدم ينزل.
  Future<List<Map<String, dynamic>>> transactionsPage({
    String type = 'all',
    DateTime? month,
    int? accountId,
    bool unlinkedOnly = false,
    String sort = 'newest',
    DateTime? from,
    DateTime? to,
    required int limit,
    required int offset,
  }) async {
    final db = await database;
    final (String where, List<Object?> args) = _txWhere(
      type: type,
      month: month,
      accountId: accountId,
      unlinkedOnly: unlinkedOnly,
      from: from,
      to: to,
    );
    return db.rawQueryPounds(
      'SELECT * FROM transactions $where ORDER BY ${_txOrder(sort)} '
      'LIMIT ? OFFSET ?',
      const {'amount'},
      <Object?>[...args, limit, offset],
    );
  }

  /// عدد الصفوف اللي بتطابق نفس التصفية — اللي بيقرر «فيه صفحات تانية ولا لأ».
  Future<int> transactionsCount({
    String type = 'all',
    DateTime? month,
    int? accountId,
    bool unlinkedOnly = false,
    DateTime? from,
    DateTime? to,
  }) async {
    final db = await database;
    final (String where, List<Object?> args) = _txWhere(
      type: type,
      month: month,
      accountId: accountId,
      unlinkedOnly: unlinkedOnly,
      from: from,
      to: to,
    );
    final List<Map<String, Object?>> rows = await db.rawQuery(
      'SELECT COUNT(*) AS c FROM transactions $where',
      args,
    );
    return (rows.first['c'] as int?) ?? 0;
  }

  /// شروط البحث في شاشة «كل العمليات»: نص حر واحد بيدوّر في المتجر والفئة
  /// والمبلغ، وكمان النوع والشهر والفواتير والحساب.
  ///
  /// كله في القاعدة، مش فوق الصفحة المحمّلة: البحث والتصفية فوق الصفحة بيبقوا
  /// كذبة أول ما المستخدم ينزل صفحة تانية.
  static (String, List<Object?>) _txSearchWhere({
    String query = '',
    String type = 'all',
    DateTime? month,
    bool billsOnly = false,
    bool unlinkedOnly = false,
    int? accountId,
  }) {
    final List<String> clauses = <String>[];
    final List<Object?> args = <Object?>[];
    final String q = normalizeDigits(query).trim();
    if (q.isNotEmpty) {
      // المتجر: العنوان المحفوظ، والطرف التاني لما يكون اتقرا من الرسالة.
      final List<String> parts = <String>[
        'title LIKE ?',
        'counterparty LIKE ?',
      ];
      args.add('%$q%');
      args.add('%$q%');
      // الفئة مخزّنة بمعرّفها الإنجليزي، والبحث بيبقى بالاسم العربي أو
      // الإنجليزي زي ما هو مكتوب في شاشة التصنيفات.
      final String needle = q.toLowerCase();
      final List<String> catIds = <String>[
        for (final AppCategory c in <AppCategory>[
          ...kCategories,
          ...kCustomCategories,
        ])
          if (c.nameAr.contains(q) || c.nameEn.toLowerCase().contains(needle))
            c.id,
      ];
      if (catIds.isNotEmpty) {
        parts.add(
          'category IN (${List<String>.filled(catIds.length, '?').join(', ')})',
        );
        args.addAll(catIds);
      }
      // المبلغ: الرقم اللي المستخدم كتبه بيتقارن بالمبلغ منسّق بخانتين، فـ
      // «24667» و«24,667» و«24667.00» كلهم بيلاقوا نفس الصف.
      final String numeric = q.replaceAll(',', '').replaceAll(' ', '');
      if (RegExp(r'^\d+(\.\d+)?$').hasMatch(numeric)) {
        parts.add("printf('%.2f', amount / 100.0) LIKE ?");
        args.add('%$numeric%');
      }
      clauses.add('(${parts.join(' OR ')})');
    }
    if (type != 'all') {
      clauses.add('type = ?');
      args.add(type);
    }
    if (billsOnly) {
      // «فواتير» = الفواتير وملحقاتها زي ما هي في شاشة التصنيفات.
      clauses.add(
        "category IN ('bills', 'utilities', 'rent', "
        "'internet_mobile', 'subscriptions')",
      );
    }
    if (unlinkedOnly) {
      clauses.add('account_id IS NULL');
    } else if (accountId != null) {
      clauses.add('account_id = ?');
      args.add(accountId);
    }
    if (month != null) {
      clauses.add("strftime('%Y-%m', COALESCE(received_at, created_at)) = ?");
      args.add('${month.year}-${month.month.toString().padLeft(2, '0')}');
    }
    return (clauses.isEmpty ? '' : 'WHERE ${clauses.join(' AND ')}', args);
  }

  /// صفحة من نتيجة البحث. الشاشة بتقرا ٥٠ صف في المرة.
  Future<List<Map<String, dynamic>>> transactionsSearch({
    String query = '',
    String type = 'all',
    DateTime? month,
    bool billsOnly = false,
    bool unlinkedOnly = false,
    int? accountId,
    String sort = 'newest',
    int limit = 50,
    int offset = 0,
  }) async {
    final db = await database;
    final (String where, List<Object?> args) = _txSearchWhere(
      query: query,
      type: type,
      month: month,
      billsOnly: billsOnly,
      unlinkedOnly: unlinkedOnly,
      accountId: accountId,
    );
    return db.rawQueryPounds(
      'SELECT * FROM transactions $where ORDER BY ${_txOrder(sort)} '
      'LIMIT ? OFFSET ?',
      const {'amount'},
      <Object?>[...args, limit, offset],
    );
  }

  /// عدد اللي البحث بيطابقه — هو اللي بيقول «فيه صفحات تانية ولا لأ».
  Future<int> transactionsSearchCount({
    String query = '',
    String type = 'all',
    DateTime? month,
    bool billsOnly = false,
    bool unlinkedOnly = false,
    int? accountId,
  }) async {
    final db = await database;
    final (String where, List<Object?> args) = _txSearchWhere(
      query: query,
      type: type,
      month: month,
      billsOnly: billsOnly,
      unlinkedOnly: unlinkedOnly,
      accountId: accountId,
    );
    final List<Map<String, Object?>> rows = await db.rawQuery(
      'SELECT COUNT(*) AS c FROM transactions $where',
      args,
    );
    return (rows.first['c'] as int?) ?? 0;
  }

  /// إجماليات اللي البحث بيطابقه: بتتحسب في القاعدة على كل الصفوف المطابقة،
  /// مش على الصفحة المحمّلة — الرقم اللي فوق القايمة مايتغيّرش لما المستخدم
  /// ينزل صفحة تانية.
  Future<Map<String, double>> transactionsSearchTotals({
    String query = '',
    String type = 'all',
    DateTime? month,
    bool billsOnly = false,
    bool unlinkedOnly = false,
    int? accountId,
  }) async {
    final db = await database;
    final (String where, List<Object?> args) = _txSearchWhere(
      query: query,
      type: type,
      month: month,
      billsOnly: billsOnly,
      unlinkedOnly: unlinkedOnly,
      accountId: accountId,
    );
    final List<Map<String, Object?>> rows = await db.rawQueryPounds(
      "SELECT "
      "COALESCE(SUM(CASE WHEN type = 'debit' THEN amount ELSE 0 END), 0) AS debit, "
      "COALESCE(SUM(CASE WHEN type = 'credit' THEN amount ELSE 0 END), 0) AS credit, "
      "COALESCE(SUM(CASE WHEN type = 'transfer' THEN amount ELSE 0 END), 0) AS transfer "
      "FROM transactions $where",
      const {'debit', 'credit', 'transfer'},
      args,
    );
    final Map<String, Object?> row = rows.first;
    return <String, double>{
      'debit': (row['debit'] as num?)?.toDouble() ?? 0,
      'credit': (row['credit'] as num?)?.toDouble() ?? 0,
      'transfer': (row['transfer'] as num?)?.toDouble() ?? 0,
    };
  }

  /// دخل ومصروف المعاملات المربوطة بحساب — أرقام شرائح الرئيسية.
  ///
  /// من القاعدة مش من الصفحة: الشرائح لازم تفضل صح مهما كانت الصفحة اللي
  /// المستخدم واقف عليها.
  Future<Map<String, double>> linkedTotals() async {
    final db = await database;
    final List<Map<String, Object?>> rows = await db.rawQueryPounds(
      "SELECT COALESCE(SUM(CASE WHEN type = 'credit' THEN amount ELSE 0 END), 0) AS income, "
      "COALESCE(SUM(CASE WHEN type = 'debit' THEN amount ELSE 0 END), 0) AS expense "
      "FROM transactions WHERE account_id IS NOT NULL",
      const {'income', 'expense'},
    );
    final Map<String, Object?> row = rows.first;
    return <String, double>{
      'income': (row['income'] as num?)?.toDouble() ?? 0,
      'expense': (row['expense'] as num?)?.toDouble() ?? 0,
    };
  }

  /// الشهور اللي فيها معاملات، الأحدث الأول.
  Future<List<DateTime>> transactionMonths() async {
    final db = await database;
    final List<Map<String, Object?>> rows = await db.rawQuery(
      "SELECT DISTINCT strftime('%Y-%m', COALESCE(received_at, created_at)) AS m "
      "FROM transactions WHERE m IS NOT NULL AND m >= '2000-01' ORDER BY m DESC",
    );
    final List<DateTime> out = <DateTime>[];
    for (final Map<String, Object?> row in rows) {
      final List<String> parts = (row['m'] ?? '').toString().split('-');
      if (parts.length != 2) continue;
      final int? year = int.tryParse(parts[0]);
      final int? month = int.tryParse(parts[1]);
      if (year == null || month == null) continue;
      out.add(DateTime(year, month));
    }
    return out;
  }

  /// عدد المعاملات اللي من غير حساب — صف الإعدادات.
  Future<int> unlinkedTransactionsCount() async {
    final db = await database;
    final List<Map<String, Object?>> rows = await db.rawQuery(
      'SELECT COUNT(*) AS c FROM transactions WHERE account_id IS NULL',
    );
    return (rows.first['c'] as int?) ?? 0;
  }

  /// صفوف كافية لقياس زمن أول شاشة (اختبار بس): صفوف حقيقية الشكل من غير
  /// تحليل رسايل، عشان القياس يقيس الشاشة مش المحلّل.
  @visibleForTesting
  Future<void> seedTransactionsForMeasurement(int count) async {
    final db = await database;
    final DateTime base = DateTime(2026, 12, 12, 20, 0);
    await db.transaction((Transaction txn) async {
      for (var i = 0; i < count; i++) {
        final DateTime at = base.subtract(Duration(minutes: i * 7));
        await txn.insertPounds('transactions', <String, Object?>{
          'account_id': null,
          'title': 'متجر ${i % 40}',
          'type': i % 5 == 0 ? 'credit' : 'debit',
          'amount': 50.0 + (i % 900),
          'category': i % 3 == 0 ? 'food' : 'other',
          'raw_sms': 'رسالة تجريبية رقم $i',
          'source_sender': 'cib',
          'received_at': at.toIso8601String(),
          'dedupe_key': 'measure-$i',
          'created_at': at.toIso8601String(),
        });
      }
    });
  }

  /// إعادة قراءة الرسايل المحفوظة بالبارسر الحالي.
  ///
  /// الرسالة الخام محفوظة مع كل صف، فإعادة القراءة مش محتاجة الصندوق ولا
  /// الإنترنت. اللي بيتغيّر هو اللي البارسر بقى يقراه أحسن: النوع، التصنيف،
  /// آخر الأرقام، الطرف التاني، المرجع، والعنوان لما يكون عنوان عملية (مش اسم
  /// تاجر كتبته الرسالة). المبلغ مابيتغيّرش عن قصد: تغييره من غير تحريك رصيد
  /// بيسيب الحساب غلط.
  ///
  /// مفيش صف بيتزاد ومفيش صف بيتمسح، والرصيد مابيتحركش. الشغل بيوصف نفسه قبل
  /// ما يتنفّذ، فالمستخدم بيشوف العدد الأول، والتشغيل التاني بيلاقي صفر تغيير.
  Future<ReparsePlan> planReparseAll() async {
    final db = await database;
    final List<Map<String, Object?>> rows = await db.queryPounds(
      'transactions',
      orderBy: 'id',
    );
    final Map<String, String> rules = <String, String>{};
    for (final Map<String, Object?> rule in await db.query(
      'merchant_rules',
      columns: <String>['merchant_key', 'category'],
    )) {
      rules['${rule['merchant_key']}'] = '${rule['category']}';
    }
    final List<ReparseChange> changes = <ReparseChange>[];
    for (final Map<String, Object?> row in rows) {
      final Map<String, Object?>? fields = _reparseFields(row, rules);
      if (fields != null && fields.isNotEmpty) {
        changes.add(ReparseChange(id: row['id'] as int, fields: fields));
      }
    }
    return ReparsePlan(total: rows.length, changes: changes);
  }

  /// الحقول اللي إعادة القراءة هتغيّرها في الصف، أو null لو مفيش تغيير.
  static Map<String, Object?>? _reparseFields(
    Map<String, Object?> row,
    Map<String, String> rules,
  ) {
    final ParsedSmsResult? parsed = EgyptSmsParser.parse(
      '${row['source_sender'] ?? ''}',
      '${row['raw_sms'] ?? ''}',
    );
    if (parsed == null) return null;
    final Map<String, Object?> out = <String, Object?>{};
    void put(String column, Object? current, Object? next) {
      final String now = current == null ? '' : '$current';
      final String then = next == null ? '' : '$next';
      if (now != then) out[column] = next;
    }

    put('type', row['type'], parsed.type);
    // القاعدة اللي المستخدم علّمها بتغلب تصنيف البارسر، زي الاستيراد بالظبط.
    final String? ruleCategory =
        rules[ruleKeyFor(parsed.merchant) ?? ''] ??
        rules['${row['category_rule']}'];
    put(
      'category',
      row['category'],
      ruleCategory != null && ruleCategory.isNotEmpty
          ? ruleCategory
          : parsed.category,
    );
    // العنوان بيتغيّر بس لما يكون عنوان عملية ولّدناه إحنا. اسم تاجر كتبته
    // الرسالة بيفضل زي ما هو.
    if (isOperationTitle('${row['title'] ?? ''}')) {
      put('title', row['title'], parsed.merchant);
    }
    put('account_tail', row['account_tail'], parsed.last4Digits);
    put('counterparty', row['counterparty'], parsed.counterparty);
    put('reference', row['reference'], parsed.reference);
    return out;
  }

  /// بتنفّذ اللي [planReparseAll] وصفه. بترجّع عدد الصفوف اللي اتغيّرت.
  Future<int> reparseAllMessages() async {
    final ReparsePlan plan = await planReparseAll();
    if (plan.changes.isEmpty) return 0;
    final db = await database;
    await db.transaction((Transaction txn) async {
      for (final ReparseChange change in plan.changes) {
        await txn.updatePounds(
          'transactions',
          change.fields,
          where: 'id = ?',
          whereArgs: <Object?>[change.id],
        );
      }
    });
    return plan.changes.length;
  }

  /// كل رسالة محفوظة، جاهزة للتصدير: النص زي ما وصل، والمرسل، والوقت،
  /// والنتيجة اللي المحلّل بيطلعها دلوقتي، وعلامة إن الصف ده من المحاكاة.
  ///
  /// الرسايل اللي المحلّل رفضها ولسه في قايمة المراجعة بتخرج كمان: دي غالباً
  /// أهم اللي في الملف، لأنها اللي بتقول إيه اللي التطبيق مش فاهمه.
  Future<List<RawMessage>> rawMessagesForExport() async {
    final db = await database;
    final List<Map<String, Object?>> txRows = await db.rawQueryPounds(
      'SELECT t.id, t.source_sender, t.raw_sms, t.received_at, t.created_at, '
      't.title, t.type, t.amount, t.category, t.account_tail, t.counterparty, '
      't.reference, t.category_rule, '
      'CASE WHEN s.transaction_id IS NULL THEN 0 ELSE 1 END AS simulated '
      'FROM transactions t '
      'LEFT JOIN simulator_transactions s ON s.transaction_id = t.id '
      'ORDER BY t.id',
      const {'amount'},
    );
    final List<Map<String, Object?>> reviewRows = await db.query(
      'sms_review_queue',
      orderBy: 'id',
    );
    final List<RawMessage> out = <RawMessage>[];
    for (final Map<String, Object?> row in txRows) {
      out.add(
        RawMessage(
          kind: 'transaction',
          id: row['id'] as int,
          simulated: (row['simulated'] as int? ?? 0) == 1,
          sender: (row['source_sender'] ?? '').toString(),
          receivedAt: row['received_at']?.toString(),
          recordedAt: row['created_at']?.toString(),
          raw: (row['raw_sms'] ?? '').toString(),
          parsed: <String, Object?>{
            'title': row['title'],
            'type': row['type'],
            'amount': row['amount'],
            'category': row['category'],
            'account_last4': row['account_tail'],
            'counterparty': row['counterparty'],
            'reference': row['reference'],
            'category_rule': row['category_rule'],
          },
        ),
      );
    }
    for (final Map<String, Object?> row in reviewRows) {
      out.add(
        RawMessage(
          kind: 'review_queue',
          id: row['id'] as int,
          simulated: false,
          sender: (row['sender'] ?? '').toString(),
          receivedAt: row['received_at']?.toString(),
          raw: (row['body'] ?? '').toString(),
          status: (row['status'] ?? 'pending').toString(),
        ),
      );
    }
    return out;
  }

  /// ميزانيات الشهر المحفوظة.
  Future<List<budget_rules.BudgetLimit>> getCategoryBudgets() async {
    final db = await database;
    final List<Map<String, Object?>> rows = await db.queryPounds(
      'category_budgets',
      orderBy: 'category_id',
    );
    return <budget_rules.BudgetLimit>[
      for (final Map<String, Object?> row in rows)
        budget_rules.BudgetLimit(
          categoryId: '${row['category_id']}',
          monthlyLimit: (row['monthly_limit'] as num?)?.toDouble() ?? 0,
        ),
    ];
  }

  /// بيحفظ ميزانية تصنيف. حد صفر أو أقل معناه «شيل الميزانية».
  Future<void> setCategoryBudget(String categoryId, double monthlyLimit) async {
    final db = await database;
    if (monthlyLimit <= 0) {
      await db.delete(
        'category_budgets',
        where: 'category_id = ?',
        whereArgs: <Object?>[categoryId],
      );
      return;
    }
    await db.insertPounds('category_budgets', <String, Object?>{
      'category_id': categoryId,
      'monthly_limit': monthlyLimit,
      'updated_at': DateTime.now().toIso8601String(),
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  /// كل خطط الأقساط، النشطة والخلّصان. الشاشة اللي بتعرض النشطة بس هي اللي
  /// بتفلتر، عشان اللي بيحصل للخلّصان لسه مفتوح في المواصفة (٨.٣).
  /// حد البطاقة ويوم الكشف ويوم السداد زي ما المستخدم كتبهم بنفسه.
  /// null معناها «لسه مش متسجل»، مش صفر.
  Future<({double? creditLimit, int? statementDay, int? dueDay})> cardSettings(
    int accountId,
  ) async {
    final db = await database;
    final List<Map<String, Object?>> rows = await db.query(
      'accounts',
      columns: <String>['credit_limit', 'statement_day', 'due_day'],
      where: 'id = ?',
      whereArgs: <Object?>[accountId],
      limit: 1,
    );
    if (rows.isEmpty) {
      return (creditLimit: null, statementDay: null, dueDay: null);
    }
    final Map<String, Object?> row = rows.first;
    return (
      creditLimit: (row['credit_limit'] as num?)?.toDouble(),
      statementDay: (row['statement_day'] as num?)?.toInt(),
      dueDay: (row['due_day'] as num?)?.toInt(),
    );
  }

  /// بيكتب التلاتة. اللي بيوصل null بيتكتب null — يعني «امسحها»، مش صفر.
  Future<void> saveCardSettings(
    int accountId, {
    double? creditLimit,
    int? statementDay,
    int? dueDay,
  }) async {
    final db = await database;
    await db.update(
      'accounts',
      <String, Object?>{
        'credit_limit': creditLimit,
        'statement_day': statementDay,
        'due_day': dueDay,
      },
      where: 'id = ?',
      whereArgs: <Object?>[accountId],
    );
  }

  Future<List<InstalmentPlan>> getInstalmentPlans() async {
    final db = await database;
    final List<Map<String, Object?>> rows = await db.queryPounds(
      'instalment_plans',
      orderBy: 'id',
    );
    return <InstalmentPlan>[
      for (final Map<String, Object?> row in rows)
        InstalmentPlan(
          id: row['id'] as int,
          providerName: '${row['provider_name']}',
          providerMark: '${row['provider_mark']}',
          monthlyAmount: (row['monthly_amount'] as num?)?.toDouble() ?? 0,
          instalmentCount: (row['instalment_count'] as num?)?.toInt() ?? 0,
          paidCount: (row['paid_count'] as num?)?.toInt() ?? 0,
          startDate:
              DateTime.tryParse('${row['start_date']}') ?? DateTime.now(),
          status: '${row['status']}' == 'finished'
              ? PlanStatus.finished
              : PlanStatus.active,
          purchasePrice: (row['purchase_price'] as num?)?.toDouble(),
          downPayment: (row['down_payment'] as num?)?.toDouble(),
          financedAmount: (row['financed_amount'] as num?)?.toDouble(),
          ratePercent: (row['rate_percent'] as num?)?.toDouble(),
          categoryId: row['category_id']?.toString(),
          reminderEnabled: (row['reminder_enabled'] as num?)?.toInt() != 0,
          reminderDaysBefore:
              (row['reminder_days_before'] as num?)?.toInt() ?? 2,
          colorIndex: (row['color_index'] as num?)?.toInt() ?? 0,
        ),
    ];
  }

  /// بتضيف خطة. مفيش أي معاملة بتتكتب هنا: الخطة التزام، مش مصروف — والمصروف
  /// بيتسجل لما الدفعة تتسجل.
  Future<int> addInstalmentPlan({
    required String providerName,
    required String providerMark,
    required double monthlyAmount,
    required int instalmentCount,
    required DateTime startDate,
    double? purchasePrice,
    double? downPayment,
    String? categoryId,
    double? financedAmount,
    double? ratePercent,
    int colorIndex = 0,
  }) async {
    final db = await database;
    return db.insertPounds('instalment_plans', <String, Object?>{
      'provider_name': providerName,
      'provider_mark': providerMark,
      'monthly_amount': monthlyAmount,
      'instalment_count': instalmentCount,
      'paid_count': 0,
      'start_date': startDate.toIso8601String(),
      'status': 'active',
      'purchase_price': purchasePrice,
      'down_payment': downPayment,
      'financed_amount': financedAmount,
      'rate_percent': ratePercent,
      'category_id': categoryId,
      'reminder_enabled': 1,
      'reminder_days_before': 2,
      'color_index': colorIndex,
      'created_at': DateTime.now().toIso8601String(),
    });
  }

  /// دفعات خطة واحدة، الأحدث الأول.
  Future<List<Map<String, Object?>>> instalmentPayments(int planId) async {
    final db = await database;
    return db.queryPounds(
      'instalment_payments',
      where: 'plan_id = ?',
      whereArgs: <Object?>[planId],
      orderBy: 'instalment_index DESC',
    );
  }

  /// بتسجل الدفعة الجاية للخطة: صف في سجل الدفعات وزيادة العدّاد، في نفس
  /// المعاملة. مفيش تعديل على أي معاملة في السجل، ومفيش رصيد بيتحرك من هنا.
  ///
  /// آخر قسط بيسيب الخطة زي ما هي: اللي بيحصل بعد آخر قسط مفتوح في المواصفة
  /// (٨.٣)، فالكود مش بيغيّر الحالة من نفسه.
  Future<bool> recordInstalmentPayment(
    int planId, {
    DateTime? paidAt,
    double? amount,
  }) async {
    final db = await database;
    bool recorded = false;
    await db.transaction((Transaction txn) async {
      final List<Map<String, Object?>> rows = await txn.queryPounds(
        'instalment_plans',
        where: 'id = ?',
        whereArgs: <Object?>[planId],
        limit: 1,
      );
      if (rows.isEmpty) return;
      final Map<String, Object?> row = rows.first;
      final int count = (row['instalment_count'] as num?)?.toInt() ?? 0;
      final int paid = (row['paid_count'] as num?)?.toInt() ?? 0;
      if (count <= 0 || paid >= count) return;
      final double monthly = (row['monthly_amount'] as num?)?.toDouble() ?? 0;
      await txn.insertPounds('instalment_payments', <String, Object?>{
        'plan_id': planId,
        'instalment_index': paid + 1,
        'paid_at': (paidAt ?? DateTime.now()).toIso8601String(),
        'amount': amount ?? monthly,
      });
      await txn.updatePounds(
        'instalment_plans',
        <String, Object?>{'paid_count': paid + 1},
        where: 'id = ?',
        whereArgs: <Object?>[planId],
      );
      recorded = true;
    });
    return recorded;
  }

  /// تذكير الخطة: تشغيل/إيقاف. الوقت نفسه لسه مفتوح (٨.١٣)، فبيتخزن الطلب بس.
  Future<void> setPlanReminder(int planId, bool enabled) async {
    final db = await database;
    await db.updatePounds(
      'instalment_plans',
      <String, Object?>{'reminder_enabled': enabled ? 1 : 0},
      where: 'id = ?',
      whereArgs: <Object?>[planId],
    );
  }

  /// تشغيل/إيقاف اشتراك مثبت. الاشتراك الموقوف بيفضل في القايمة ومابيتحسبش
  /// في الإجمالي، زي ما الشاشة ٢ بتعرض.
  Future<void> setSubscriptionEnabled(int id, bool enabled) async {
    final db = await database;
    await db.updatePounds(
      'subscriptions',
      <String, Object?>{'enabled': enabled ? 1 : 0},
      where: 'id = ?',
      whereArgs: <Object?>[id],
    );
  }

  /// مفاتيح المتاجر اللي المستخدم قال عليها «مش اشتراك».
  Future<Set<String>> dismissedSubscriptions() async {
    final db = await database;
    final List<Map<String, Object?>> rows = await db.query(
      'subscription_dismissals',
      columns: <String>['merchant_key'],
    );
    return <String>{
      for (final Map<String, Object?> row in rows) '${row['merchant_key']}',
    };
  }

  /// الاشتراكات اللي المستخدم ثبّتها.
  Future<List<Map<String, dynamic>>> savedSubscriptions() async {
    final db = await database;
    return db.queryPounds('subscriptions', orderBy: 'next_due_at');
  }

  /// تثبيت اقتراح: بيكتب الاشتراك، وبيضيف عليه الخصومات اللي في السجل اللي
  /// بتخصه، ومابيلمسش أي معاملة.
  ///
  /// التحديث على الصف الموجود مش `REPLACE`: الـREPLACE بيمسح الصف ويعيد
  /// كتابته برقم جديد، وده كان هيقطع ربط الخصومات اللي اتسجلت قبل كده.
  Future<void> saveSubscription(SubscriptionSuggestion suggestion) async {
    final db = await database;
    final int subscriptionId = await db.transaction<int>((txn) async {
      final List<Map<String, Object?>> existing = await txn.queryPounds(
        'subscriptions',
        columns: <String>['id', 'next_due_at'],
        where: 'merchant_key = ?',
        whereArgs: <Object?>[suggestion.merchantKey],
        limit: 1,
      );
      final Map<String, Object?> values = <String, Object?>{
        'label': suggestion.label,
        'amount': suggestion.amount,
        'cadence_days': suggestion.nextExpectedAt
            .difference(suggestion.lastChargedAt)
            .inDays,
      };
      // التاريخ بيتقدّم للأمام بس: إعادة تثبيت اشتراك قد اقتراحه ما بترجّعش
      // تاريخه لورا.
      final DateTime? stored = existing.isEmpty
          ? null
          : DateTime.tryParse('${existing.first['next_due_at'] ?? ''}');
      if (stored == null || suggestion.nextExpectedAt.isAfter(stored)) {
        values['next_due_at'] = suggestion.nextExpectedAt.toIso8601String();
      }
      if (existing.isNotEmpty) {
        final int id = (existing.first['id'] as num).toInt();
        await txn.updatePounds(
          'subscriptions',
          values,
          where: 'id = ?',
          whereArgs: <Object?>[id],
        );
        return id;
      }
      return txn.insertPounds('subscriptions', <String, Object?>{
        ...values,
        'merchant_key': suggestion.merchantKey,
        'created_at': DateTime.now().toIso8601String(),
      });
    });
    await _linkExistingCharges(subscriptionId);
  }

  /// بيربط خصم واحد باشتراك، وبيرجّع رقم صف الخصم.
  ///
  /// `null` معناها مفيش تطابق، أو الخصم مربوط قبل كده (القيد الفريد رفض الصف).
  Future<int?> _linkSubscriptionCharge(
    Transaction txn,
    int transactionId,
    Map<String, dynamic> transaction,
  ) async {
    final List<Map<String, Object?>> rows = await txn.queryPounds(
      'subscriptions',
    );
    final SubscriptionChargeMatch? match = matchChargeToSubscription(
      transaction,
      <Map<String, dynamic>>[
        for (final Map<String, Object?> row in rows)
          Map<String, dynamic>.from(row),
      ],
    );
    if (match == null) return null;
    return _recordSubscriptionCharge(txn, transactionId, transaction, match);
  }

  /// بيكتب صف الخصم ويمدّ «الجاي» للأمام، وكل ده جوّا معاملة القاعدة اللي
  /// المستدعي فاتحها.
  Future<int?> _recordSubscriptionCharge(
    Transaction txn,
    int transactionId,
    Map<String, dynamic> transaction,
    SubscriptionChargeMatch match,
  ) async {
    final DateTime? chargedAt = DateTime.tryParse(
      '${transaction['received_at'] ?? ''}',
    );
    if (chargedAt == null) return null;
    final int id = await txn.insertPounds(
      'subscription_charges',
      <String, Object?>{
        'subscription_id': match.subscriptionId,
        'transaction_id': transactionId,
        'amount': match.actualAmount,
        'expected_amount': match.expectedAmount,
        'status': match.amountChanged ? 'amount_changed' : 'matched',
        'charged_at': chargedAt.toIso8601String(),
        'created_at': DateTime.now().toIso8601String(),
      },
      conflictAlgorithm: ConflictAlgorithm.ignore,
    );
    if (id == 0) return null;
    final DateTime? advanced = advancedNextDue(
      current: match.currentNextDue,
      chargedAt: chargedAt,
      cadenceDays: match.cadenceDays,
    );
    if (advanced != null) {
      await txn.updatePounds(
        'subscriptions',
        <String, Object?>{'next_due_at': advanced.toIso8601String()},
        where: 'id = ?',
        whereArgs: <Object?>[match.subscriptionId],
      );
    }
    return id;
  }

  /// الخصومات اللي في السجل قبل ما المستخدم يثبّت الاشتراك.
  ///
  /// من غيرها الشاشة بتقول «مفيش خصم متطابق» لاشتراك عنده سنة خصومات، لأن
  /// الربط بيحصل وقت وصول الرسالة.
  Future<int> _linkExistingCharges(int subscriptionId) async {
    final db = await database;
    return db.transaction<int>((txn) async {
      final List<Map<String, Object?>> rows = await txn.queryPounds(
        'subscriptions',
        where: 'id = ?',
        whereArgs: <Object?>[subscriptionId],
        limit: 1,
      );
      if (rows.isEmpty) return 0;
      final Map<String, dynamic> current = Map<String, dynamic>.from(
        rows.first,
      );
      final List<Map<String, Object?>> charges = await txn.queryPounds(
        'transactions',
        columns: <String>[
          'id',
          'title',
          'type',
          'amount',
          'received_at',
          'raw_sms',
        ],
        where: 'type = ?',
        whereArgs: <Object?>['debit'],
        orderBy: 'COALESCE(received_at, created_at) ASC, id ASC',
      );
      var linked = 0;
      for (final Map<String, Object?> row in charges) {
        final Map<String, dynamic> transaction = Map<String, dynamic>.from(row);
        final SubscriptionChargeMatch? match = matchChargeToSubscription(
          transaction,
          <Map<String, dynamic>>[current],
        );
        if (match == null) continue;
        final int? id = await _recordSubscriptionCharge(
          txn,
          (row['id'] as num).toInt(),
          transaction,
          match,
        );
        if (id == null) continue;
        linked++;
        final DateTime? chargedAt = DateTime.tryParse(
          '${transaction['received_at'] ?? ''}',
        );
        if (chargedAt == null) continue;
        final DateTime? advanced = advancedNextDue(
          current: match.currentNextDue,
          chargedAt: chargedAt,
          cadenceDays: match.cadenceDays,
        );
        if (advanced != null) {
          current['next_due_at'] = advanced.toIso8601String();
        }
      }
      return linked;
    });
  }

  /// آخر خصم متطابق لكل اشتراك، مع عنوان المعاملة اللي جابه.
  ///
  /// الـJOIN مقصود: صف خصم معاملته اتحذفت مش بيتعرض ولا بيتحسب.
  Future<Map<int, Map<String, dynamic>>> lastSubscriptionCharges() async {
    final db = await database;
    final List<Map<String, Object?>> rows = await db.rawQueryPounds(
      '''
      SELECT c.id, c.subscription_id, c.transaction_id, c.amount,
             c.expected_amount, c.status, c.charged_at, t.title AS title
      FROM subscription_charges c
      JOIN transactions t ON t.id = c.transaction_id
      ORDER BY c.charged_at DESC, c.id DESC
    ''',
      const {'amount', 'expected_amount'},
    );
    final Map<int, Map<String, dynamic>> out = <int, Map<String, dynamic>>{};
    for (final Map<String, Object?> row in rows) {
      final int id = (row['subscription_id'] as num).toInt();
      out.putIfAbsent(id, () => Map<String, dynamic>.from(row));
    }
    return out;
  }

  /// «مش خصم الاشتراك»: بيمسح الربط، وبيعيد حساب تاريخ الخصم الجاي من
  /// الخصومات الباقية — «الجاي» اللي كان اتحسب من الخصم ده مايفضلش واقف عليه.
  Future<void> unlinkSubscriptionCharge(int chargeId) async {
    final db = await database;
    await db.transaction((txn) async {
      final List<Map<String, Object?>> rows = await txn.queryPounds(
        'subscription_charges',
        where: 'id = ?',
        whereArgs: <Object?>[chargeId],
        limit: 1,
      );
      if (rows.isEmpty) return;
      final int subscriptionId = (rows.first['subscription_id'] as num).toInt();
      await txn.delete(
        'subscription_charges',
        where: 'id = ?',
        whereArgs: <Object?>[chargeId],
      );
      final List<Map<String, Object?>> rest = await txn.queryPounds(
        'subscription_charges',
        columns: <String>['charged_at'],
        where: 'subscription_id = ?',
        whereArgs: <Object?>[subscriptionId],
        orderBy: 'charged_at DESC',
        limit: 1,
      );
      if (rest.isEmpty) return;
      final DateTime? last = DateTime.tryParse(
        '${rest.first['charged_at'] ?? ''}',
      );
      if (last == null) return;
      final List<Map<String, Object?>> subs = await txn.queryPounds(
        'subscriptions',
        columns: <String>['cadence_days'],
        where: 'id = ?',
        whereArgs: <Object?>[subscriptionId],
        limit: 1,
      );
      final int cadence = subs.isEmpty
          ? 30
          : (subs.first['cadence_days'] as num?)?.toInt() ?? 30;
      await txn.updatePounds(
        'subscriptions',
        <String, Object?>{
          'next_due_at': last
              .add(Duration(days: cadence > 0 ? cadence : 30))
              .toIso8601String(),
        },
        where: 'id = ?',
        whereArgs: <Object?>[subscriptionId],
      );
    });
  }

  /// تشغيل/إيقاف تذكير التجديد، وتغيير عدد الأيام اللي قبله.
  Future<void> setSubscriptionReminder(
    int id, {
    bool? enabled,
    int? daysBefore,
  }) async {
    final db = await database;
    final Map<String, Object?> values = <String, Object?>{
      if (enabled != null) 'reminder_enabled': enabled ? 1 : 0,
      if (daysBefore != null) 'reminder_days_before': daysBefore,
    };
    if (values.isEmpty) return;
    await db.updatePounds(
      'subscriptions',
      values,
      where: 'id = ?',
      whereArgs: <Object?>[id],
    );
  }

  /// «مش اشتراك»: بيتخزن المفتاح فمابيرجعش تاني، ومفيش اشتراك بيتحذف لو
  /// كان مثبّت من قبل.
  Future<void> dismissSubscription(String merchantKey) async {
    final db = await database;
    await db.insert('subscription_dismissals', <String, Object?>{
      'merchant_key': merchantKey,
      'dismissed_at': DateTime.now().toIso8601String(),
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  /// حذف اشتراك مثبّت، ومعاه خصوماته المربوطة. تنبيهه بيتلغي عند المستدعي.
  Future<void> deleteSavedSubscription(int id) async {
    final db = await database;
    await db.transaction((txn) async {
      await txn.delete(
        'subscription_charges',
        where: 'subscription_id = ?',
        whereArgs: <Object?>[id],
      );
      await txn.delete(
        'subscriptions',
        where: 'id = ?',
        whereArgs: <Object?>[id],
      );
    });
  }

  Future<String> _backupDirectory(Database database) async =>
      database.path == inMemoryDatabasePath
      ? await getDatabasesPath()
      : p.dirname(database.path);

  /// النسخة الكاملة بتدخل نفس طابور الكتابة: من غيره باك أب بيتطلب وقت
  /// استيراد بياخد قفل القاعدة في نص الاستيراد، والصفوف اللي بعده بتضيع
  /// (اختبار backup_concurrent_export_test بيمسك ده: ١٢٠ حركة بتطلع ١).
  Future<String> exportBackupJson() =>
      serializedWrite(() => _exportBackupJson());

  Future<String> _exportBackupJson() async {
    final db = await database;
    return exportWalletSnapshotJson(db, await _backupDirectory(db));
  }

  Future<Uint8List> exportBackupArchive() =>
      serializedWrite(() => _exportBackupArchive());

  Future<Uint8List> _exportBackupArchive() async {
    final db = await database;
    return exportWalletArchive(db, await _backupDirectory(db));
  }

  /// الجداول اللي مالهاش مفتاح خاص في نسخة الـJSON (كل حاجة غير الحسابات
  /// والمعاملات). مسار الاستعادة القديم لسه بيقرا المفتاح ده، فبيفضل هنا.
  ///
  /// app_meta مقصود إنه برّه: فيه علامة آخر استيراد من صندوق الرسائل،
  /// ولو رجعت قديمة التطبيق هيعيد استيراد رسايل قديمة على إنها جديدة.
  /// simulator_transactions كذلك: بيانات اختبار مش بيانات المستخدم.
  static const Set<String> kBackupExcludedTables = <String>{
    'accounts',
    'transactions',
    'app_meta',
    'simulator_transactions',
  };

  Future<int> restoreBackupBytes(Uint8List bytes) =>
      serializedWrite(() => _restoreBackupBytes(bytes));

  Future<int> _restoreBackupBytes(Uint8List bytes) async {
    if (bytes.length > maxWalletBackupBytes) {
      throw const FormatException('Backup is too large');
    }
    if (!isWalletArchive(bytes)) return restoreBackupJson(utf8.decode(bytes));
    final db = await database;
    return restoreWalletArchive(
      db,
      await _backupDirectory(db),
      bytes,
      createObligations: SqliteObligationsRepository.createBackupSchema,
    );
  }

  Future<int> restoreBackupJson(String jsonString) =>
      serializedWrite(() => _restoreBackupJson(jsonString));

  Future<int> _restoreBackupJson(String jsonString) async {
    final decoded = jsonDecode(jsonString);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('Invalid backup root');
    }
    if (decoded.containsKey('backup_format') || decoded.containsKey('tables')) {
      final db = await database;
      return restoreWalletSnapshot(
        db,
        await _backupDirectory(db),
        decoded,
        createObligations: SqliteObligationsRepository.createBackupSchema,
      );
    }
    // أي ملف JSON تاني مينفعش يتحسب نسخة فاضية ويقول للمستخدم «تم الاسترداد».
    // النسخ القديمة (والاختبارات) مابتكتبش مفتاح app، فعلامة النسخة كافية لو
    // الملف فيه accounts أو transactions.
    final bool looksLikeBackup =
        decoded['app'] == 'SmartBankTrackerEgypt' ||
        decoded['accounts'] is List ||
        decoded['transactions'] is List;
    if (!looksLikeBackup) {
      throw const FormatException('Not a SmartWallet backup file');
    }
    final db = await database;
    // ملف نسخة قديمة كان بيكتب رصيد الكارت بمعنى «الحد المتاح» (1.7.1)،
    // والنسخة الجديدة بتقراه مديونية. الملف الجديد بيقول معنى الرصيد بنفسه
    // في `card_balance_model`، والملف اللي مالوش العلامة دي بيتحوّل هنا بنفس
    // تحويل الترقية — وإلا الاستعادة بعد التحديث كانت بترجّع الأرقام مقلوبة
    // من غير ما حد ياخد باله.
    final bool debtBalances = decoded['card_balance_model'] == 'debt';
    return db.transaction((txn) async {
      int restoredCount = 0;
      final restoredAccountIds = <int, int>{};

      if (decoded['accounts'] is List) {
        for (final Object? acc in decoded['accounts'] as List<Object?>) {
          if (acc is Map &&
              acc['bank_name'] != null &&
              acc['last4'] != null &&
              acc['balance'] != null) {
            final bankName = acc['bank_name'].toString();
            final accountType = (acc['account_type'] ?? 'bank_account')
                .toString();
            final last4 = EgyptSmsParser.normalizeTo123(
              acc['last4'].toString(),
            );
            double balance = (acc['balance'] as num).toDouble();
            final double? limit = (acc['credit_limit'] as num?)?.toDouble();
            int legacy = (acc['legacy_available'] as num?)?.toInt() ?? 0;
            if (!debtBalances && accountType == 'credit_card') {
              if (limit != null && limit > 0) {
                balance = poundsFromPiastres(
                  piastresFromPounds(limit) - piastresFromPounds(balance),
                );
                legacy = 0;
              } else {
                legacy = 1;
              }
            }
            final Map<String, Object?> values = <String, Object?>{
              'balance': balance,
              'legacy_available': legacy,
              if (acc.containsKey('credit_limit')) 'credit_limit': limit,
            };
            final existing = await txn.queryPounds(
              'accounts',
              columns: ['id'],
              where: 'bank_name = ? AND account_type = ? AND last4 = ?',
              whereArgs: [bankName, accountType, last4],
              limit: 1,
            );
            if (existing.isNotEmpty) {
              // الحساب موجود: بنربطه بالمعاملة وبنلمسهش. رصيده هو الحقيقة الحية
              // (رسايل اتستوردت بعد النسخة)، والاستعادة اللي بترجّع رصيد قديم
              // بتسيب الحركات الجديدة والرصيد بيتناقض معاها. الاستعادة بتعمل
              // الناقص وتضيف المعاملات بس.
              if (acc['id'] is num) {
                restoredAccountIds[(acc['id'] as num).toInt()] =
                    existing.first['id'] as int;
              }
            } else {
              final newAccountId = await txn.insertPounds(
                'accounts',
                <String, Object?>{
                  'bank_name': bankName,
                  'account_type': accountType,
                  'last4': last4,
                  ...values,
                },
              );
              if (acc['id'] is num) {
                restoredAccountIds[(acc['id'] as num).toInt()] = newAccountId;
              }
            }
          }
        }
      }

      if (decoded['transactions'] is List) {
        for (final Object? tx in decoded['transactions'] as List<Object?>) {
          if (tx is Map &&
              tx['title'] != null &&
              tx['type'] != null &&
              tx['amount'] != null &&
              tx['raw_sms'] != null) {
            // المعاملة اللي بتشاور على حساب مش موجود في النسخة **بتتستورد من
            // غير حساب** بدل ما ترمي الاستعادة كلها (قرار صاحب المشروع، ١٩ ديسمبر:
            // الخيار ٢). الصف بيتكتب، والحساب بيفضل غير محدد، وبيظهر في
            // «معاملات من غير حساب»، والرصيد مابيتحركش عليه — الاستعادة
            // مابتلمسش أي رصيد أصلاً.
            final normSms = EgyptSmsParser.normalizeTo123(
              tx['raw_sms'].toString(),
            );
            final senderFromBackup = (tx['source_sender'] ?? '')
                .toString()
                .trim()
                .toLowerCase();
            final receivedAtText =
                (tx['received_at'] ??
                        tx['created_at'] ??
                        DateTime.now().toIso8601String())
                    .toString();
            final backupDedupeKey = (tx['dedupe_key'] ?? '').toString();
            final dup = await txn.queryPounds(
              'transactions',
              columns: ['id'],
              where: backupDedupeKey.isNotEmpty
                  ? 'dedupe_key = ?'
                  : senderFromBackup.isNotEmpty
                  ? 'source_sender = ? AND raw_sms = ? AND received_at = ?'
                  : 'raw_sms = ? AND source_sender IS NULL',
              whereArgs: backupDedupeKey.isNotEmpty
                  ? [backupDedupeKey]
                  : senderFromBackup.isNotEmpty
                  ? [senderFromBackup, normSms, receivedAtText]
                  : [normSms],
              limit: 1,
            );
            if (dup.isEmpty) {
              final generatedDedupeKey = backupDedupeKey.isNotEmpty
                  ? backupDedupeKey
                  : senderFromBackup.isEmpty
                  ? null
                  : '$senderFromBackup|$normSms|'
                        '${(DateTime.tryParse(receivedAtText)?.millisecondsSinceEpoch ?? 0) ~/ 60000}';
              final id = await txn.insertPounds('transactions', {
                'account_id': tx['account_id'] is num
                    ? restoredAccountIds[(tx['account_id'] as num).toInt()]
                    : null,
                'title': tx['title'].toString(),
                'type': tx['type'].toString(),
                'amount': (tx['amount'] as num).toDouble(),
                'category': (tx['category'] ?? 'مصاريف عامة').toString(),
                'raw_sms': normSms,
                'source_sender': senderFromBackup.isEmpty
                    ? null
                    : senderFromBackup,
                'received_at': receivedAtText,
                'dedupe_key': generatedDedupeKey,
                'created_at': (tx['created_at'] ?? receivedAtText).toString(),
                'manual_account_choice': tx['manual_account_choice'] == 1
                    ? 1
                    : 0,
                'sync_balance_excluded': tx['sync_balance_excluded'] == 1
                    ? 1
                    : 0,
                // الحقول اللي كانت بتضيع في الاستعادة قبل 2.0.0. الملفات
                // القديمة مش فيها المفاتيح دي، وnull هو اللي كانت بترجع بيه
                // بالظبط، فالتوافق محفوظ.
                'category_rule': tx['category_rule'],
                'account_tail': tx['account_tail'],
                'counterparty': tx['counterparty'],
                'reference': tx['reference'],
                'keyword_word': tx['keyword_word'],
              }, conflictAlgorithm: ConflictAlgorithm.ignore);
              if (id > 0) restoredCount++;
            }
          }
        }
      }
      // الجداول التانية (2.0.0): الميزانيات، الاشتراكات، الأقساط، التصنيفات
      // المخصصة، قواعد التصنيف، الكلمات، الجداول الاختيارية… الملفات القديمة مش فيها
      // المفتاح ده، فبترجع زي ما كانت.
      if (decoded['tables'] is Map) {
        final Map<dynamic, dynamic> schema = decoded['schema'] is Map
            ? decoded['schema'] as Map
            : <dynamic, dynamic>{};
        for (final MapEntry<dynamic, dynamic> entry
            in (decoded['tables'] as Map).entries) {
          final String table = '${entry.key}';
          final Object? rows = entry.value;
          if (rows is! List ||
              DatabaseService.kBackupExcludedTables.contains(table)) {
            continue;
          }
          final List<Map<String, Object?>> existing = await txn.rawQuery(
            "SELECT name FROM sqlite_master WHERE type = 'table' AND name = ?",
            <Object?>[table],
          );
          if (existing.isEmpty) {
            final Object? ddl = schema[table];
            if (ddl is! String) continue; // جدول مالوش DDL محفوظ: منخمّنش
            await txn.execute(ddl);
          }
          for (final Object? row in rows) {
            if (row is! Map) continue;
            // الصفوف بتتكتب بأعمدتها زي ما اتخزنت (الفلوس قروش في القاعدة)،
            // والصف الموجود بيفوز على صف النسخة: بيانات المستخدم الحالية أصدق.
            final Map<String, Object?> values = <String, Object?>{
              for (final MapEntry<dynamic, dynamic> field in row.entries)
                '${field.key}': field.value,
            };
            await txn.insert(
              table,
              values,
              conflictAlgorithm: ConflictAlgorithm.ignore,
            );
          }
        }
      }

      return restoredCount;
    });
  }

  Future<void> clearAllForTesting() async {
    final db = await database;
    await db.delete('subscription_charges');
    await db.delete('transactions');
    await db.delete('accounts');
    // المسح ده من جوه التطبيق: الجهاز متثبت من زمان والمستخدم بيمسح دلوقتي.
    // فبدل ما العلامة تتمسح (وتبقى زي تثبيت جديد يرجّع الأرشيف)، بتتحرك
    // لوقت المسح: اللي قبله مايرجعش، واللي بعده يتسجل عادي.
    await db.insert('app_meta', <String, Object?>{
      'key': lastInboxImportKey,
      'value': DateTime.now().toIso8601String(),
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  /// عدد الرسايل المحفوظة اللي «مسح كل الرسائل» هيمسحها: المعاملات
  /// والقايمة اللي المحلّل رفضها. بيستخدمه التأكيد عشان يقول الرقم بالظبط.
  Future<int> storedMessageCount() async {
    final db = await database;
    final List<Map<String, Object?>> tx = await db.rawQuery(
      'SELECT COUNT(*) AS n FROM transactions',
    );
    final List<Map<String, Object?>> queued = await db.rawQuery(
      'SELECT COUNT(*) AS n FROM sms_review_queue',
    );
    return ((tx.first['n'] as num?)?.toInt() ?? 0) +
        ((queued.first['n'] as num?)?.toInt() ?? 0);
  }

  /// مسح كل الرسايل المحفوظة: المعاملات وصفوف قايمة المراجعة.
  ///
  /// مابيلمسش الحسابات ولا الأرصدة ولا الخطط ولا الاشتراكات: اللي بيتشال هو
  /// الرسايل اللي اتقريت منها. وبيرجّع عدد الصفوف اللي اتحذفت فعلاً.
  ///
  /// بعد المسح علامة آخر استيراد بتتحرك لوقت المسح — نفس سلوك
  /// `clearAllForTesting` — عشان الأرشيف القديم مايرجعش لوحده مع أول فتح.
  ///
  /// آمن لو اتنادى مرتين: التاني بيلاقي صفر ويرجّع صفر. ومابيشتغلش وسط
  /// استيراد شغّال، عشان مايحصلش نص استيراد قبل المسح ونص بعده.
  /// هل فيه رصيد نقدي مش صفر يتصفّر؟ الصف بيعرض نفسه حتى لو مفيش رسايل.
  Future<bool> hasCashToZero() async {
    final db = await database;
    final List<Map<String, Object?>> rows = await db.rawQuery(
      'SELECT COUNT(*) AS n FROM accounts '
      'WHERE closed_at IS NULL AND balance != 0',
    );
    return ((rows.first['n'] as num?)?.toInt() ?? 0) > 0;
  }

  Future<int> clearAllMessages() async {
    final db = await database;
    return db.transaction((Transaction txn) async {
      final List<Map<String, Object?>> tx = await txn.rawQuery(
        'SELECT COUNT(*) AS n FROM transactions',
      );
      final List<Map<String, Object?>> queued = await txn.rawQuery(
        'SELECT COUNT(*) AS n FROM sms_review_queue',
      );
      final int before =
          ((tx.first['n'] as num?)?.toInt() ?? 0) +
          ((queued.first['n'] as num?)?.toInt() ?? 0);
      final List<Map<String, Object?>> cash = await txn.rawQuery(
        'SELECT COUNT(*) AS n FROM accounts '
        'WHERE closed_at IS NULL AND balance != 0',
      );
      final int cashWithMoney = ((cash.first['n'] as num?)?.toInt() ?? 0);
      if (before == 0 && cashWithMoney == 0) return 0;
      if (before > 0) {
        await txn.delete('transactions');
        await txn.delete('sms_review_queue');
      }
      // الأرصدة النقدية بترجع صفر مع الرسايل. المعاملات كلها في التطبيق جاية
      // من رسالة (استيراد حقيقي أو تاريخي أو محاكي) — مفيش معاملة بيكتبها
      // المستخدم بإيده من الشاشة — فمفيش صف بتاعه بيتمسح مع رسايل مش بتاعته.
      //
      // الكارت بيتصفّر هو كمان: من 1.8.0 `balance` بتاع الكارت هو **اللي
      // عليه** (مديونية)، والمتاح بيتحسب على الشاشة ومابيتخزنش. فصفر معناها
      // «مفيش مديونية» — اللي المستخدم يقصده — مش «مفيش حد متاح».
      //
      // والحساب المقفول تاريخ مابيتصفّرش: رصيده جزء من سجله القديم ومش داخل
      // في رصيده الحالي أصلاً.
      //
      // وعلامة `legacy_available` بتتشال مع التصفير: الرقم اللي كان «حد
      // متاح» بقى صفر، وصف صفر معناها «مفيش مديونية» — نفس اللي المستخدم
      // قصده لما يمسح. لو العلامة فضلت، الكارت كان هيعرض «حد متاح ٠».
      await txn.rawUpdate(
        'UPDATE accounts SET balance = 0, legacy_available = 0 '
        'WHERE closed_at IS NULL',
      );
      await txn.insert('app_meta', <String, Object?>{
        'key': lastInboxImportKey,
        'value': DateTime.now().toIso8601String(),
      }, conflictAlgorithm: ConflictAlgorithm.replace);
      return before;
    });
  }

  Future<SimulatorCleanupPreview> previewSimulatorCleanup() async {
    if (!kShowTestMenu) throw StateError('SMS simulation is disabled');
    return (await database).transaction(_planSimulatorCleanup);
  }

  Future<SimulatorCleanupPreview> _planSimulatorCleanup(Transaction txn) async {
    final rows = await txn.rawQuery(
      'SELECT t.id, t.account_id, p.ever_linked '
      'FROM simulator_transactions p JOIN transactions t ON p.transaction_id = t.id '
      'ORDER BY t.id',
    );
    return SimulatorCleanupPreview([
      for (final row in rows)
        if (row['account_id'] == null && row['ever_linked'] == 0)
          row['id'] as int,
    ], rows.length);
  }

  /// No balances are reviewed or written by cleanup. Require exactly the
  /// reviewed candidates and keep the confirmation valid only for that set.
  Future<int?> applySimulatorCleanup(SimulatorCleanupPreview preview) async {
    if (!kShowTestMenu) throw StateError('SMS simulation is disabled');
    return (await database).transaction((txn) async {
      final current = await _planSimulatorCleanup(txn);
      if (current.ids.isEmpty ||
          current.markedCount != preview.markedCount ||
          !listEquals(current.ids, preview.ids)) {
        return null;
      }
      var removed = 0;
      for (final id in current.ids) {
        removed += await txn.delete(
          'transactions',
          where: 'id = ? AND account_id IS NULL',
          whereArgs: [id],
        );
      }
      return removed;
    });
  }

  /// شكل الحسابات اللي زرعها الاختبار: الذيل، النوع، ورقم البنك على السجل.
  /// المطابقة بالهوية (رقم البنك) مش بالاسم، زي قاعدة الربط.
  static const List<({String tail, String type, int bank})> _seededAccounts =
      <({String tail, String type, int bank})>[
        (tail: '6520', type: 'credit_card', bank: 10), // CIB
        (tail: '4512', type: 'debit_card', bank: 2), // NBE
        (tail: '3091', type: 'bank_account', bank: 1), // Banque Misr
        (tail: '5678', type: 'wallet', bank: 101), // Vodafone Cash
      ];

  /// كل الصفوف اللي زرعها مسار المحاكاة، من غير ما نلمس أي صف تاني.
  ///
  /// العلامة هي جدول `simulator_transactions` نفسه (بيتكتب من مسار المحاكاة
  /// بس)، و`dedupe_key` اللي بيبدأ بـ`simulator|` علامة تانية مستقلة.
  ///
  /// ومعاها الأربعة اللي زرعهم الاختبار: كل واحد بيتحذف بس لو ماعليهوش أي
  /// رسالة حقيقية. أي حساب تاني — أو واحد من الأربعة عليه رسالة حقيقية —
  /// بيتساب زي ما هو وبيتعرض في القايمة بسببه.
  Future<SimulatedCleanupReview> reviewSimulatedTransactions() async {
    final db = await database;
    final List<Map<String, Object?>> rows = await db.rawQueryPounds(
      'SELECT t.id, t.title, t.type, t.amount, t.account_id, '
      'a.bank_name, a.last4 FROM simulator_transactions p '
      'JOIN transactions t ON p.transaction_id = t.id '
      'LEFT JOIN accounts a ON a.id = t.account_id ORDER BY t.id',
      const {'amount'},
    );
    final List<Map<String, Object?>> accounts = await db.queryPounds(
      'accounts',
      orderBy: 'id',
    );
    final List<SeededAccountRow> seeded = <SeededAccountRow>[];
    for (final Map<String, Object?> account in accounts) {
      final String tail = normalizeLast4('${account['last4'] ?? ''}');
      final String type = '${account['account_type'] ?? ''}';
      final int? bank = bankEntryFor('${account['bank_name'] ?? ''}')?.number;
      final bool shapeMatches = _seededAccounts.any(
        (s) => s.tail == tail && s.type == type && s.bank == bank,
      );
      if (!shapeMatches) continue;
      final int realRows = await _realTransactionsOn(db, account['id'] as int);
      final String label =
          '${bankDisplayName('${account['bank_name'] ?? ''}')} • $tail';
      seeded.add(
        SeededAccountRow(
          id: account['id'] as int,
          label: label,
          removable: realRows == 0,
          reason: realRows == 0
              ? 'زرعه الاختبار وماعليهوش رسالة حقيقية — هيتحذف'
              : 'عليه $realRows رسالة حقيقية — هيفضل زي ما هو',
        ),
      );
    }
    return SimulatedCleanupReview(
      rows: <SimulatedRow>[
        for (final Map<String, Object?> row in rows)
          SimulatedRow(
            id: row['id'] as int,
            title: '${row['title'] ?? ''}',
            type: '${row['type'] ?? 'debit'}',
            amount: (row['amount'] as num?)?.toDouble() ?? 0,
            accountId: row['account_id'] as int?,
            accountLabel: row['account_id'] == null
                ? ''
                : '${bankDisplayName('${row['bank_name'] ?? ''}')} • ${row['last4'] ?? ''}',
          ),
      ],
      seededAccounts: seeded,
    );
  }

  /// عدد الصفوف الحقيقية (اللي مش من المحاكاة) على حساب.
  static Future<int> _realTransactionsOn(
    DatabaseExecutor db,
    int accountId,
  ) async {
    final List<Map<String, Object?>> real = await db.rawQuery(
      'SELECT COUNT(*) AS n FROM transactions t WHERE t.account_id = ? '
      'AND t.id NOT IN (SELECT transaction_id FROM simulator_transactions)',
      <Object?>[accountId],
    );
    return (real.first['n'] as num?)?.toInt() ?? 0;
  }

  /// بيحذف معاملات المحاكاة، ويرجّع أثرها على الأرصدة، وبعدها يحذف الأربعة
  /// المزروعين اللي ماعليهمش أي رسالة حقيقية.
  ///
  /// الترتيب مقصود: (١) عكس أثر الرصيد، (٢) حذف صفوف المحاكاة، (٣) الحسابات.
  /// شرط الحساب بيتأكد جوه المعاملة نفسها بعد الحذف، فلو فيه أي صف حقيقي
  /// بيفضل الحساب وبيتبلّغ بيه. أي حساب مش من الأربعة مابيتلمسش خالص.
  ///
  /// حد معروف: لو رسالة المحاكاة كان فيها رصيد مكتوب واتاخد كلقطة، اللي
  /// بيتشال هو أثر المبلغ مش الفرق بين اللقطة والرصيد.
  ///
  /// بيرجّع النتيجة، أو null لو القايمة اتغيّرت بين المراجعة والتنفيذ.
  Future<SimulatedCleanupResult?> applySimulatedTransactionsCleanup(
    SimulatedCleanupReview review,
  ) async {
    final db = await database;
    return db.transaction((Transaction txn) async {
      final List<Map<String, Object?>> rows = await txn.rawQuery(
        'SELECT t.id, t.type, t.amount, t.account_id FROM simulator_transactions p '
        'JOIN transactions t ON p.transaction_id = t.id ORDER BY t.id',
      );
      final List<int> now = <int>[for (final r in rows) r['id'] as int];
      final List<int> reviewed = <int>[for (final r in review.rows) r.id];
      if (now.length != reviewed.length || !listEquals(now, reviewed)) {
        return null;
      }
      for (final Map<String, Object?> row in rows) {
        final int? accountId = row['account_id'] as int?;
        if (accountId == null) continue;
        final int effect = balanceEffectPiastres(
          '${row['type'] ?? 'debit'}',
          row['amount'] as int,
        );
        await shiftBalancePiastres(txn, accountId, -effect);
      }
      var removed = 0;
      for (final int id in reviewed) {
        removed += await txn.delete(
          'transactions',
          where: 'id = ?',
          whereArgs: <Object?>[id],
        );
      }

      final List<SeededAccountRow> outcomes = <SeededAccountRow>[];
      for (final SeededAccountRow account in review.seededAccounts) {
        final List<Map<String, Object?>> still = await txn.queryPounds(
          'accounts',
          columns: <String>['id', 'bank_name', 'last4', 'account_type'],
          where: 'id = ?',
          whereArgs: <Object?>[account.id],
        );
        if (still.isEmpty) {
          outcomes.add(
            SeededAccountRow(
              id: account.id,
              label: account.label,
              removable: true,
              reason: 'اتحذف',
            ),
          );
          continue;
        }
        // الشرط الحقيقي: مفيش ولا صف مش من المحاكاة على الحساب.
        final int realRows = await _realTransactionsOn(txn, account.id);
        if (realRows > 0) {
          outcomes.add(
            SeededAccountRow(
              id: account.id,
              label: account.label,
              removable: false,
              reason: 'عليه $realRows رسالة حقيقية — هيفضل زي ما هو',
            ),
          );
          continue;
        }
        final String tail = normalizeLast4('${still.first['last4'] ?? ''}');
        final String type = '${still.first['account_type'] ?? ''}';
        final int? bank = bankEntryFor('${still.first['bank_name'] ?? ''}')
            ?.number;
        final bool shapeMatches = _seededAccounts.any(
          (s) => s.tail == tail && s.type == type && s.bank == bank,
        );
        if (!shapeMatches) {
          outcomes.add(
            SeededAccountRow(
              id: account.id,
              label: account.label,
              removable: false,
              reason: 'مابقاش مطابق للأربعة — هيفضل زي ما هو',
            ),
          );
          continue;
        }
        await txn.delete(
          'accounts',
          where: 'id = ?',
          whereArgs: <Object?>[account.id],
        );
        outcomes.add(
          SeededAccountRow(
            id: account.id,
            label: account.label,
            removable: true,
            reason: 'اتحذف',
          ),
        );
      }
      return SimulatedCleanupResult(removedRows: removed, accounts: outcomes);
    });
  }

  Future<Map<String, dynamic>> runMandatory1000SmsBenchmark() async {
    // أداة تطوير بس، وبترمي بدل ما تزرع حسابات تجريبية في نسخة release.
    // kShowTestMenu ثابت وقت الترجمة، فالفرع ده بيتشال من نسخة release أصلاً.
    if (!kShowTestMenu) {
      throw StateError('Mandatory 1000-message benchmark is debug-only');
    }
    final stopwatch = Stopwatch()..start();
    const int targetCount = benchmarkMessageCount;
    int parsedValid = 0;
    int filteredOut = 0;
    int savedNew = 0;
    int duplicatesIgnored = 0;

    for (int i = 1; i <= targetCount; i++) {
      final (:sender, body: sms) = benchmarkSmsAt(i);

      final parsed = EgyptSmsParser.parse(sender, sms);
      if (parsed == null) {
        filteredOut++;
        continue;
      }
      parsedValid++;

      final wasSaved = await simulateSms(sender, sms);
      if (wasSaved) {
        savedNew++;
      } else {
        duplicatesIgnored++;
      }
    }

    stopwatch.stop();
    return {
      'total_tested': targetCount,
      'parsed_valid': parsedValid,
      'filtered_out': filteredOut,
      'saved_new': savedNew,
      'duplicates_ignored': duplicatesIgnored,
      'elapsed_ms': stopwatch.elapsedMilliseconds,
    };
  }

  /// أثر المعاملة على رصيد الحساب اللي هي متسجلة عليه: الداخل بيزوّد،
  /// والمصروف بينقص. والحركة اللي المستخدم عاملها «تحويل» بين حساباته مش
  /// معروف منها ناحية الحساب ده لوحده، فبتتساب زي ما هي بدل ما تتخمّن.
  static int balanceEffectPiastres(String type, int amount) {
    if (type == 'credit') return amount;
    if (type == 'transfer') return 0;
    return -amount;
  }

  static double balanceEffectOf(String type, double amount) =>
      poundsFromPiastres(
        balanceEffectPiastres(type, piastresFromPounds(amount)),
      );

  static Future<void> _shiftBalance(
    DatabaseExecutor db,
    int accountId,
    double delta,
  ) => shiftBalancePiastres(db, accountId, piastresFromPounds(delta));

  static Future<void> shiftBalancePiastres(
    DatabaseExecutor db,
    int accountId,
    int delta,
  ) async {
    if (delta == 0) return;
    await db.rawUpdate(
      'UPDATE accounts SET balance = balance + ? WHERE id = ?',
      <Object?>[delta, accountId],
    );
  }

  /// بيكتب الحقول اللي اتغيّرت، وبيحرّك الرصيد معاها.
  ///
  /// المعاملة اللي بتستقر على حساب هي فلوس الحساب ده خدها أو دفعها. كتابة
  /// الصف لوحده كانت بتسيب الحساب على رقم مش شايف المعاملة: الرسالة في القائمة
  /// والحساب زي ما هو. فالأثر القديم بيترجع والأثر الجديد بيتحسب، جوّه نفس
  /// الترانزاكشن اللي بيكتب الصف.
  Future<void> _writeTransactionFields(
    int transactionId,
    Map<String, Object?> values,
  ) async {
    if (values.isEmpty) return;
    final db = await database;
    await db.transaction(
      (txn) => _writeTransactionFieldsIn(txn, transactionId, values),
    );
  }

  Future<void> _writeTransactionFieldsIn(
    Transaction txn,
    int transactionId,
    Map<String, Object?> values,
  ) async {
    final List<Map<String, Object?>> rows = await txn.query(
      'transactions',
      columns: <String>[
        'account_id',
        'type',
        'amount',
        'sync_balance_excluded',
      ],
      where: 'id = ?',
      whereArgs: <Object?>[transactionId],
      limit: 1,
    );
    if (rows.isEmpty) return;
    final Map<String, Object?> row = rows.first;
    final int? oldAccount = row['account_id'] as int?;
    final String oldType = (row['type'] ?? 'debit').toString();
    final int amount = row['amount'] as int;
    final int? newAccount = values.containsKey('account_id')
        ? values['account_id'] as int?
        : oldAccount;
    final String newType = values['type'] == null
        ? oldType
        : values['type'].toString();

    await txn.updatePounds(
      'transactions',
      values,
      where: 'id = ?',
      whereArgs: <Object?>[transactionId],
    );

    final oldExcluded = row['sync_balance_excluded'] == 1;
    final newExcluded =
        (values['sync_balance_excluded'] ?? row['sync_balance_excluded']) == 1;
    final bool accountMoved = oldAccount != newAccount;
    final bool typeMoved = newType != oldType;
    if (!accountMoved && !typeMoved && oldExcluded == newExcluded) return;
    if (oldAccount != null && !oldExcluded) {
      await shiftBalancePiastres(
        txn,
        oldAccount,
        -balanceEffectPiastres(oldType, amount),
      );
    }
    if (newAccount != null && !newExcluded) {
      await shiftBalancePiastres(
        txn,
        newAccount,
        balanceEffectPiastres(newType, amount),
      );
    }
  }

  /// تعديل حقول معاملة واحدة. بيتبعت اللي اتغيّر بس، و`clearAccount` بتفصل
  /// المعاملة عن الحساب. ولمّا الحساب أو النوع يتغيّر، الرصيد بيتحرّك معاهم:
  /// المعاملة اللي على حساب لازم تبان في رصيده.
  Future<void> updateTransactionFields(
    int transactionId, {
    String? type,
    int? accountId,
    bool clearAccount = false,
    String? title,
    String? category,
    bool clearCategoryRule = false,
  }) async {
    final Map<String, Object?> values = <String, Object?>{};
    if (type != null && type.trim().isNotEmpty) values['type'] = type.trim();
    if (clearAccount) {
      values['account_id'] = null;
      values['manual_account_choice'] = 1;
    } else if (accountId != null) {
      values['account_id'] = accountId;
      values['manual_account_choice'] = 1;
    }
    if (title != null && title.trim().isNotEmpty) {
      values['title'] = title.trim();
    }
    if (clearCategoryRule) values['category_rule'] = null;
    if (category != null && category.trim().isNotEmpty) {
      values['category'] = category.trim();
      // تصنيف اختاره المستخدم بإيده، مش قاعدة: الصف ما يفضلش معلّق على
      // قاعدة بتقول إن التصنيف جه منها.
      values['category_rule'] = null;
    }
    await _writeTransactionFields(transactionId, values);
  }

  /// إرجاع معاملة لحالتها قبل التعديل: بيكتب الحقول الأربعة زي ما كانت بالظبط،
  /// بما فيها إنها ترجع «من غير حساب». ده اللي بيخلي «تراجع» يرجّع الصف
  /// والمجاميع، مش الاسم بس.
  Future<void> restoreTransactionFields(
    int transactionId, {
    required String type,
    required String title,
    required String category,
    required int? accountId,
    int? manualAccountChoice,
  }) async {
    await _writeTransactionFields(transactionId, <String, Object?>{
      'type': type,
      'title': title,
      'category': category,
      'account_id': accountId,
      if (manualAccountChoice != null)
        'manual_account_choice': manualAccountChoice,
    });
  }
}
