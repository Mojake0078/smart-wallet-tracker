import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/backup_schema.dart';
import 'package:smart_bank_tracker_egypt/full_wallet_backup.dart';
import 'package:smart_bank_tracker_egypt/main.dart';
import 'package:smart_bank_tracker_egypt/tracks/obligations/store.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

const at = '2026-12-17T12:00:00.000';
const photoName = 'invoice-1797508800000.jpg';
const _photoMember = 'photos/$photoName';

Map<String, Map<String, Object?>> fixture(String photoPath) => {
  'accounts': {
    'id': 7,
    'bank_name': 'CIB',
    'account_type': 'credit_card',
    'last4': '1234',
    'balance': -1,
    'credit_limit': 120005,
    'statement_day': 12,
    'due_day': 28,
    'wallet_number': '01000000000',
    'closed_at': at,
    'legacy_available': 1,
  },
  'account_tails': {'id': 9, 'account_id': 7, 'tail': 'X234', 'created_at': at},
  'custom_categories': {
    'id': 13,
    'name': 'فئة اختبار',
    'icon_code': 6,
    'parent': 'food',
    'created_at': at,
  },
  'merchant_rules': {
    'id': 14,
    'merchant_key': 'my-shop',
    'category': 'custom_13',
    'created_at': at,
    'updated_at': at,
  },
  'keywords': {
    'id': 15,
    'word': 'تجريبي',
    'meaning': 'debit',
    'account_id': 7,
    'created_at': at,
    'updated_at': at,
  },
  'transactions': {
    'id': 16,
    'account_id': 7,
    'title': 'نص تجريبي',
    'type': 'debit',
    'amount': 2550,
    'category': 'custom_13',
    'raw_sms': 'XX artificial',
    'source_sender': 'cib',
    'received_at': at,
    'created_at': at,
    'dedupe_key': 'simulator|test',
    'manual_account_choice': 1,
    'sync_balance_excluded': 1,
    'category_rule': 'my-shop',
    'account_tail': 'X234',
    'counterparty': 'synthetic',
    'reference': 'ref',
    'keyword_word': 'تجريبي',
  },
  'sms_review_queue': {
    'id': 17,
    'message_key': 'sms-1',
    'sender': 'TEST',
    'body': 'synthetic only',
    'received_at': at,
    'created_at': at,
    'status': 'dismissed',
    'dismiss_reason': 'test',
    'resolved_at': at,
  },
  'simulator_transactions': {'transaction_id': 16, 'ever_linked': 1},
  'category_budgets': {
    'category_id': 'custom_13',
    'monthly_limit': 3005,
    'updated_at': at,
  },
  'subscriptions': {
    'id': 18,
    'label': 'Synthetic',
    'merchant_key': 'my-shop',
    'amount': 5001,
    'cadence_days': 30,
    'next_due_at': at,
    'created_at': at,
    'mark': 'S',
    'billing_day': 15,
    'enabled': 1,
    'color_index': 1,
    'reminder_enabled': 1,
    'reminder_days_before': 3,
  },
  'subscription_dismissals': {'merchant_key': 'dismissed', 'dismissed_at': at},
  'subscription_charges': {
    'id': 19,
    'subscription_id': 18,
    'transaction_id': 16,
    'amount': 2550,
    'expected_amount': 5001,
    'status': 'changed',
    'charged_at': at,
    'created_at': at,
  },
  'instalment_plans': {
    'id': 20,
    'provider_name': 'synthetic',
    'provider_mark': 'S',
    'monthly_amount': 333,
    'instalment_count': 10,
    'paid_count': 1,
    'start_date': at,
    'purchase_price': 4000,
    'down_payment': 670,
    'financed_amount': 3330,
    'rate_percent': 9.875,
    'category_id': 'custom_13',
    'created_at': at,
  },
  'instalment_payments': {
    'id': 21,
    'plan_id': 20,
    'instalment_index': 1,
    'paid_at': at,
    'amount': 333,
  },
  'app_meta': {'key': 'user_name', 'value': 'اختبار'},
  'ora_obligation_marks': {
    'kind': 'subscription',
    'source_id': 18,
    'period_key': '2026-12',
    'amount': 501,
    'paid_at': at,
  },
  'ora_card_terms': {
    'account_id': 7,
    'minimum_due': 203,
    'due_day': 28,
    'updated_at': at,
  },
  'ora_gameyas': {
    'id': 22,
    'name': 'test',
    'share_amount': 904,
    'monthly_day': 15,
    'start_month': at,
    'admin_name': 'test',
    'created_at': at,
  },
  'ora_gameya_members': {
    'id': 23,
    'gameya_id': 22,
    'name': 'member',
    'shares': 2,
    'position': 1,
  },
  'ora_loans': {
    'id': 24,
    'person': 'test',
    'principal': 3090,
    'my_share': 901,
    'note': 'test',
    'opened_at': at,
  },
  'ora_loan_events': {
    'id': 25,
    'loan_id': 24,
    'kind': 'payment',
    'amount': 805,
    'at': at,
    'note': 'test',
  },
  'ora_splits': {
    'id': 26,
    'title': 'test',
    'total': 10800,
    'payer': 'test',
    'reference': 'synth',
    'created_at': at,
  },
  'ora_split_shares': {
    'id': 27,
    'split_id': 26,
    'person': 'test',
    'amount': 5500,
    'paid': 1,
    'paid_at': at,
  },
  'budget_priorities': {
    'category_id': 'custom_13',
    'priority': 'need',
    'updated_at': at,
  },
  'budget_alert_log': {'alert_key': 'dedupe-2026-12', 'sent_at': at},
  'budget_settings': {'key': 'alerts_enabled', 'value': '1'},
  'subcategory_rules': {
    'merchant_key': 'test',
    'category_id': 'custom_13',
    'created_at': at,
  },
  'savings_goals': {
    'id': 28,
    'name': 'test',
    'kind': 'savings',
    'target': 123457,
    'monthly_deposit': 3005,
    'deposit_day': 10,
    'target_date': at,
    'opening_balance': 999,
    'created_at': at,
  },
  'savings_deposits': {
    'id': 29,
    'goal_id': 28,
    'due_at': at,
    'amount': 2550,
    'status': 'matched',
    'matched_transaction_id': 16,
    'matched_at': at,
    'note': 'test',
  },
  'ora_wealth_assets': {
    'id': 30,
    'kind': 'cash',
    'name': 'test',
    'value_egp': 105.45,
    'note': 'test',
    'created_at': at,
  },
  'ora_wealth_gold': {
    'id': 31,
    'karat': 21,
    'grams': 1.125,
    'note': 'test',
    'created_at': at,
  },
  'ora_wealth_purchases': {
    'id': 32,
    'amount_egp': 125.25,
    'making_charge': 5.05,
    'grams': .75,
    'karat': 21,
    'photo_path': photoPath,
    'note': 'test',
    'at': at,
    'created_at': at,
  },
  'ora_wealth_settings': {
    'key': 'gold_rate_24',
    'value': '2400.50',
    'updated_at': at,
  },
  'ora_wealth_snapshots': {
    'day': '2026-12-17',
    'net_egp': 125.25,
    'assets_egp': 144.75,
    'debts_egp': 19.5,
    'created_at': at,
  },
  'ora_wealth_zakat_choice': {'asset_key': 'gold-31', 'included': 1},
};

