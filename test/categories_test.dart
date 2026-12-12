// Categories: the seeded table, the one suggestion rule, the manual lock, and
// the backup path. Same v3 migration as balance_applied.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/main.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

Future<DatabaseService> freshDb() => DatabaseService.openForTesting();

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  test('a fresh database carries the canonical eleven categories', () async {
    final db = await freshDb();
    addTearDown(db.closeForTesting);
    final categories = await db.getCategories();
    expect(categories, hasLength(11));
    expect(categories.map((c) => c['slug']), containsAll(<String>['food', 'transport', 'bills', 'other']));
    final food = categories.singleWhere((c) => c['slug'] == 'food');
    expect(food['name_ar'], 'أكل ومطاعم');
    expect(food['name_en'], 'Food & dining');
    expect(food['icon_key'], 'restaurant');
  });

  test('the suggestion rule covers the Egyptian cases in one table', () {
    expect(DatabaseService.suggestCategorySlug('FAWRY', 'سداد فاتورة كهرباء'), 'utilities');
    expect(DatabaseService.suggestCategorySlug('UBER', 'trip'), 'transport');
    expect(DatabaseService.suggestCategorySlug('VODAFONE', 'شحن رصيد'), 'internet_mobile');
    expect(DatabaseService.suggestCategorySlug('InstaPay', 'transfer received'), 'transfers');
    expect(DatabaseService.suggestCategorySlug('CARREFOUR', 'purchase'), 'food');
    expect(DatabaseService.suggestCategorySlug('NETFLIX', 'subscription'), 'subscriptions');
    expect(DatabaseService.suggestCategorySlug('STARBUCKS', 'coffee'), 'coffee');
    expect(DatabaseService.suggestCategorySlug('TALABAT', 'order'), 'restaurants');
    expect(DatabaseService.suggestCategorySlug('VODAFONE CASH', 'top up'), 'mobile_wallet');
    expect(DatabaseService.suggestCategorySlug('SOMETHING ELSE', 'no keyword here'), isNull);
    expect(DatabaseService.suggestCategorySlug('NBE', 'تم إضافة راتب 15000'), 'salary');
    expect(DatabaseService.suggestCategorySlug('CIB', 'كاش باك 40'), 'cashback');
    expect(DatabaseService.suggestCategorySlug('CIB', 'unexplained credit', type: 'credit'), 'income');
    expect(DatabaseService.suggestCategorySlug('FAWRY', 'فاتورة كهرباء'), 'utilities');
    expect(DatabaseService.suggestCategorySlug('FAWRY', 'سداد فاتورة'), 'bills');
  });

  test('an imported transaction gets the suggested category automatically', () async {
    final db = await freshDb();
    addTearDown(db.closeForTesting);
    await db.processIncomingSms('CIB', 'تم خصم مبلغ 250.00 جم من بطاقتك ***7655 لدى CARREFOUR');
    final row = (await db.getTransactions()).single;
    final categories = await db.getCategories();
    final food = categories.singleWhere((c) => c['slug'] == 'food');
    expect(row['category_id'], food['id']);
    expect(row['category_source'], 'auto');
  });

  test('a larger registry is added without disturbing what the device holds', () async {
    final db = await freshDb();
    addTearDown(db.closeForTesting);
    await db.processIncomingSms('CIB', 'تم خصم مبلغ 250.00 جم من بطاقتك ***7655 لدى CARREFOUR');
    final row = (await db.getTransactions()).single;
    final before = await db.getCategories();
    final foodId = before.singleWhere((c) => c['slug'] == 'food')['id'];

    // The UI track's 50-concept union will arrive as a bigger list; two of its
    // concepts are separate here where this build had one.
    final added = await db.syncCategoryRegistry(<TransactionCategory>[
      ...kDefaultCategories,
      const TransactionCategory(slug: 'food_dining_out', nameAr: 'مطاعم', nameEn: 'Restaurants', iconKey: 'restaurant'),
      const TransactionCategory(slug: 'groceries', nameAr: 'بقالة', nameEn: 'Groceries', iconKey: 'shopping_basket'),
    ]);
    expect(added, 2);

    final after = await db.getCategories();
    expect(after, hasLength(before.length + 2));
    // Existing rows keep their id, so a stored choice still resolves.
    expect(after.singleWhere((c) => c['slug'] == 'food')['id'], foodId);
    expect((await db.getTransactions()).single['category_id'], foodId);

    // Syncing again adds nothing.
    expect(await db.syncCategoryRegistry(kDefaultCategories), 0);
    expect(await db.getCategories(), hasLength(after.length));
    expect(row['category_source'], 'auto');
  });

  test('a hand-picked category is never overwritten by a later pass', () async {
    final db = await freshDb();
    addTearDown(db.closeForTesting);
    await db.processIncomingSms('CIB', 'تم خصم مبلغ 250.00 جم من بطاقتك ***7655 لدى CARREFOUR');
    final row = (await db.getTransactions()).single;
    final categories = await db.getCategories();
    final health = categories.singleWhere((c) => c['slug'] == 'health');
    final food = categories.singleWhere((c) => c['slug'] == 'food');

    expect(await db.setTransactionCategory(row['id'] as int, health['id'] as int), isTrue);
    expect(await db.applySuggestedCategories(), 0);

    final after = (await db.getTransactions()).single;
    expect(after['category_id'], health['id']);
    expect(after['category_source'], 'manual');
    expect(after['category_id'], isNot(food['id']));
  });

  test('the suggestion pass fills rows that have no category yet', () async {
    final db = await freshDb();
    addTearDown(db.closeForTesting);
    final database = await db.database;
    await database.insert('transactions', <String, dynamic>{
      'title': 'UBER',
      'type': 'debit',
      'amount': 60.0,
      'category': 'مصاريف عامة',
      'raw_sms': 'trip',
      'created_at': DateTime.utc(2026, 12, 1).toIso8601String(),
      'category_source': 'legacy',
    });
    expect(await db.applySuggestedCategories(), 1);
    final row = (await db.getTransactions()).single;
    final categories = await db.getCategories();
    expect(row['category_id'], categories.singleWhere((c) => c['slug'] == 'transport')['id']);
  });

  test('a version 2 file seeds categories and leaves its rows alone', () async {
    final dir = Directory.systemTemp.createTempSync('sw_v3cat');
    addTearDown(() => dir.deleteSync(recursive: true));
    final path = '${dir.path}/smart_wallet_egypt_approved.db';

    final v2 = await databaseFactory.openDatabase(
      path,
      options: OpenDatabaseOptions(
        version: 2,
        onCreate: (db, version) async {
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
              source_sender TEXT,
              received_at TEXT,
              dedupe_key TEXT UNIQUE,
              created_at TEXT NOT NULL
            )
          ''');
          await db.insert('transactions', <String, dynamic>{
            'id': 1,
            'account_id': null,
            'title': 'CARREFOUR',
            'type': 'debit',
            'amount': 100.0,
            'category': 'طعام وبقالة',
            'raw_sms': 'old sms',
            'created_at': '2026-12-01T10:00:00.000',
          });
        },
      ),
    );
    await v2.close();

    final db = await DatabaseService.openForTesting(path: path);
    addTearDown(db.closeForTesting);
    expect(await db.getCategories(), hasLength(11));
    final row = (await db.getTransactions()).single;
    expect(row['category'], 'طعام وبقالة', reason: 'the old text column is untouched');
    expect(row['category_id'], isNull, reason: 'the migration fills no row');
    expect(row['category_source'], 'legacy');
  });

  test('a backup carrying an unknown slug lands in other instead of failing', () async {
    final db = await freshDb();
    addTearDown(db.closeForTesting);
    final backup = jsonEncode(<String, dynamic>{
      'accounts': <Map<String, dynamic>>[],
      'transactions': <Map<String, dynamic>>[
        <String, dynamic>{
          'title': 'OLD SHOP',
          'type': 'debit',
          'amount': 10.0,
          'category': 'تسوق واشتراكات',
          'raw_sms': 'old row',
          'created_at': '2026-12-01T10:00:00.000',
          'category_slug': 'internet',
          'category_source': 'manual',
        },
      ],
    });
    expect(await db.restoreBackupJson(backup), 1);
    final row = (await db.getTransactions()).single;
    final other = (await db.getCategories()).singleWhere((c) => c['slug'] == 'other');
    expect(row['category_id'], other['id']);
    expect(row['category_source'], 'manual');
  });

  test('a category survives export and restore, by slug not by row id', () async {
    final db = await freshDb();
    addTearDown(db.closeForTesting);
    await db.processIncomingSms('CIB', 'تم خصم مبلغ 250.00 جم من بطاقتك ***7655 لدى CARREFOUR');
    final row = (await db.getTransactions()).single;
    final categories = await db.getCategories();
    final bills = categories.singleWhere((c) => c['slug'] == 'bills');
    await db.setTransactionCategory(row['id'] as int, bills['id'] as int);
    final backup = await db.exportBackupJson();

    final restored = await freshDb();
    addTearDown(restored.closeForTesting);
    expect(await restored.restoreBackupJson(backup), 1);
    final restoredRow = (await restored.getTransactions()).single;
    final restoredCategories = await restored.getCategories();
    expect(restoredRow['category_source'], 'manual');
    expect(
      restoredRow['category_id'],
      restoredCategories.singleWhere((c) => c['slug'] == 'bills')['id'],
    );
  });
}
