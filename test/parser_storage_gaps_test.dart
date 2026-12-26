// البنود المفتوحة أو الجزئية في التحليل والتخزين والاستيراد، كل اختبار باسم بنده.
//
// ٢٥ب: الاستعادة التانية مابتحركش رصيد حساب موجود (كانت بترجّعه لقيمة النسخة).
// ٢٨ب: ملف v1 بيتفتح على الإصدار الحالي من مسار التطبيق نفسه، بكل سلسلة الترقيات،
//      والصفوف والأرصدة زي ما هي — مش `migrateV1ToV2` لوحدها.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/main.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'db_isolation.dart';

/// المخطط الأول كما كان: حساب وحركة، من غير أي عمود من اللي اتضاف بعد كده.
Future<void> _createV1(String path) async {
  final Database db = await databaseFactory.openDatabase(
    path,
    options: OpenDatabaseOptions(
      version: 1,
      onCreate: (Database db, int version) async {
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
          CREATE TABLE transactions (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            account_id INTEGER,
            title TEXT NOT NULL,
            type TEXT NOT NULL,
            amount REAL NOT NULL,
            category TEXT NOT NULL,
            raw_sms TEXT NOT NULL,
            created_at TEXT NOT NULL
          )
        ''');
        await db.insert('accounts', <String, Object?>{
          'id': 12,
          'bank_name': 'NBE',
          'account_type': 'bank_account',
          'last4': '1234',
          'balance': 4321.75,
        });
        await db.insert('transactions', <String, Object?>{
          'id': 34,
          'account_id': 12,
          'title': 'CARREFOUR',
          'type': 'debit',
          'amount': 100.0,
          'category': 'طعام وبقالة',
          'raw_sms': 'legacy sms',
          'created_at': '2026-12-01T10:30:00.000',
        });
      },
    ),
  );
  await db.close();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;
  setUpAll(isolateTestDatabases);

  test(
    '28b: a version 1 file opens at the current version through the app path, '
    'and every row and balance survives the whole chain',
    () async {
      final Directory dir = await Directory.systemTemp.createTemp('swt_v1_');
      addTearDown(() => dir.delete(recursive: true));
      final String path = '${dir.path}/smart_wallet_egypt_approved.db';
      await _createV1(path);

      final DatabaseService service = await DatabaseService.openForTesting(
        path: path,
      );
      addTearDown(service.closeForTesting);

      final Database db = await service.database;
      final int version =
          (await db.rawQuery('PRAGMA user_version')).first.values.first! as int;
      expect(
        version,
        greaterThan(1),
        reason: 'الملف لازم يكون اتطوّر للإصدار الحالي، مش فضل على ١',
      );

      final List<Map<String, Object?>> accounts = await service.getAccounts();
      expect(
        accounts,
        hasLength(1),
        reason: 'الحساب القديم مايتفقدش في الترقية',
      );
      expect(accounts.single['bank_name'], 'NBE');
      expect(
        (accounts.single['balance'] as num).toDouble(),
        4321.75,
        reason: 'الرصيد مايتحركش أثناء أي ترقية',
      );

      final List<Map<String, dynamic>> rows = await service.getTransactions();
      expect(rows, hasLength(1), reason: 'الحركة القديمة مايتفقدش');
      expect(rows.single['title'], 'CARREFOUR');
      expect((rows.single['amount'] as num).toDouble(), 100.0);

      // الأعمدة والجداول اللي الترقيات ضفتها: لو أي ترقية اتخطّت، واحد منهم هيغيب.
      final Set<String> columns = <String>{
        for (final Map<String, Object?> c in await db.rawQuery(
          'PRAGMA table_info(transactions)',
        ))
          c['name']! as String,
      };
      expect(columns, contains('received_at'));
      expect(columns, contains('dedupe_key'));
      expect(columns, contains('manual_account_choice'));
      expect(columns, contains('sync_balance_excluded'));
      final Set<String> accountColumns = <String>{
        for (final Map<String, Object?> c in await db.rawQuery(
          'PRAGMA table_info(accounts)',
        ))
          c['name']! as String,
      };
      expect(accountColumns, contains('closed_at'));
      expect(accountColumns, contains('wallet_number'));
    },
  );

  test('25b: restoring the same backup a second time does not move the balance '
      'of an account that already exists', () async {
    final DatabaseService source = await DatabaseService.openForTesting();
    addTearDown(source.closeForTesting);
    await source.createAccount(
      bankName: 'NBE',
      accountType: 'bank_account',
      last4: '1234',
      initialBalance: 1000,
    );
    expect(
      await source.processIncomingSms(
        'NBE',
        'تم خصم مبلغ 100.00 جم من حسابك ***1234 لدى CARREFOUR. رصيدك الحالي 900.00 جم',
        receivedAt: DateTime.utc(2026, 12, 10, 13),
      ),
      isTrue,
    );
    // The old additive account/transaction format keeps its behavior.
    // Complete snapshots refuse conflicts rather than merging ledgers.
    final snapshot =
        jsonDecode(await source.exportBackupJson()) as Map<String, dynamic>;
    final String backup = jsonEncode({
      'app': 'SmartBankTrackerEgypt',
      'version': '1.1.0',
      'card_balance_model': 'debt',
      'accounts': snapshot['accounts'],
      'transactions': snapshot['transactions'],
    });

    final DatabaseService target = await DatabaseService.openForTesting();
    addTearDown(target.closeForTesting);
    expect(await target.restoreBackupJson(backup), 1);
    final double afterFirst =
        ((await target.getAccounts()).single['balance'] as num).toDouble();

    // حركة جديدة بعد النسخة: الرصيد بقى قيمة أحدث من اللي في الملف.
    expect(
      await target.processIncomingSms(
        'NBE',
        'تم خصم مبلغ 50.00 جم من حسابك ***1234 لدى BIM. رصيدك الحالي 850.00 جم',
        receivedAt: DateTime.utc(2026, 12, 11, 9),
      ),
      isTrue,
    );
    final double afterNewImport =
        ((await target.getAccounts()).single['balance'] as num).toDouble();
    expect(
      afterNewImport,
      isNot(afterFirst),
      reason:
          'الحركة الجديدة لازم تكون حرّكت الرصيد، وإلا الاختبار مش بيقيس حاجة',
    );

    // نفس النسخة تاني: مفيش معاملة جديدة، والرصيد مايرجعش لورا.
    expect(await target.restoreBackupJson(backup), 0);
    final double afterSecondRestore =
        ((await target.getAccounts()).single['balance'] as num).toDouble();
    expect(
      afterSecondRestore,
      afterNewImport,
      reason: 'الاستعادة التانية بترجّع رصيد النسخة القديمة وتسيبه متناقض مع الحركات',
    );
    expect(await target.getTransactions(), hasLength(2));
  });
}
