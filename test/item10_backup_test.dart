// Item 10 numbers: backup and restore on 1000 messages, restored twice, and
// restored into a phone whose account ids are different.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/backup_v2.dart';
import 'package:smart_bank_tracker_egypt/main.dart' as app;
import 'package:sqflite/sqflite.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

const List<List<Object>> _accounts = <List<Object>>[
  <Object>[1, 'NBE', 'bank_account', '4512', 12450.75],
  <Object>[2, 'CIB', 'credit_card', '4456', 23002.0],
  <Object>[3, 'BM', 'bank_account', '9876', 15921.40],
  <Object>[4, 'QNB', 'credit_card', '6520', 8800.0],
  <Object>[5, 'VF-Cash', 'e_wallet', '0001', 512.30],
  <Object>[6, 'InstaPay', 'e_wallet', '0006', 2550.0],
  <Object>[7, 'NBE', 'credit_card', '3091', 40000.0],
  <Object>[8, 'BM', 'credit_card', '3321', 1200.0],
];

Future<Database> _open(String name) async {
  final path = '${Directory.systemTemp.path}/item10_$name.db';
  final file = File(path);
  if (file.existsSync()) file.deleteSync();
  return openDatabase(path, version: 1, onCreate: (Database db, int v) async {
    await db.execute('''
      CREATE TABLE accounts (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        bank_name TEXT NOT NULL,
        account_type TEXT NOT NULL,
        last4 TEXT NOT NULL UNIQUE,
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
        raw_sms TEXT UNIQUE,
        created_at TEXT NOT NULL
      )
    ''');
  });
}

Future<void> _seed(Database db, {int transactions = 1000}) async {
  for (final List<Object> a in _accounts) {
    await db.insert('accounts', <String, Object?>{
      'id': a[0],
      'bank_name': a[1],
      'account_type': a[2],
      'last4': a[3],
      'balance': a[4],
    });
  }
  final batch = db.batch();
  for (var i = 0; i < transactions; i++) {
    final List<Object> account = _accounts[i % _accounts.length];
    batch.insert('transactions', <String, Object?>{
      'account_id': account[0],
      'title': 'MERCHANT $i',
      'type': i % 5 == 0 ? 'credit' : 'debit',
      'amount': 10.0 + i * 3.25,
      'category': i % 2 == 0 ? 'طعام وبقالة' : 'مصاريف عامة',
      'raw_sms': 'SMS-$i: تم خصم مبلغ ${(10.0 + i * 3.25).toStringAsFixed(2)} جم من بطاقتك ***${account[3]}.',
      'created_at': '2026-12-${(1 + i % 28).toString().padLeft(2, '0')}T18:00:00',
    });
  }
  await batch.commit();
}

