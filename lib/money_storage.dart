// Explicit adapter for readers and writers whose public contract stays in
// pounds (screens, existing JSON backups/exports, and track models).
import 'package:sqflite/sqflite.dart';

import 'piastres.dart';

const Map<String, Set<String>> ledgerMoneyColumns = <String, Set<String>>{
  'accounts': {'balance', 'credit_limit'},
  'transactions': {'amount'},
  'category_budgets': {'monthly_limit'},
  'subscriptions': {'amount'},
  'subscription_charges': {'amount', 'expected_amount'},
  'instalment_plans': {
    'monthly_amount',
    'purchase_price',
    'down_payment',
    'financed_amount',
  },
  'instalment_payments': {'amount'},
  'ora_obligation_marks': {'amount'},
  'ora_card_terms': {'minimum_due'},
  'ora_gameyas': {'share_amount'},
  'ora_loans': {'principal', 'my_share'},
  'ora_loan_events': {'amount'},
  'ora_splits': {'total'},
  'ora_split_shares': {'amount'},
  'savings_goals': {'target', 'monthly_deposit', 'opening_balance'},
  'savings_deposits': {'amount'},
};

Map<String, Object?> encodeLedgerMoney(
  String table,
  Map<String, Object?> values,
) {
  final Set<String> columns = ledgerMoneyColumns[table] ?? const <String>{};
  return <String, Object?>{
    for (final MapEntry<String, Object?> field in values.entries)
      field.key: field.value != null && columns.contains(field.key)
          ? piastresFromPounds(field.value as num)
          : field.value,
  };
}

Map<String, Object?> decodeLedgerMoney(
  Map<String, Object?> row,
  Set<String> columns,
) => <String, Object?>{
  for (final MapEntry<String, Object?> field in row.entries)
    field.key: field.value != null && columns.contains(field.key)
        ? poundsFromPiastres(field.value as int)
        : field.value,
};

extension LedgerPoundsBoundary on DatabaseExecutor {
  Future<int> insertPounds(
    String table,
    Map<String, Object?> values, {
    ConflictAlgorithm? conflictAlgorithm,
  }) => insert(
    table,
    encodeLedgerMoney(table, values),
    conflictAlgorithm: conflictAlgorithm,
  );

  Future<int> updatePounds(
    String table,
    Map<String, Object?> values, {
    String? where,
    List<Object?>? whereArgs,
    ConflictAlgorithm? conflictAlgorithm,
  }) => update(
    table,
    encodeLedgerMoney(table, values),
    where: where,
    whereArgs: whereArgs,
    conflictAlgorithm: conflictAlgorithm,
  );

  Future<List<Map<String, Object?>>> queryPounds(
    String table, {
    bool? distinct,
    List<String>? columns,
    String? where,
    List<Object?>? whereArgs,
    String? groupBy,
    String? having,
    String? orderBy,
    int? limit,
    int? offset,
  }) async {
    final rows = await query(
      table,
      distinct: distinct,
      columns: columns,
      where: where,
      whereArgs: whereArgs,
      groupBy: groupBy,
      having: having,
      orderBy: orderBy,
      limit: limit,
      offset: offset,
    );
    final Set<String> money = ledgerMoneyColumns[table] ?? const <String>{};
    return rows.map((row) => decodeLedgerMoney(row, money)).toList();
  }

  /// For a join or expression: name the result columns containing piastres.
  Future<List<Map<String, Object?>>> rawQueryPounds(
    String sql,
    Set<String> moneyColumns, [
    List<Object?>? args,
  ]) async => (await rawQuery(
    sql,
    args,
  )).map((row) => decodeLedgerMoney(row, moneyColumns)).toList();
}

String _id(String s) => '"${s.replaceAll('"', '""')}"';

