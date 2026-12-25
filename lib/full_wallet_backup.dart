import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:flutter/foundation.dart' show listEquals, mapEquals;
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import 'backup_schema.dart';
import 'money_storage.dart';
import 'piastres.dart';

const int walletBackupFormat = 2;
const String _manifest = 'wallet.json';
const String _purchases = 'ora_wealth_purchases';
const String _photoFolder = 'ora_wealth_invoices';
const int maxWalletBackupBytes = 128 * 1024 * 1024;
const int _maxPhotoBytes = 24 * 1024 * 1024;
const int _maxEntries = 4096;
final RegExp _photoName = RegExp(r'^invoice-[0-9]{1,20}\.jpg$');
final RegExp _zipPhotoName = RegExp(r'^photos/invoice-[0-9]{1,20}\.jpg$');

const Map<String, Set<String>> _backupMoneyColumns = <String, Set<String>>{
  ...ledgerMoneyColumns,
  'ora_wealth_assets': {'value_egp'},
  _purchases: {'amount_egp', 'making_charge'},
  'ora_wealth_snapshots': {'net_egp', 'assets_egp', 'debts_egp'},
};

class WalletBackupConflict implements Exception {
  const WalletBackupConflict(this.table, [this.detail]);
  final String table;
  final String? detail;
  @override
  String toString() =>
      'Backup conflicts with current data in $table'
      '${detail == null ? '' : ': $detail'}';
}

class WalletBackupPhotoError implements Exception {
  const WalletBackupPhotoError(this.reason);
  final String reason;
  @override
  String toString() => 'Invoice photos: $reason';
}

class _TableLayout {
  _TableLayout(this.types, this.primaryKey, this.piastres);
  final Map<String, String> types;
  final List<String> primaryKey;
  final Set<String> piastres;

  String key(Map<String, Object?> row) =>
      jsonEncode(primaryKey.map((column) => row[column]).toList());

  static Future<_TableLayout> read(DatabaseExecutor db, String table) async {
    // table always comes from the source-controlled allowlist.
    final list = await db.rawQuery('PRAGMA table_info("$table")');
    final types = <String, String>{
      for (final row in list) row['name'] as String: row['type'] as String,
    };
    final definition = optionalBackupSchemas[table];
    if (definition != null) {
      // A snapshot must also restore into a clean install where that optional
      // store has never been opened. Detect an unreconciled source DDL change
      // before writing any archive (including a table that gained a column).
      final portableColumns = RegExp(
        r'^\s*([a-z_][a-z_0-9]*)\s+(INTEGER|REAL|TEXT)\b',
        multiLine: true,
      ).allMatches(definition).map((m) => m[1]!).toSet();
      if (portableColumns.length != types.length ||
          !portableColumns.every(types.containsKey)) {
        throw StateError(
          'Backup schema for $table does not match its feature schema',
        );
      }
    }
    final pk = list.where((row) => (row['pk'] as int) > 0).toList()
      ..sort((a, b) => (a['pk'] as int).compareTo(b['pk'] as int));
    if (pk.isEmpty) throw StateError('No stable row key for $table');
    final Set<String> money = _backupMoneyColumns[table] ?? const {};
    if (money.any((key) => types[key] != 'INTEGER' && types[key] != 'REAL')) {
      throw StateError('Unexpected unit for monetary column in $table');
    }
    return _TableLayout(
      types,
      pk.map((row) => row['name'] as String).toList(),
      money.where((column) => types[column] == 'INTEGER').toSet(),
    );
  }

  Map<String, Object?> encodeSqliteRow(String table, Map<String, dynamic> row) {
    if (row.length != types.length || !types.keys.every(row.containsKey)) {
      throw FormatException('Backup column layout does not match $table');
    }
    final result = <String, Object?>{};
    for (final field in types.entries) {
      final value = row[field.key];
      if (value == null) {
        if (primaryKey.contains(field.key)) {
          throw FormatException('Missing primary key in $table');
        }
        result[field.key] = null;
      } else if (piastres.contains(field.key) &&
          value is num &&
          value.isFinite) {
        result[field.key] = piastresFromPounds(value);
      } else if (field.value == 'INTEGER' &&
          value is int &&
          !piastres.contains(field.key)) {
        result[field.key] = value;
      } else if (field.value == 'REAL' && value is num && value.isFinite) {
        result[field.key] = value.toDouble();
      } else if (field.value == 'TEXT' && value is String) {
        result[field.key] = value;
      } else {
        throw FormatException('Invalid backup value in $table.${field.key}');
      }
    }
    return result;
  }
}

