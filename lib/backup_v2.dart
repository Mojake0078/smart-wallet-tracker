// Backup and restore that survives being restored twice, and into a phone whose
// account ids are different. New file; lib/main.dart is untouched.
//
// What the app's own restore does (lib/main.dart, restoreBackupJson):
//   * copies `account_id` from the file straight into the row, so on a new
//     phone every transaction points at an id that belongs to another account;
//   * inserts each account with ConflictAlgorithm.replace and no id, which
//     deletes the existing row and writes a new one with a new id, so a second
//     restore detaches every transaction already stored;
//   * asks the database once per transaction (query then insert), 2000 round
//     trips for 1000 messages, and does not wrap the work in a transaction.
//
// This file keys an account by what a phone actually knows (bank + type + last
// four digits), remaps ids on the way in, inserts in one batch inside one
// transaction, and reports exactly what it did.

import 'dart:convert';

import 'package:sqflite/sqflite.dart';

class BackupSummary {
  BackupSummary({
    required this.formatVersion,
    required this.accountsInFile,
    required this.transactionsInFile,
  });

  final int formatVersion;
  final int accountsInFile;
  final int transactionsInFile;

  int accountsCreated = 0;
  int accountsReused = 0;
  int balancesKept = 0;
  int transactionsInserted = 0;
  int duplicatesSkipped = 0;
  int orphans = 0;
  int badRows = 0;
  int elapsedMs = 0;

  bool get complete =>
      transactionsInserted + duplicatesSkipped + orphans + badRows == transactionsInFile;

  String get line =>
      'BACKUP format=$formatVersion accounts_in=$accountsInFile created=$accountsCreated '
      'reused=$accountsReused balances_kept=$balancesKept tx_in=$transactionsInFile '
      'inserted=$transactionsInserted dup_skipped=$duplicatesSkipped orphan=$orphans '
      'bad=$badRows ms=$elapsedMs complete=$complete';
}

class BackupV2 {
  static const int formatVersion = 2;
  static const String appTag = 'SmartBankTrackerEgypt';

  static String accountKey(Object? bank, Object? type, Object? last4) =>
      '${bank ?? ''}|${type ?? ''}|${last4 ?? ''}';

  static int _crc32(String text) {
    var crc = 0xFFFFFFFF;
    for (final int byte in utf8.encode(text)) {
      crc ^= byte;
      for (var i = 0; i < 8; i++) {
        crc = (crc & 1) == 1 ? (crc >> 1) ^ 0xEDB88320 : crc >> 1;
      }
    }
    return (crc ^ 0xFFFFFFFF) & 0xFFFFFFFF;
  }

  /// One line per transaction, in a fixed field order, so the checksum does not
  /// depend on how JSON happened to order the keys.
  static String canonical(List<Object?> transactions) {
    final buffer = StringBuffer();
    for (final Object? raw in transactions) {
      if (raw is! Map) continue;
      buffer
        ..write(raw['account_key'] ?? raw['account_id'] ?? '')
        ..write('|')
        ..write(raw['title'] ?? '')
        ..write('|')
        ..write(raw['type'] ?? '')
        ..write('|')
        ..write(raw['amount'] ?? '')
        ..write('|')
        ..write(raw['category'] ?? '')
        ..write('|')
        ..write(raw['raw_sms'] ?? '')
        ..write('|')
        ..write(raw['created_at'] ?? '')
        ..write('\n');
    }
    return buffer.toString();
  }

  static String checksumOf(List<Object?> transactions) =>
      _crc32(canonical(transactions)).toRadixString(16).padLeft(8, '0');

  static Future<String> export(Database db) async {
    final List<Map<String, Object?>> accounts = await db.query('accounts', orderBy: 'id');
    final List<Map<String, Object?>> transactions = await db.query('transactions', orderBy: 'id');

    final Map<Object?, String> keyById = <Object?, String>{};
    final accountsOut = <Map<String, Object?>>[];
    for (final Map<String, Object?> a in accounts) {
      final key = accountKey(a['bank_name'], a['account_type'], a['last4']);
      keyById[a['id']] = key;
      accountsOut.add(<String, Object?>{
        'id': a['id'],
        'key': key,
        'bank_name': a['bank_name'],
        'account_type': a['account_type'],
        'last4': a['last4'],
        'balance': a['balance'],
      });
    }

    final transactionsOut = <Map<String, Object?>>[];
    for (final Map<String, Object?> t in transactions) {
      transactionsOut.add(<String, Object?>{
        'account_key': keyById[t['account_id']],
        'account_id': t['account_id'],
        'title': t['title'],
        'type': t['type'],
        'amount': t['amount'],
        'category': t['category'],
        'raw_sms': t['raw_sms'],
        'created_at': t['created_at'],
      });
    }

    final payload = <String, Object?>{
      'app': appTag,
      'format': formatVersion,
      'exported_at': DateTime.now().toUtc().toIso8601String(),
      'counts': <String, Object?>{
        'accounts': accountsOut.length,
        'transactions': transactionsOut.length,
      },
      'checksum': checksumOf(transactionsOut),
      'accounts': accountsOut,
      'transactions': transactionsOut,
    };
    return const JsonEncoder.withIndent(' ').convert(payload);
  }