/// Run only inside the atomic open/create/upgrade transaction. On failure the
/// entire upgrade rolls back, including the old tables and user_version.
/// Rebuild instead of ALTER COLUMN (unsupported on Android SQLite). Keep the
/// existing CREATE DDL, keys, indexes, triggers, sequence high-water marks and
/// all non-money fields. Only known ledger tables/columns can be transformed.
Future<void> migrateLedgerToPiastres(DatabaseExecutor db) async {
  for (final entry in ledgerMoneyColumns.entries) {
    final String table = entry.key;
    final Set<String> money = entry.value;
    final List<Map<String, Object?>> schema = await db.rawQuery(
      "SELECT type, sql FROM sqlite_master WHERE tbl_name = ? "
      "AND sql IS NOT NULL ORDER BY CASE type WHEN 'table' THEN 0 ELSE 1 END",
      [table],
    );
    if (schema.isEmpty) continue; // Lazy track tables may never have been used.
    final String tableId = _id(table);
    final List<Map<String, Object?>> info = await db.rawQuery(
      'PRAGMA table_info($tableId)',
    );
    final Set<String> columns = info
        .map((column) => column['name'] as String)
        .toSet();
    if (!columns.containsAll(money)) {
      throw StateError('Missing monetary column in $table');
    }
    final List<Map<String, Object?>> oldMoney = info
        .where((column) => money.contains(column['name']))
        .toList();
    if (oldMoney.every((column) => column['type'] == 'INTEGER')) continue;
    if (oldMoney.any((column) => column['type'] != 'REAL')) {
      throw StateError('Unexpected monetary column type in $table');
    }
    final String temp = '_piastres_v20_$table';
    String ddl = schema.first['sql'] as String;
    ddl = ddl.replaceFirst(
      RegExp('^CREATE TABLE (?:"$table"|$table)\\s*\\(', caseSensitive: false),
      'CREATE TABLE ${_id(temp)} (',
    );
    if (!ddl.startsWith('CREATE TABLE ${_id(temp)} (')) {
      throw StateError('Unexpected CREATE TABLE for $table');
    }
    for (final String column in money) {
      final RegExp decl = RegExp(
        '\\b${column}\\s+REAL\\b',
        caseSensitive: false,
      );
      if (decl.allMatches(ddl).length != 1) {
        throw StateError('Unexpected monetary declaration: $table.$column');
      }
      ddl = ddl.replaceFirst(decl, '$column INTEGER');
    }
    // Add table constraints after the existing clauses. INTEGER affinity alone
    // would silently allow non-integral doubles.
    final int tail = ddl.lastIndexOf(')');
    final String checks = money
        .map(
          (String c) =>
              'CHECK ($c IS NULL OR (typeof($c) = \'integer\' AND '
              '$c BETWEEN -$maxStoredPiastres AND $maxStoredPiastres))',
        )
        .join(', ');
    ddl = '${ddl.substring(0, tail)}, $checks${ddl.substring(tail)}';
    final bool autoincrement = ddl.toUpperCase().contains(' AUTOINCREMENT');
    final List<Map<String, Object?>> sequence = autoincrement
        ? await db.query(
            'sqlite_sequence',
            where: 'name = ?',
            whereArgs: [table],
          )
        : const [];
    await db.execute(ddl);
    int? after;
    while (true) {
      final List<Map<String, Object?>> rows = await db.rawQuery(
        'SELECT rowid AS _migration_rowid, * FROM $tableId '
        '${after == null ? '' : 'WHERE rowid > ? '}'
        'ORDER BY rowid LIMIT 500',
        after == null ? null : [after],
      );
      if (rows.isEmpty) break;
      final Batch batch = db.batch();
      for (final Map<String, Object?> row in rows) {
        final Map<String, Object?> values = Map<String, Object?>.of(row);
        after = values.remove('_migration_rowid') as int;
        final Map<String, Object?> encoded = Map<String, Object?>.of(values);
        for (final String field in money) {
          final Object? value = values[field];
          if (value == null) continue;
          if (value is! num || !value.isFinite) {
            throw FormatException('Invalid v19 money value in $table.$field');
          }
          try {
            encoded[field] = piastresFromPounds(value);
          } on RangeError {
            throw RangeError(
              'v19 money is outside the supported range in $table.$field',
            );
          }
        }
        batch.insert(temp, encoded);
      }
      await batch.commit(noResult: true);
    }
    await db.execute('DROP TABLE $tableId');
    await db.execute('ALTER TABLE ${_id(temp)} RENAME TO $tableId');
    if (sequence.isNotEmpty) {
      // Dropping the old table removes its sequence. Retain IDs of deleted
      // rows as well as the IDs copied from the surviving rows.
      await db.delete('sqlite_sequence', where: 'name = ?', whereArgs: [table]);
      await db.insert('sqlite_sequence', {
        'name': table,
        'seq': sequence.single['seq'],
      });
    }
    for (final Map<String, Object?> object in schema.skip(1)) {
      await db.execute(object['sql'] as String);
    }
  }
}