bool _portableMeta(Map<String, Object?> row) =>
    portableBackupMetaKeys.contains(row['key']);

Future<List<Map<String, Object?>>> _tableRows(
  DatabaseExecutor db,
  String table,
  _TableLayout layout,
) async {
  final rows = await db.query(table, orderBy: layout.primaryKey.join(', '));
  return table == 'app_meta' ? rows.where(_portableMeta).toList() : rows;
}

String _invoiceRoot(String databaseDirectory) =>
    p.join(databaseDirectory, _photoFolder);

String _checkedName(String value, {bool archive = false}) {
  final valid = archive
      ? _zipPhotoName.hasMatch(value)
      : _photoName.hasMatch(value);
  if (!valid) throw const WalletBackupPhotoError('Invalid invoice photo path');
  return archive ? value.substring('photos/'.length) : value;
}

Future<Directory> _checkedPhotoFolder(
  String databaseDirectory, {
  bool create = false,
}) async {
  final directory = Directory(_invoiceRoot(databaseDirectory));
  final type = await FileSystemEntity.type(directory.path, followLinks: false);
  if (type == FileSystemEntityType.notFound && create) {
    await directory.create();
  } else if (type != FileSystemEntityType.directory) {
    throw const WalletBackupPhotoError(
      'Invoice photo folder is missing or unsafe',
    );
  }
  return directory;
}

class _Snapshot {
  const _Snapshot(this.data, this.photos);
  final Map<String, dynamic> data;
  final Map<String, Uint8List> photos;
}

Future<_Snapshot> _snapshot(
  Database db,
  String databaseDirectory, {
  required bool includePhotos,
}) => db.transaction((txn) async {
  final existing = await assertBackupSchemaCovered(txn);
  final tables = <String, List<Map<String, Object?>>>{};
  final photos = <String, Uint8List>{};
  var photoBytes = 0;
  for (final table in coveredBackupTables.where(existing.contains)) {
    final layout = await _TableLayout.read(txn, table);
    tables[table] = [];
    for (final row in await _tableRows(txn, table, layout)) {
      final portable = decodeLedgerMoney(row, layout.piastres);
      if (table == _purchases && row['photo_path'] != null) {
        if (!includePhotos) {
          throw const WalletBackupPhotoError(
            'An archive is required to save invoice photos',
          );
        }
        final root = await _checkedPhotoFolder(databaseDirectory);
        final path = row['photo_path'] as String;
        final name = _checkedName(p.basename(path));
        if (p.normalize(p.absolute(path)) !=
            p.join(p.absolute(root.path), name)) {
          throw const WalletBackupPhotoError(
            'Invoice references a file outside its photo folder',
          );
        }
        final asset = 'photos/$name';
        if (!photos.containsKey(asset)) {
          if (await FileSystemEntity.type(path, followLinks: false) !=
              FileSystemEntityType.file) {
            throw const WalletBackupPhotoError(
              'A referenced invoice photo is missing or unsafe',
            );
          }
          final file = File(path);
          final length = await file.length();
          photoBytes += length;
          if (length <= 0 ||
              length > _maxPhotoBytes ||
              photoBytes > maxWalletBackupBytes ||
              photos.length + 1 >= _maxEntries) {
            throw const WalletBackupPhotoError(
              'Invoice photo exceeds backup size limits',
            );
          }
          final bytes = await file.readAsBytes();
          if (bytes.length != length) {
            throw const WalletBackupPhotoError(
              'An invoice photo changed while backing up',
            );
          }
          photos[asset] = bytes;
        }
        portable['photo_path'] = asset;
      }
      tables[table]!.add(portable);
    }
  }
  final rows = existing.contains('sqlite_sequence')
      ? await txn.query('sqlite_sequence', orderBy: 'name')
      : const <Map<String, Object?>>[];
  return _Snapshot({
    'app': 'SmartBankTrackerEgypt',
    'version': '2.0.2',
    'backup_format': walletBackupFormat,
    'database_schema': Sqflite.firstIntValue(
      await txn.rawQuery('PRAGMA user_version'),
    ),
    'money_unit': 'EGP_POUNDS',
    'card_balance_model': 'debt',
    'exported_at': DateTime.now().toUtc().toIso8601String(),
    'tables': tables,
    'sequences': <String, int>{
      for (final row in rows)
        if (tables.containsKey(row['name']))
          row['name'] as String: row['seq'] as int,
    },
    if (!includePhotos)
      'accounts': tables['accounts'], // Legacy preview/import consumers.
    if (!includePhotos) 'transactions': tables['transactions'],
  }, photos);
});