Future<DatabaseService> open(String root) =>
    DatabaseService.openForTesting(path: '$root/wallet.db');

Future<void> createAll(Database raw) async {
  await SqliteObligationsRepository.createBackupSchema(raw);
  for (final sql in optionalBackupSchemas.values) {
    await raw.execute(sql);
  }
}

Future<Map<String, List<Map<String, Object?>>>> rawRows(Database raw) async => {
  for (final table in coveredBackupTables)
    table: table == 'app_meta'
        ? (await raw.query(
            table,
            orderBy: 'key',
          )).where((r) => portableBackupMetaKeys.contains(r['key'])).toList()
        : await raw.query(table, orderBy: 'rowid'),
};

Archive archiveOf(Uint8List bytes) =>
    ZipDecoder().decodeBytes(bytes, verify: true);
Map<String, dynamic> manifestOf(Archive arc) =>
    jsonDecode(utf8.decode(arc.findFile('wallet.json')!.content))
        as Map<String, dynamic>;
Uint8List zipFrom(Archive arc) => ZipEncoder().encodeBytes(arc);

void main() {
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  late Directory root;
  setUp(() => root = Directory.systemTemp.createTempSync('full_wallet_'));
  tearDown(() => root.deleteSync(recursive: true));

  test(
    'all covered rows and a real invoice image survive a wiped install',
    () async {
      final db = await open(root.path);
      final raw = await db.database;
      await createAll(raw);
      final folder = Directory('${root.path}/ora_wealth_invoices')
        ..createSync();
      final photo = File('${folder.path}/$photoName');
      // Real JPEG bytes, made for this test with no personal information.
      final image = File(
        'test/fixtures/backup_invoice_photo.jpg',
      ).readAsBytesSync();
      await photo.writeAsBytes(image);
      final data = fixture(photo.path);
      expect(data.keys.toSet(), coveredBackupTables.toSet());
      for (final entry in data.entries) {
        await raw.insert(entry.key, entry.value);
      }
      await db.writeMeta('payday_day', '25');
      await db.writeMeta('ora.data.recon.v1', '{"version":2,"entries":[]}');
      await db.writeMeta('app_lock_enabled', '1');
      await db.writeMeta('last_inbox_import_at', at);
      await raw.update('sqlite_sequence', {
        'seq': 200,
      }, where: "name = 'transactions'");
      final expected = await rawRows(raw);
      final bytes = await db.exportBackupArchive();
      final archive = archiveOf(bytes);
      final exported = manifestOf(archive);
      expect(archive.files.map((f) => f.name).toSet(), {
        'wallet.json',
        _photoMember,
      });
      expect(archive.findFile(_photoMember)!.content, image);
      final tables = exported['tables'] as Map;
      expect(tables.keys.toSet(), coveredBackupTables.toSet());
      expect(tables['accounts'][0]['balance'], -.01);
      expect(tables['transactions'][0]['amount'], 25.5);
      expect(tables['savings_goals'][0]['target'], 1234.57);
      expect(tables['ora_wealth_purchases'][0]['photo_path'], _photoMember);
      expect(tables['ora_wealth_purchases'][0]['amount_egp'], 125.25);
      expect(tables['ora_wealth_gold'][0]['grams'], 1.125);
      expect(
        tables['app_meta'].map((r) => r['key']),
        isNot(contains('app_lock_enabled')),
      );
      final zipPath = File('${root.path}/portable.zip');
      await zipPath.writeAsBytes(bytes);
      await db.closeForTesting();
      await databaseFactory.deleteDatabase('${root.path}/wallet.db');
      await folder.delete(recursive: true);
      expect(await photo.exists(), isFalse);
      expect(File('${root.path}/wallet.db').existsSync(), isFalse);

      final restored = await open(root.path);
      addTearDown(restored.closeForTesting);
      await restored.writeMeta('app_lock_enabled', '0');
      expect(await restored.restoreBackupBytes(await zipPath.readAsBytes()), 1);
      final restoredRaw = await restored.database;
      expect(await rawRows(restoredRaw), expected);
      expect(await photo.readAsBytes(), image);
      expect(
        (await restoredRaw.query('ora_wealth_purchases')).single['photo_path'],
        photo.path,
      );
      expect(
        (await restoredRaw.query(
          'sqlite_sequence',
          where: "name = 'transactions'",
        )).single['seq'],
        200,
      );
      expect(await restored.readMeta('app_lock_enabled'), '0');
      expect(await restored.readMeta('last_inbox_import_at'), isNull);
      expect(await restored.restoreBackupBytes(bytes), 0);
      expect(await rawRows(restoredRaw), expected);

      final movedRoot = Directory('${root.path}/another-install')..createSync();
      final moved = await open(movedRoot.path);
      addTearDown(moved.closeForTesting);
      expect(await moved.restoreBackupBytes(bytes), 1);
      final movedPhoto =
          (await (await moved.database).query(
                'ora_wealth_purchases',
              )).single['photo_path']
              as String;
      expect(movedPhoto, '${movedRoot.path}/ora_wealth_invoices/$photoName');
      expect(await File(movedPhoto).readAsBytes(), image);
    },
  );

  test(
    'uncovered schema table blocks export and cannot slip through',
    () async {
      final db = await open(root.path);
      addTearDown(db.closeForTesting);
      final raw = await db.database;
      await createAll(raw);
      expect(
        await assertBackupSchemaCovered(raw),
        containsAll(coveredBackupTables),
      );
      await raw.execute(
        'CREATE TABLE future_unlisted_feature (id INTEGER PRIMARY KEY)',
      );
      await expectLater(
        assertBackupSchemaCovered(raw),
        throwsA(isA<StateError>()),
      );
      await expectLater(db.exportBackupArchive(), throwsA(isA<StateError>()));
    },
  );

  test(
    'each table declared in application source has an explicit backup policy',
    () {
      final create = RegExp(
        r'^\s*CREATE\s+TABLE\s+(?:IF\s+NOT\s+EXISTS\s+)?'
        r'([a-zA-Z_]\w*|\$[a-zA-Z_]\w*|\$\{[a-zA-Z_]\w*\})\s*\(',
        caseSensitive: false,
        multiLine: true,
      );
      final constants = RegExp(
        r"(?:static\s+)?const\s+String\s+(\w+)\s*=\s*'([^']+)'",
      );
      final accepted = {...coveredBackupTables, ...excludedBackupTables.keys};
      final unclassified = <String>[];
      for (final file in Directory(
        'lib',
      ).listSync(recursive: true).whereType<File>()) {
        if (!file.path.endsWith('.dart')) continue;
        final source = file.readAsStringSync();
        final values = {
          for (final m in constants.allMatches(source)) m[1]!: m[2]!,
        };
        for (final m in create.allMatches(source)) {
          final name = m[1]!;
          final resolved = name.startsWith(r'$')
              ? values[name.substring(1).replaceAll(RegExp(r'[{}]'), '')]
              : name;
          if (!accepted.contains(resolved)) {
            unclassified.add('${file.path}: $name');
          }
        }
      }
      expect(
        unclassified,
        isEmpty,
        reason: 'Register new core and lazy tables before shipping them.',
      );
    },
  );

  test(
    'validating a conflicting ledger changes neither rows nor files',
    () async {
      final sourceDir = Directory('${root.path}/source')..createSync();
      final source = await open(sourceDir.path);
      addTearDown(source.closeForTesting);
      final raw = await source.database;
      await createAll(raw);
      final sourceFolder = Directory('${sourceDir.path}/ora_wealth_invoices')
        ..createSync();
      final photo = File('${sourceFolder.path}/$photoName')
        ..writeAsBytesSync([1, 2, 3]);
      await raw.insert('accounts', fixture(photo.path)['accounts']!);
      await raw.insert(
        'ora_wealth_purchases',
        fixture(photo.path)['ora_wealth_purchases']!,
      );
      final zip = await source.exportBackupArchive();
      final target = await open(root.path);
      addTearDown(target.closeForTesting);
      final targetRaw = await target.database;
      await targetRaw.insert('accounts', {
        ...fixture(photo.path)['accounts']!,
        'balance': 999,
      });
      await expectLater(
        target.restoreBackupBytes(zip),
        throwsA(isA<WalletBackupConflict>()),
      );
      expect((await targetRaw.query('accounts')).single['balance'], 999);
      expect(await targetRaw.query('transactions'), isEmpty);
      expect(
        Directory('${root.path}/ora_wealth_invoices').existsSync(),
        isFalse,
      );
      expect(
        (await assertBackupSchemaCovered(
          targetRaw,
        )).contains('ora_wealth_purchases'),
        isFalse,
      );

      await targetRaw.delete('accounts');
      final path = File('${root.path}/ora_wealth_invoices/$photoName');
      await path.create(recursive: true);
      await path.writeAsBytes([8, 9]);
      await expectLater(
        target.restoreBackupBytes(zip),
        throwsA(isA<WalletBackupConflict>()),
      );
      expect(await path.readAsBytes(), [8, 9]);
      expect(await targetRaw.query('accounts'), isEmpty);
    },
  );

  test(
    'a second photo conflict removes only files created by this attempt',
    () async {
      final sourceRoot = Directory('${root.path}/source')..createSync();
      final source = await open(sourceRoot.path);
      addTearDown(source.closeForTesting);
      final raw = await source.database;
      await createAll(raw);
      final folder = Directory('${sourceRoot.path}/ora_wealth_invoices')
        ..createSync();
      final image = File(
        'test/fixtures/backup_invoice_photo.jpg',
      ).readAsBytesSync();
      final first = File('${folder.path}/$photoName')..writeAsBytesSync(image);
      const secondName = 'invoice-1797508800001.jpg';
      final second = File('${folder.path}/$secondName')
        ..writeAsBytesSync(image);
      await raw.insert(
        'ora_wealth_purchases',
        fixture(first.path)['ora_wealth_purchases']!,
      );
      await raw.insert('ora_wealth_purchases', {
        ...fixture(second.path)['ora_wealth_purchases']!,
        'id': 33,
      });
      final zip = await source.exportBackupArchive();
      final target = await open(root.path);
      addTearDown(target.closeForTesting);
      final targetFolder = Directory('${root.path}/ora_wealth_invoices')
        ..createSync();
      final existing = File('${targetFolder.path}/$secondName')
        ..writeAsBytesSync([0, 1]);
      await expectLater(
        target.restoreBackupBytes(zip),
        throwsA(isA<WalletBackupConflict>()),
      );
      expect(File('${targetFolder.path}/$photoName').existsSync(), isFalse);
      expect(existing.readAsBytesSync(), [0, 1]);
      expect(
        (await assertBackupSchemaCovered(
          await target.database,
        )).contains('ora_wealth_purchases'),
        isFalse,
      );
    },
  );

  test(
    'missing invoice image or foreign ZIP path never writes a partial restore',
    () async {
      final db = await open(root.path);
      addTearDown(db.closeForTesting);
      final raw = await db.database;
      await createAll(raw);
      final photo = File('${root.path}/ora_wealth_invoices/$photoName');
      await raw.insert(
        'ora_wealth_purchases',
        fixture(photo.path)['ora_wealth_purchases']!,
      );
      await expectLater(
        db.exportBackupArchive(),
        throwsA(isA<WalletBackupPhotoError>()),
      );
      await photo.create(recursive: true);
      await photo.writeAsBytes([4, 5, 6]);
      final archive = archiveOf(await db.exportBackupArchive());
      final targetRoot = Directory('${root.path}/target')..createSync();
      final target = await open(targetRoot.path);
      addTearDown(target.closeForTesting);
      final noImage = Archive()..add(archive.findFile('wallet.json')!);
      await expectLater(
        target.restoreBackupBytes(zipFrom(noImage)),
        throwsA(isA<WalletBackupPhotoError>()),
      );
      final invalid = Archive()
        ..add(archive.findFile('wallet.json')!)
        ..add(ArchiveFile.noCompress('../escaped.jpg', 1, [7]));
      await expectLater(
        target.restoreBackupBytes(zipFrom(invalid)),
        throwsA(isA<FormatException>()),
      );
      expect(File('${root.path}/escaped.jpg').existsSync(), isFalse);
      expect(
        Directory('${targetRoot.path}/ora_wealth_invoices').existsSync(),
        isFalse,
      );
      expect(await target.getAccounts(), isEmpty);
    },
  );
}