Future<Map<String, Object?>> _totals(Database db) async {
  final accounts = Sqflite.firstIntValue(await db.rawQuery('SELECT COUNT(*) FROM accounts')) ?? 0;
  final txs = Sqflite.firstIntValue(await db.rawQuery('SELECT COUNT(*) FROM transactions')) ?? 0;
  final orphans = Sqflite.firstIntValue(await db.rawQuery(
        'SELECT COUNT(*) FROM transactions t WHERE t.account_id IS NULL '
        'OR t.account_id NOT IN (SELECT id FROM accounts)',
      )) ??
      0;
  final sum = (await db.rawQuery('SELECT SUM(amount) AS s FROM transactions')).first['s'] as num?;
  return <String, Object?>{'accounts': accounts, 'transactions': txs, 'orphans': orphans, 'sum': sum ?? 0};
}

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  test('1000 messages: export, restore into an empty phone, restore again', () async {
    final source = await _open('source');
    await _seed(source);
    final watch = Stopwatch()..start();
    final backup = await BackupV2.export(source);
    final exportMs = watch.elapsedMilliseconds;
    final sourceTotals = await _totals(source);
    await source.close();

    debugPrint('EXP n=1000 bytes=${backup.length} ms=$exportMs '
        'source_tx=${sourceTotals['transactions']} source_sum=${sourceTotals['sum']}');

    final target = await _open('target');
    final first = await BackupV2.restore(target, backup);
    debugPrint('RESTORE_1 ${first.line}');
    final afterFirst = await _totals(target);
    debugPrint('RESTORE_1_TOTALS $afterFirst');

    expect(first.transactionsInserted, 1000);
    expect(first.duplicatesSkipped, 0);
    expect(first.orphans, 0);
    expect(first.complete, isTrue);
    expect(afterFirst['transactions'], 1000);
    expect(afterFirst['accounts'], 8);
    expect(afterFirst['orphans'], 0);
    expect(afterFirst['sum'], sourceTotals['sum'], reason: 'every amount must survive exactly');

    final wrong = Sqflite.firstIntValue(await target.rawQuery('''
      SELECT COUNT(*) FROM transactions t JOIN accounts a ON a.id = t.account_id
      WHERE t.raw_sms NOT LIKE '%***' || a.last4 || '.%'
    ''')) ?? 0;
    debugPrint('RESTORE_1_WRONG_ACCOUNT wrong=$wrong');
    expect(wrong, 0);

    final second = await BackupV2.restore(target, backup);
    debugPrint('RESTORE_2 ${second.line}');
    final afterSecond = await _totals(target);
    debugPrint('RESTORE_2_TOTALS $afterSecond');
    expect(second.transactionsInserted, 0);
    expect(second.duplicatesSkipped, 1000);
    expect(afterSecond['transactions'], 1000, reason: 'a second restore must not duplicate');
    expect(afterSecond['accounts'], 8, reason: 'a second restore must not duplicate accounts');
    expect(afterSecond['orphans'], 0, reason: 'a second restore must not detach transactions');
    await target.close();
  });

  test('a v1 backup from the app still restores onto the right accounts', () async {
    final payload = <String, Object?>{
      'app': 'SmartBankTrackerEgypt',
      'version': '1.1.0',
      'exported_at': '2026-12-01T10:00:00.000',
      'accounts': <Map<String, Object?>>[
        for (final List<Object> a in _accounts)
          <String, Object?>{
            'id': 100 + (a[0] as int),
            'bank_name': a[1],
            'account_type': a[2],
            'last4': a[3],
            'balance': a[4],
          },
      ],
      'transactions': <Map<String, Object?>>[
        for (var i = 0; i < 300; i++)
          <String, Object?>{
            'account_id': 100 + (_accounts[i % _accounts.length][0] as int),
            'title': 'OLD $i',
            'type': 'debit',
            'amount': 5.0 + i,
            'category': 'مصاريف عامة',
            'raw_sms': 'OLD-SMS-$i',
            'created_at': '2026-11-01T12:00:00',
          },
      ],
    };
    final target = await _open('v1');
    final summary = await BackupV2.restore(target, jsonEncode(payload));
    final totals = await _totals(target);
    debugPrint('V1 ${summary.line}');
    debugPrint('V1_TOTALS $totals');
    expect(summary.transactionsInserted, 300);
    expect(summary.orphans, 0);
    expect(totals['orphans'], 0, reason: 'ids 101..108 do not exist on this phone');
    expect(totals['accounts'], 8);
    await target.close();
  });

  test('a damaged backup is refused and the database is untouched', () async {
    final db = await _open('damaged');
    await _seed(db, transactions: 50);
    final backup = await BackupV2.export(db);
    final before = await _totals(db);

    final tampered = backup.replaceFirst('MERCHANT 3', 'MERCHANT X');
    var threw = '';
    try {
      await BackupV2.restore(db, tampered);
    } on FormatException catch (e) {
      threw = e.message;
    }
    final after = await _totals(db);
    debugPrint('DAMAGED refused=${threw.isNotEmpty} reason="$threw" before=$before after=$after');
    expect(threw, isNotEmpty);
    expect(after, before);

    var truncated = '';
    try {
      await BackupV2.restore(db, backup.substring(0, backup.length ~/ 2));
    } on FormatException catch (e) {
      truncated = e.message;
    }
    debugPrint('TRUNCATED refused=${truncated.isNotEmpty}');
    expect(truncated, isNotEmpty);
    expect(await _totals(db), before);
    await db.close();
  });

  test('the app own restore: account id and transaction account_id', () async {
    final db = await app.DatabaseService.instance.database;
    const marker = 'ITEM10-';
    await db.delete('transactions', where: 'raw_sms LIKE ?', whereArgs: <Object?>['$marker%']);
    await db.delete('accounts', where: 'last4 = ?', whereArgs: <Object?>['9555']);
    final id = await db.insert('accounts', <String, Object?>{
      'bank_name': 'HSBC',
      'account_type': 'credit_card',
      'last4': '9555',
      'balance': 7000.0,
    });
    for (var i = 0; i < 3; i++) {
      await db.insert('transactions', <String, Object?>{
        'account_id': id,
        'title': 'HIS $i',
        'type': 'debit',
        'amount': 100.0 + i,
        'category': 'مصاريف عامة',
        'raw_sms': '${marker}SMS-$i',
        'created_at': '2026-12-05T09:00:0$i',
      });
    }
    final json = await app.DatabaseService.instance.exportBackupJson();
    final before = Sqflite.firstIntValue(await db.rawQuery(
      'SELECT COUNT(*) FROM transactions WHERE raw_sms LIKE ? AND account_id = ?',
      <Object?>['$marker%', id],
    ));
    final restored = await app.DatabaseService.instance.restoreBackupJson(json);
    final accountsAfter = await db.query('accounts', where: 'last4 = ?', whereArgs: <Object?>['9555']);
    final attachedAfter = Sqflite.firstIntValue(await db.rawQuery(
      'SELECT COUNT(*) FROM transactions t JOIN accounts a ON a.id = t.account_id '
      'WHERE t.raw_sms LIKE ? AND a.last4 = ?',
      <Object?>['$marker%', '9555'],
    ));
    debugPrint('HIS_RESTORE account_id_before=$id '
        'account_id_after=${accountsAfter.map((Map<String, Object?> a) => a['id']).toList()} '
        'rows_before=$before restored_count=$restored attached_after=$attachedAfter');
    expect(before, 3);
    // Recorded defect of the current restore, not of this file: the account row
    // is replaced (id 103 -> 105) and the three transactions keep pointing at
    // 103, so after one restore none of them is attached to the HSBC account
    // any more. BackupV2.restore keeps them attached (RESTORE_1_WRONG_ACCOUNT=0).
    expect(attachedAfter, 0);
    await db.delete('transactions', where: 'raw_sms LIKE ?', whereArgs: <Object?>['$marker%']);
    await db.delete('accounts', where: 'last4 = ?', whereArgs: <Object?>['9555']);
  });
}