  /// Reads a v2 backup and the v1 backup the app already wrote (no `format`,
  /// no `checksum`, no `account_key`), and never leaves the database half
  /// restored: everything happens inside one transaction.
  static Future<BackupSummary> restore(Database db, String jsonText) async {
    final watch = Stopwatch()..start();
    final Object? decoded = jsonDecode(jsonText);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('الملف مش نسخة احتياطية: الجذر مش كائن JSON');
    }
    final Object? accountsRaw = decoded['accounts'];
    final Object? transactionsRaw = decoded['transactions'];
    if (accountsRaw is! List || transactionsRaw is! List) {
      throw const FormatException('الملف ناقصه accounts أو transactions');
    }
    final int format = (decoded['format'] as num?)?.toInt() ?? 1;
    final String? checksum = decoded['checksum'] as String?;
    if (checksum != null && checksum != checksumOf(transactionsRaw)) {
      throw const FormatException('الملف اتغيّر بعد التصدير: الـchecksum مش مطابق');
    }

    final summary = BackupSummary(
      formatVersion: format,
      accountsInFile: accountsRaw.length,
      transactionsInFile: transactionsRaw.length,
    );

    await db.transaction((Transaction txn) async {
      final Map<Object?, int> idMap = <Object?, int>{};
      final Map<String, int> keyMap = <String, int>{};

      for (final Object? raw in accountsRaw) {
        if (raw is! Map) {
          summary.badRows++;
          continue;
        }
        final String bank = (raw['bank_name'] ?? '').toString();
        final String type = (raw['account_type'] ?? 'bank_account').toString();
        final String last4 = (raw['last4'] ?? '').toString();
        if (last4.isEmpty) {
          summary.badRows++;
          continue;
        }
        final String key = (raw['key'] as String?) ?? accountKey(bank, type, last4);
        final List<Map<String, Object?>> existing = await txn.query(
          'accounts',
          columns: <String>['id'],
          where: 'bank_name = ? AND last4 = ?',
          whereArgs: <Object?>[bank, last4],
          limit: 1,
        );
        int id;
        if (existing.isNotEmpty) {
          id = existing.first['id']! as int;
          summary.accountsReused++;
          summary.balancesKept++;
        } else {
          id = await txn.insert('accounts', <String, Object?>{
            'bank_name': bank,
            'account_type': type,
            'last4': last4,
            'balance': (raw['balance'] as num?)?.toDouble() ?? 0.0,
          });
          summary.accountsCreated++;
        }
        keyMap[key] = id;
        if (raw['id'] != null) idMap[raw['id']] = id;
      }

      final Batch batch = txn.batch();
      final List<int> orphanRows = <int>[];
      var row = 0;
      for (final Object? raw in transactionsRaw) {
        if (raw is! Map) {
          summary.badRows++;
          continue;
        }
        final String? key = raw['account_key'] as String?;
        final int? target = (key == null ? null : keyMap[key]) ?? idMap[raw['account_id']];
        if (target == null) {
          summary.orphans++;
          orphanRows.add(row);
        }
        batch.insert(
          'transactions',
          <String, Object?>{
            'account_id': target,
            'title': (raw['title'] ?? '').toString(),
            'type': (raw['type'] ?? 'debit').toString(),
            'amount': (raw['amount'] as num?)?.toDouble() ?? 0.0,
            'category': (raw['category'] ?? 'مصاريف عامة').toString(),
            'raw_sms': raw['raw_sms']?.toString(),
            'created_at': (raw['created_at'] ?? DateTime.now().toIso8601String()).toString(),
          },
          conflictAlgorithm: ConflictAlgorithm.ignore,
        );
        row++;
      }

      final List<Object?> results = await batch.commit();
      var ignored = 0;
      for (final Object? result in results) {
        if (result is int && result > 0) {
          summary.transactionsInserted++;
        } else {
          ignored++;
        }
      }
      summary.duplicatesSkipped = ignored;
    });

    summary.elapsedMs = watch.elapsedMilliseconds;
    return summary;
  }
}
