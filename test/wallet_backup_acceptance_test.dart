// بوابة قبول النسخة الاحتياطية الكاملة: الأرقام اللي بيكتبها الاختبار هنا هي
// المرجع، مش اللي رجعت من التصدير. النسخة اللي بيطلعها التطبيق بتتقرأ تاني،
// وكل قيمة بتتقارن برقم مكتوب في الملف ده، مش بصف مقروء من نفس القاعدة.
//
// الملف ده مابيستخدمش fixture المصدر: بياخد منه الشكل اللي بيعدّي كل قيود
// المخطط (٣٥ جدول) وبيحطّ فوقه أرقامه هو، عشان يبقى فيه تغطية كاملة وحكم
// مستقل في نفس الوقت.
//
// ZIP النسخة مش مشفّر: اللي بيحفظه لازم يخزّنه في مكان خاص.
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/backup_schema.dart';
import 'package:smart_bank_tracker_egypt/full_wallet_backup.dart';
import 'package:smart_bank_tracker_egypt/main.dart';
import 'package:smart_bank_tracker_egypt/tracks/obligations/store.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'full_wallet_backup_test.dart' as base;

const String at = '2026-12-17T12:00:00.000';
const String photoName = 'invoice-1797508800000.jpg';

Future<DatabaseService> _open(String dir) =>
    DatabaseService.openForTesting(path: '$dir/wallet.db');

Future<void> _createAll(Database raw) async {
  await SqliteObligationsRepository.createBackupSchema(raw);
  for (final String sql in optionalBackupSchemas.values) {
    await raw.execute(sql);
  }
}

Future<int> _count(Database db, String table) async {
  final List<Map<String, Object?>> rows = await db.rawQuery(
    'SELECT COUNT(*) AS c FROM $table',
  );
  return (rows.single['c'] as int?) ?? 0;
}

/// الأرقام اللي الاختبار بيعتبرها الصح. كلها بالقرش.
const int expectedDebit = 4010; // 40.10 جنيه
const int expectedCredit = 10025; // 100.25 جنيه
const int expectedTiny = 99; // 0.99 جنيه، أقل من جنيه
const int expectedNet = expectedCredit - expectedDebit - expectedTiny; // 5916
const int expectedBalance = 100000; // 1,000.00 جنيه
const int expectedGoal = 500000; // 5,000.00 جنيه
const int expectedDeposit = 12345; // 123.45 جنيه
const int expectedAsset = 250000; // 2,500.00 جنيه
const double expectedAssetPounds = 2500.0;
const int expectedPurchase = 150000; // 1,500.00 جنيه

Map<String, Map<String, Object?>> _ledger(String photoPath) {
  final Map<String, Map<String, Object?>> data = base.fixture(photoPath);
  data['accounts'] = <String, Object?>{
    ...data['accounts']!,
    'balance': expectedBalance,
  };
  data['transactions'] = <String, Object?>{
    ...data['transactions']!,
    'amount': -expectedDebit,
  };
  return data;
}

List<Map<String, Object?>> _extraTransactions() => <Map<String, Object?>>[
  <String, Object?>{
    'id': 9001,
    'account_id': 7,
    'title': 'دفعة داخلة',
    'type': 'credit',
    'amount': expectedCredit,
    'category': 'salary',
    'raw_sms': 'رسالة تجريبية',
    'source_sender': 'CIB',
    'received_at': at,
    'dedupe_key': 'acc-credit-9001',
    'created_at': at,
  },
  <String, Object?>{
    'id': 9002,
    'account_id': 7,
    'title': 'مصروف صغير',
    'type': 'debit',
    'amount': -expectedTiny,
    'category': 'food',
    'raw_sms': 'رسالة تجريبية',
    'source_sender': 'CIB',
    'received_at': at,
    'dedupe_key': 'acc-tiny-9002',
    'created_at': at,
  },
];