Future<String> exportWalletSnapshotJson(Database db, String directory) async {
  final backup = await _snapshot(db, directory, includePhotos: false);
  return const JsonEncoder.withIndent('  ').convert(backup.data);
}

Future<Uint8List> exportWalletArchive(Database db, String directory) async {
  final backup = await _snapshot(db, directory, includePhotos: true);
  final manifest = utf8.encode(
    const JsonEncoder.withIndent('  ').convert(backup.data),
  );
  final archive = Archive()
    ..add(ArchiveFile.noCompress(_manifest, manifest.length, manifest));
  for (final photo in backup.photos.entries) {
    archive.add(
      ArchiveFile.noCompress(photo.key, photo.value.length, photo.value),
    );
  }
  if (archive.files.fold<int>(0, (sum, file) => sum + file.size) >
      maxWalletBackupBytes) {
    throw const WalletBackupPhotoError('Backup exceeds size limits');
  }
  final bytes = ZipEncoder().encodeBytes(archive);
  if (bytes.length > maxWalletBackupBytes) {
    throw const WalletBackupPhotoError('Backup exceeds size limits');
  }
  return bytes;
}

bool isWalletArchive(Uint8List bytes) =>
    bytes.length >= 4 &&
    bytes[0] == 0x50 &&
    bytes[1] == 0x4b &&
    bytes[2] == 3 &&
    bytes[3] == 4;

/// Validate the directory before reading any entries. Our archive stores files
/// as-is: photos are already compressed and the manifest stays easily readable.
/// Reject archives with compressed entries, paths outside our fixed contract,
/// duplicate names or links. Never extract an arbitrary ZIP to disk.
_Snapshot _readArchive(Uint8List bytes) {
  if (bytes.length > maxWalletBackupBytes) {
    throw const FormatException('Backup is too large');
  }
  try {
    final directory = ZipDirectory()
      ..read(InputMemoryStream(bytes), verify: true);
    if (directory.fileHeaders.isEmpty ||
        directory.fileHeaders.length > _maxEntries) {
      throw const FormatException('Invalid number of backup archive entries');
    }
    final names = <String>{};
    int payloadSize = 0;
    for (final h in directory.fileHeaders) {
      final mode = (h.externalFileAttributes >> 16) & 0xf000;
      if (!names.add(h.filename) ||
          (mode != 0 && mode != 0x8000) ||
          h.compressionMethod != 0 ||
          h.compressedSize != h.uncompressedSize ||
          h.uncompressedSize <= 0 ||
          (h.generalPurposeBitFlag & 1) != 0) {
        throw const FormatException('Unsupported ZIP entry in backup');
      }
      if (h.filename != _manifest &&
          (!_zipPhotoName.hasMatch(h.filename) ||
              h.uncompressedSize > _maxPhotoBytes)) {
        throw const FormatException('Invalid backup archive path');
      }
      payloadSize += h.uncompressedSize;
      if (payloadSize > maxWalletBackupBytes) {
        throw const FormatException('Backup is too large');
      }
    }
    if (!names.contains(_manifest)) {
      throw const FormatException('Backup manifest missing');
    }
    final archive = ZipDecoder().decodeBytes(bytes, verify: true);
    if (archive.length != names.length) {
      throw const FormatException('Invalid backup archive');
    }
    final photos = <String, Uint8List>{};
    Map<String, dynamic>? data;
    for (final file in archive.files) {
      if (!names.contains(file.name) ||
          !file.isFile ||
          file.isSymbolicLink ||
          file.compression != CompressionType.none) {
        throw const FormatException('Unsupported ZIP entry in backup');
      }
      final contents = file.content;
      if (contents.length != file.size) {
        throw const FormatException('Incomplete backup archive entry');
      }
      if (file.name == _manifest) {
        final value = jsonDecode(utf8.decode(contents));
        if (value is! Map<String, dynamic>) {
          throw const FormatException('Invalid backup manifest');
        }
        data = value;
      } else {
        photos[file.name] = contents;
      }
    }
    if (data == null) throw const FormatException('Backup manifest missing');
    return _Snapshot(data, photos);
  } on ArchiveException {
    throw const FormatException('Corrupt wallet backup archive');
  }
}

