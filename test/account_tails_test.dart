// كتابات الحساب: بتتحفظ كلها، والمطابقة بتستخدمها كلها، والترقية بتعبّيها من
// العمود القديم.
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/main.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'db_isolation.dart';

Future<List<String>> _tailsFor(DatabaseService db, int accountId) async {
  final List<Map<String, Object?>> rows = await (await db.database).query(
    'account_tails',
    columns: <String>['tail'],
    where: 'account_id = ?',
    whereArgs: <Object?>[accountId],
    orderBy: 'id',
  );
  return <String>[
    for (final Map<String, Object?> row in rows) '${row['tail']}',
  ];
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;
  setUpAll(isolateTestDatabases);

  test(
    'every writing is stored, and the first one stays in the old column',
    () async {
      final db = DatabaseService.instance;
      await db.clearAllForTesting();
      await db.addAccount(
        bankName: 'CIB',
        accountType: 'credit_card',
        last4: '6520',
        initialBalance: 0,
        tails: <String>['6520', 'x520', '520'],
      );
      final Map<String, dynamic> account = (await db.getAccounts()).single;
      expect(account['last4'], '6520');
      expect(await _tailsFor(db, account['id'] as int), <String>[
        '6520',
        'X520',
        '520',
      ]);
    },
  );

  test(
    'writing the account again adds to its writings instead of replacing',
    () async {
      final db = DatabaseService.instance;
      await db.clearAllForTesting();
      await db.addAccount(
        bankName: 'CIB',
        accountType: 'credit_card',
        last4: '6520',
        initialBalance: 0,
        tails: <String>['6520', 'X520'],
      );
      await db.addAccount(
        bankName: 'CIB',
        accountType: 'credit_card',
        last4: '6520',
        initialBalance: 0,
        tails: <String>['6520', 'X520', '4411'],
      );
      final Map<String, dynamic> account = (await db.getAccounts()).single;
      expect(await _tailsFor(db, account['id'] as int), <String>[
        '6520',
        'X520',
        '4411',
      ]);
    },
  );

  test(
    'a message written with a mask links through the extra writing',
    () async {
      final db = DatabaseService.instance;
      await db.clearAllForTesting();
      await db.addAccount(
        bankName: 'CIB',
        accountType: 'credit_card',
        last4: '6520',
        initialBalance: 0,
        tails: <String>['6520', 'x520'],
      );
      // الرسالة بتكتب الحساب «x520»: من غير الكتابة التانية دي مكانت هتفضل
      // من غير ربط.
      final Map<String, Object?>? match =
          await DatabaseService.matchAccountForSms(
            'CIB',
            'تم خصم 250.00 جم من بطاقتك رقم x520 عند CARREFOUR يوم 10/12/2026.',
          );
      expect(match, isNotNull);
      expect(match!['last4'], '6520');
    },
  );

  test(
    'a full four digit message never lands on a three digit writing',
    () async {
      final db = DatabaseService.instance;
      await db.clearAllForTesting();
      await db.addAccount(
        bankName: 'CIB',
        accountType: 'credit_card',
        last4: '4411',
        initialBalance: 0,
        tails: <String>['4411', '520'],
      );
      // رسالة كتبت الأربعة كاملين مالهاش علاقة بكتابة من تلات خانات.
      final Map<String, Object?>? match =
          await DatabaseService.matchAccountForSms(
            'CIB',
            'تم خصم 250.00 جم من بطاقتك رقم 6520 عند CARREFOUR يوم 10/12/2026.',
          );
      expect(match, isNull);
    },
  );

  test('the upgrade fills the new table from the old column', () async {
    final Database db = await databaseFactory.openDatabase(
      inMemoryDatabasePath,
      options: OpenDatabaseOptions(
        version: 15,
        onCreate: (Database db, int version) async {
          await db.execute('''
            CREATE TABLE accounts (
              id INTEGER PRIMARY KEY AUTOINCREMENT,
              bank_name TEXT NOT NULL,
              account_type TEXT NOT NULL,
              last4 TEXT NOT NULL,
              balance REAL NOT NULL,
              closed_at TEXT
            )
          ''');
        },
      ),
    );
    await db.insert('accounts', <String, Object?>{
      'bank_name': 'CIB',
      'account_type': 'credit_card',
      'last4': '6520',
      'balance': 0,
    });
    await DatabaseService.createAccountTails(db);
    await DatabaseService.backfillAccountTails(db);
    final List<Map<String, Object?>> rows = await db.query(
      'account_tails',
      orderBy: 'id',
    );
    expect(rows, hasLength(1));
    expect(rows.single['tail'], '6520');
    await db.close();
  });
}