void main() {
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  late Directory root;
  setUp(() => root = Directory.systemTemp.createTempSync('wallet_acceptance_'));
  tearDown(() => root.deleteSync(recursive: true));

  test('النسخة الكاملة ترجع بنفس الأرقام اللي كتبها الاختبار، مش باللي خرج من التصدير', () async {
    final String sourceDir = '${root.path}/source';
    Directory(sourceDir).createSync();
    final DatabaseService db = await _open(sourceDir);
    final Database raw = await db.database;
    await _createAll(raw);

    final Directory folder = Directory('$sourceDir/ora_wealth_invoices')
      ..createSync();
    final File photo = File('${folder.path}/$photoName');
    final Uint8List image = File('test/fixtures/backup_invoice_photo.jpg')
        .readAsBytesSync();
    photo.writeAsBytesSync(image);

    final Map<String, Map<String, Object?>> data = _ledger(photo.path);
    expect(
      data.keys.toSet(),
      coveredBackupTables.toSet(),
      reason: 'التغطية لازم تكون كل الجداول المسجّلة',
    );
    for (final MapEntry<String, Map<String, Object?>> entry in data.entries) {
      await raw.insert(entry.key, entry.value);
    }
    for (final Map<String, Object?> row in _extraTransactions()) {
      await raw.insert('transactions', row);
    }
    await raw.insert('savings_goals', <String, Object?>{
      'id': 41,
      'name': 'هدف الاختبار',
      'kind': 'custom',
      'target': expectedGoal,
      'monthly_deposit': expectedDeposit,
      'deposit_day': 1,
      'opening_balance': 0,
      'archived': 0,
      'created_at': at,
    });
    await raw.insert('ora_wealth_assets', <String, Object?>{
      'id': 51,
      'kind': 'cash',
      'name': 'أصل الاختبار',
      'value_egp': expectedAssetPounds,
      'created_at': at,
    });

    final Map<String, int> countsBefore = <String, int>{
      for (final String table in coveredBackupTables)
        table: await _count(raw, table),
    };
    final Uint8List archive = await exportWalletArchive(raw, sourceDir);
    expect(archive, isNotEmpty);

    // تثبيت جديد: القاعدة وصور الفواتير بيتشالوا خالص.
    await db.closeForTesting();
    File('$sourceDir/wallet.db').deleteSync();
    folder.deleteSync(recursive: true);

    final String targetDir = '${root.path}/fresh_install';
    Directory(targetDir).createSync();
    final DatabaseService fresh = await _open(targetDir);
    addTearDown(fresh.closeForTesting);
    final Database target = await fresh.database;
    await _createAll(target);

    final int restored = await restoreWalletArchive(
      target,
      targetDir,
      archive,
      createObligations: SqliteObligationsRepository.createBackupSchema,
    );
    expect(restored, greaterThan(0));

    // ١) الأرقام نفسها، صفًا صفًا، من غير مقارنة بقاعدة المصدر.
    final List<Map<String, Object?>> txs = await target.query(
      'transactions',
      orderBy: 'id',
    );
    expect(txs.map((Map<String, Object?> r) => r['amount']).toList(), <Object?>[
      -expectedDebit,
      expectedCredit,
      -expectedTiny,
    ]);
    final int sum = txs.fold<int>(
      0,
      (int acc, Map<String, Object?> r) => acc + (r['amount']! as int),
    );
    expect(sum, expectedNet, reason: 'الصافي = 10025 - 4010 - 99');

    final List<Map<String, Object?>> accountRows = await target.query(
      'accounts',
    );
    expect(
      accountRows.length,
      1,
      reason: 'حساب واحد بس بعد الاسترجاع: $accountRows',
    );
    final Map<String, Object?> account = accountRows.single;
    expect(account['balance'], expectedBalance);
    expect(account['balance'], isA<int>());

    final Map<String, Object?> goal = (await target.query(
      'savings_goals',
      where: 'id = ?',
      whereArgs: <Object?>[41],
    )).single;
    expect(goal['target'], expectedGoal);
    expect(goal['monthly_deposit'], expectedDeposit);

    // ora_wealth_assets بيخزّن بالجنيه (REAL) في المخزن الحالي، فبيتساب على حاله.
    final Map<String, Object?> asset = (await target.query(
      'ora_wealth_assets',
      where: 'id = ?',
      whereArgs: <Object?>[51],
    )).single;
    expect(asset['value_egp'], expectedAssetPounds);

    // ٢) الصورة نفس بايتات المصدر، في مجلد التثبيت الجديد.
    final File restoredPhoto = File(
      '$targetDir/ora_wealth_invoices/$photoName',
    );
    expect(restoredPhoto.existsSync(), isTrue);
    expect(restoredPhoto.readAsBytesSync(), image);

    // ٣) كل جدول مسجّل رجع بعدد صفوفه الأصلي، مش أكبر من صفر وخلاص.
    for (final String table in coveredBackupTables) {
      expect(
        await _count(target, table),
        countsBefore[table],
        reason: 'عدد صفوف $table بعد الاسترجاع',
      );
    }

    // ٤) الاسترجاع التاني لنفس الملف مايزوّدش حاجة.
    final int before = await _count(target, 'transactions');
    await restoreWalletArchive(
      target,
      targetDir,
      archive,
      createObligations: SqliteObligationsRepository.createBackupSchema,
    );
    final int after = await _count(target, 'transactions');
    expect(after, before);
  });

  test('نسخة من عصر الجنيه (v19) بتنزل في المخطط الجديد بالقرش', () async {
    final String dir = '${root.path}/v19_target';
    Directory(dir).createSync();
    final DatabaseService db = await _open(dir);
    addTearDown(db.closeForTesting);
    final Database raw = await db.database;
    await _createAll(raw);

    // نسخة قديمة: القيم بالجنيه، والقاعدة الهدف بالمخطط النهائي.
    final Map<String, dynamic> snapshot = <String, dynamic>{
      'app': 'SmartBankTrackerEgypt',
      'backup_format': walletBackupFormat,
      'money_unit': 'EGP_POUNDS',
      'card_balance_model': 'debt',
      'created_at': at,
      'database_schema': (await raw.rawQuery('PRAGMA user_version'))
          .single
          .values
          .first,
      'tables': <String, dynamic>{
        for (final String table in coveredBackupTables) table: <dynamic>[],
      },
      'sequences': <String, dynamic>{},
    };
    (snapshot['tables'] as Map<String, dynamic>)['accounts'] = <dynamic>[
      <String, dynamic>{
        'id': 7,
        'bank_name': 'CIB',
        'account_type': 'credit_card',
        'last4': '1234',
        'balance': -1.0,
        'credit_limit': 1200.05,
        'statement_day': 12,
        'due_day': 28,
        'wallet_number': '01000000000',
        'closed_at': at,
        'legacy_available': 1,
      },
    ];
    (snapshot['tables'] as Map<String, dynamic>)['transactions'] = <dynamic>[
      <String, dynamic>{
        'id': 16,
        'account_id': 7,
        'title': 'دفعة داخلة',
        'type': 'credit',
        'amount': 100.25,
        'category': 'salary',
        'raw_sms': 'رسالة تجريبية',
        'source_sender': 'CIB',
        'received_at': at,
        'dedupe_key': 'v19-credit',
        'created_at': at,
        'manual_account_choice': 0,
        'sync_balance_excluded': 0,
        'category_rule': null,
        'account_tail': null,
        'counterparty': null,
        'reference': null,
        'keyword_word': null,
      },
      <String, dynamic>{
        'id': 17,
        'account_id': 7,
        'title': 'مرتجع',
        'type': 'debit',
        'amount': -12.34,
        'category': 'food',
        'raw_sms': 'رسالة تجريبية',
        'source_sender': 'CIB',
        'received_at': at,
        'dedupe_key': 'v19-negative',
        'created_at': at,
        'manual_account_choice': 0,
        'sync_balance_excluded': 0,
        'category_rule': null,
        'account_tail': null,
        'counterparty': null,
        'reference': null,
        'keyword_word': null,
      },
    ];

    final int restored = await restoreWalletSnapshot(
      raw,
      dir,
      jsonDecode(jsonEncode(snapshot)) as Map<String, dynamic>,
      createObligations: SqliteObligationsRepository.createBackupSchema,
    );
    expect(restored, greaterThan(0));

    final List<Map<String, Object?>> txs = await raw.query(
      'transactions',
      orderBy: 'id',
    );
    expect(txs.map((Map<String, Object?> r) => r['amount']).toList(), <Object?>[
      10025,
      -1234,
    ], reason: '100.25 جنيه = 10025 قرش، و -12.34 = -1234');
    for (final Map<String, Object?> row in txs) {
      expect(row['amount'], isA<int>());
    }
    final Map<String, Object?> account = (await raw.query('accounts')).single;
    expect(account['credit_limit'], 120005);
  });

  test('صف مختلف في الهدف بيوقف الاسترجاع ويسيبه زي ما هو', () async {
    final String sourceDir = '${root.path}/conflict_source';
    Directory(sourceDir).createSync();
    final DatabaseService source = await _open(sourceDir);
    final Database sourceRaw = await source.database;
    await _createAll(sourceRaw);
    final Directory folder = Directory('$sourceDir/ora_wealth_invoices')
      ..createSync();
    final File photo = File('${folder.path}/$photoName')
      ..writeAsBytesSync(
        File('test/fixtures/backup_invoice_photo.jpg').readAsBytesSync(),
      );
    final Map<String, Map<String, Object?>> data = _ledger(photo.path);
    for (final MapEntry<String, Map<String, Object?>> entry in data.entries) {
      await sourceRaw.insert(entry.key, entry.value);
    }
    final Uint8List archive = await exportWalletArchive(sourceRaw, sourceDir);
    await source.closeForTesting();

    final String targetDir = '${root.path}/conflict_target';
    Directory(targetDir).createSync();
    final DatabaseService target = await _open(targetDir);
    addTearDown(target.closeForTesting);
    final Database targetRaw = await target.database;
    await _createAll(targetRaw);
    await targetRaw.insert('accounts', <String, Object?>{
      ...data['accounts']!,
      'balance': 777,
    });
    final List<Map<String, Object?>> before = await targetRaw.query('accounts');

    await expectLater(
      restoreWalletArchive(
        targetRaw,
        targetDir,
        archive,
        createObligations: SqliteObligationsRepository.createBackupSchema,
      ),
      throwsA(anything),
    );
    final List<Map<String, Object?>> after = await targetRaw.query('accounts');
    expect(after, before, reason: 'الاسترجاع الفاشل مايلمسش الهدف');
    expect(await _count(targetRaw, 'transactions'), 0);
  });
}