Future<int> restoreWalletArchive(
  Database db,
  String directory,
  Uint8List bytes, {
  required Future<void> Function(DatabaseExecutor) createObligations,
}) {
  final snapshot = _readArchive(bytes);
  return restoreWalletSnapshot(
    db,
    directory,
    snapshot.data,
    photos: snapshot.photos,
    createObligations: createObligations,
  );
}

Future<int> restoreWalletSnapshot(
  Database db,
  String directory,
  Map<String, dynamic> data, {
  Map<String, Uint8List> photos = const {},
  required Future<void> Function(DatabaseExecutor) createObligations,
}) async {
  if (data['app'] != 'SmartBankTrackerEgypt' ||
      data['backup_format'] != walletBackupFormat ||
      data['money_unit'] != 'EGP_POUNDS' ||
      data['card_balance_model'] != 'debt' ||
      data['tables'] is! Map<String, dynamic> ||
      data['sequences'] is! Map<String, dynamic>) {
    throw const FormatException('Unsupported wallet backup format');
  }
  final tables = data['tables'] as Map<String, dynamic>;
  final sequences = data['sequences'] as Map<String, dynamic>;
  if (!coreBackupTables.every(tables.containsKey) ||
      tables.keys.any((table) => !coveredBackupTables.contains(table)) ||
      sequences.entries.any(
        (e) =>
            !tables.containsKey(e.key) ||
            e.value is! int ||
            (e.value as int) < 0,
      )) {
    throw const FormatException(
      'Unknown or missing backup tables or sequences',
    );
  }
  final createdPhotos = <File>[];
  try {
    return await db.transaction((txn) async {
      final existing = await assertBackupSchemaCovered(txn);
      final currentVersion = Sqflite.firstIntValue(
        await txn.rawQuery('PRAGMA user_version'),
      );
      if (data['database_schema'] is! int ||
          (data['database_schema'] as int) > currentVersion!) {
        throw const FormatException('Backup requires a newer wallet schema');
      }
      if (obligationsBackupTables.any(
        (table) => tables.containsKey(table) && !existing.contains(table),
      )) {
        await createObligations(txn);
      }
      for (final entry in optionalBackupSchemas.entries) {
        if (tables.containsKey(entry.key) && !existing.contains(entry.key)) {
          await txn.execute(entry.value);
        }
      }
      final pending = <String, List<Map<String, Object?>>>{};
      final photoRefs = <String>{};
      for (final table in coveredBackupTables) {
        if (!tables.containsKey(table)) {
          if (existing.contains(table) &&
              (await txn.query(table, limit: 1)).isNotEmpty) {
            throw WalletBackupConflict(table);
          }
          continue;
        }
        final layout = await _TableLayout.read(txn, table);
        final portableRows = tables[table];
        if (portableRows is! List) {
          throw FormatException('Invalid table payload for $table');
        }
        final target = <String, Map<String, Object?>>{};
        for (final row in portableRows) {
          if (row is! Map<String, dynamic> ||
              (table == 'app_meta' && !_portableMeta(row))) {
            throw FormatException('Unsupported backup row in $table');
          }
          final encoded = layout.encodeSqliteRow(table, row);
          if (table == _purchases && encoded['photo_path'] != null) {
            final path = encoded['photo_path'] as String;
            final name = _checkedName(path, archive: true);
            if (!photos.containsKey(path)) {
              throw const WalletBackupPhotoError(
                'A referenced invoice photo is not in the archive',
              );
            }
            photoRefs.add(path);
            encoded['photo_path'] = p.join(_invoiceRoot(directory), name);
          }
          final key = layout.key(encoded);
          if (target.containsKey(key)) {
            throw FormatException('Duplicate backup row in $table');
          }
          target[key] = encoded;
        }
        for (final live in await _tableRows(txn, table, layout)) {
          final expected = target.remove(layout.key(live));
          if (!mapEquals(expected, live)) throw WalletBackupConflict(table);
        }
        pending[table] = target.values.toList();
      }
      if (photoRefs.length != photos.length) {
        throw const WalletBackupPhotoError(
          'The archive contains unreferenced invoice photos',
        );
      }
      final batch = txn.batch();
      for (final entry in pending.entries) {
        for (final row in entry.value) {
          batch.insert(
            entry.key,
            row,
            conflictAlgorithm: ConflictAlgorithm.abort,
          );
        }
      }
      await batch.commit(noResult: true);
      for (final e in sequences.entries) {
        final ddl = await txn.rawQuery(
          "SELECT sql FROM sqlite_master WHERE type = 'table' AND name = ?",
          [e.key],
        );
        if (!(ddl.single['sql'] as String).toUpperCase().contains(
          'AUTOINCREMENT',
        )) {
          throw FormatException('Unexpected sequence for ${e.key}');
        }
        final saved = (e.value as int);
        final rows = await txn.query(
          'sqlite_sequence',
          where: 'name = ?',
          whereArgs: [e.key],
        );
        if (rows.isEmpty) {
          await txn.insert('sqlite_sequence', {'name': e.key, 'seq': saved});
        } else if (saved > (rows.single['seq'] as int)) {
          await txn.update(
            'sqlite_sequence',
            {'seq': saved},
            where: 'name = ?',
            whereArgs: [e.key],
          );
        }
      }
      // Commit photos before the SQLite commit, so a committed invoice never
      // points to a missing photo. If normal failure or rollback happens, remove
      // only files created by this attempt. A hard kill can leave an orphan file
      // but not a committed row with a missing file.
      if (photos.isNotEmpty) {
        final root = await _checkedPhotoFolder(directory, create: true);
        for (final entry in photos.entries) {
          final path = p.join(
            root.path,
            _checkedName(entry.key, archive: true),
          );
          final kind = await FileSystemEntity.type(path, followLinks: false);
          final dest = File(path);
          if (kind == FileSystemEntityType.file) {
            if (await dest.length() != entry.value.length ||
                !listEquals(await dest.readAsBytes(), entry.value)) {
              throw const WalletBackupConflict(
                _purchases,
                'a local invoice photo is different',
              );
            }
          } else if (kind == FileSystemEntityType.notFound) {
            final stagedDir = await root.createTemp('.wallet-restore-');
            try {
              final staged = File(p.join(stagedDir.path, 'photo'));
              await staged.writeAsBytes(entry.value, flush: true);
              await dest.create(exclusive: true);
              createdPhotos.add(dest);
              await staged.rename(dest.path);
            } finally {
              await stagedDir.delete(recursive: true);
            }
          } else {
            throw const WalletBackupPhotoError(
              'An invoice photo path is unsafe',
            );
          }
        }
      }
      return pending['transactions']!.length;
    });
  } catch (_) {
    for (final file in createdPhotos.reversed) {
      try {
        await file.delete();
      } on FileSystemException {
        // Committed database contents are untouched; an orphan can be retried.
      }
    }
    rethrow;
  }
}
