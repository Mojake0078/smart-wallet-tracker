// جداول التوفير في قايمة أعمدة الفلوس.
//
// `savings_goals` و`savings_deposits` مكتوبين في `ledgerMoneyColumns` من غير
// أي كاتب أو قارئ في الشجرة المدموجة. الاختبار ده بيقول إنهم مش ميتين: لو
// القاعدة القديمة فيها الجدولين (من فرع التوفير)، الترقية بتحوّل أعمدة
// الفلوس للقرش وتقرّب مرة واحدة — ونفس السبب اللي بيخلي التحويل صح هو اللي
// بيخلي غياب الكود مش مؤذي: محدش بيكتب فيهم قبل الترقية بالجنيه.
//
// والتاني بيحرس تحويل أرصدة الكروت (1.8.0): بيشتغل على الجنيه، فبيرفض
// يشتغل على قاعدة بقى رصيدها بالقرش بدل ما يقلب الأرقام.
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/main.dart' show DatabaseService;
import 'package:smart_bank_tracker_egypt/money_storage.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  Future<Database> v19WithSavings() async {
    final Database db = await databaseFactory.openDatabase(
      inMemoryDatabasePath,
      options: OpenDatabaseOptions(
        version: 19,
        onCreate: (db, _) async {
          await db.execute(
            'CREATE TABLE savings_goals ('
            'id INTEGER PRIMARY KEY AUTOINCREMENT, name TEXT NOT NULL, '
            'target REAL NOT NULL, monthly_deposit REAL, '
            'opening_balance REAL)',
          );
          await db.execute(
            'CREATE TABLE savings_deposits ('
            'id INTEGER PRIMARY KEY AUTOINCREMENT, goal_id INTEGER, '
            'amount REAL NOT NULL)',
          );
        },
      ),
    );
    await db.insert('savings_goals', <String, Object?>{
      'name': 'عربية',
      'target': 150000.25,
      'monthly_deposit': 2500.5,
      'opening_balance': 100.0,
    });
    await db.insert('savings_deposits', <String, Object?>{
      'goal_id': 1,
      'amount': 75.555,
    });
    return db;
  }

  test('أعمدة التوفير بتتحول قرش مرة واحدة بالتقريب الصحيح', () async {
    final Database db = await v19WithSavings();
    addTearDown(db.close);

    await migrateLedgerToPiastres(db);

    final Map<String, Object?> goal = (await db.query('savings_goals')).single;
    expect(goal['target'], 15000025);
    expect(goal['monthly_deposit'], 250050);
    expect(goal['opening_balance'], 10000);
    // 75.555 بتتقرب مرة واحدة لـ 7556.
    expect((await db.query('savings_deposits')).single['amount'], 7556);

    // والنوع بقى INTEGER، فقيمة بكسر قرش مابقتش تدخل.
    final List<Map<String, Object?>> info = await db.rawQuery(
      'PRAGMA table_info("savings_deposits")',
    );
    expect(
      info.firstWhere(
        (Map<String, Object?> c) => c['name'] == 'amount',
      )['type'],
      'INTEGER',
    );
    expect(
      () => db.insert('savings_deposits', <String, Object?>{
        'goal_id': 1,
        'amount': 1.5,
      }),
      throwsA(anything),
    );
  });

  test('تحويل أرصدة الكروت بيرفض يشتغل على قاعدة بالقرش', () async {
    final Database db = await databaseFactory.openDatabase(
      inMemoryDatabasePath,
      options: OpenDatabaseOptions(
        version: 20,
        onCreate: (db, _) async {
          await db.execute(
            'CREATE TABLE accounts ('
            'id INTEGER PRIMARY KEY AUTOINCREMENT, bank_name TEXT NOT NULL, '
            'account_type TEXT NOT NULL, last4 TEXT NOT NULL, '
            'balance INTEGER NOT NULL, closed_at TEXT, wallet_number TEXT, '
            'credit_limit INTEGER, statement_day INTEGER, due_day INTEGER, '
            'legacy_available INTEGER NOT NULL DEFAULT 0)',
          );
        },
      ),
    );
    addTearDown(db.close);
    await db.insert('accounts', <String, Object?>{
      'bank_name': 'CIB',
      'account_type': 'credit_card',
      'last4': '6520',
      'balance': 100000,
      'credit_limit': 500000,
    });

    await expectLater(
      DatabaseService.convertCardBalancesToDebt(db),
      throwsA(isA<StateError>()),
    );
    // والرصيد زي ما هو: الرفض قبل أي كتابة.
    expect((await db.query('accounts')).single['balance'], 100000);
  });
}
