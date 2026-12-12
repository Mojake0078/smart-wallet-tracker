// بوابة v7 — الشروط السبعة اللي بتتقفل بتشغيل مش بمراجعة كود.
//
// الفيكستشر test/fixtures/db_v6_full.db متولّد من كود 1.3.0 نفسه
// (tool/make_db_v6_fixture_test.dart)، ومش مكتوب بالإيد. اللي تحت بيفتح نسخة
// منه بالكود الجديد ويقارن قبل/بعد، وبيغطي البنود ١، ٢، ٣، ٤، ٧ من البوابة.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/categories.dart';
import 'package:smart_bank_tracker_egypt/main.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

const String _fixturePath = 'test/fixtures/db_v6_full.db';

/// الأرصدة اللي الفيكستشر اتولّد بيها من كود 1.3.0. أي حركة في الترحيل
/// بتكسر الأرقام دي.
const Map<String, double> _expectedBalances = <String, double>{
  '4512': 32500.0,
  '6520': 48439.5,
  '3091': 4360.0,
  '3321': 11550.0,
  '7777': 4360.0,
};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  late Directory dir;
  late String path;

  setUp(() {
    dir = Directory.systemTemp.createTempSync('sw_v7_gate');
    path = '${dir.path}/db_v6_full.db';
    File(_fixturePath).copySync(path);
  });

  tearDown(() {
    if (dir.existsSync()) dir.deleteSync(recursive: true);
  });

  Future<Map<String, Object?>> snapshotBefore() async {
    // فتح من غير رقم إصدار: مفيش ترحيل، إحنا بنقرأ الـv6 زي ما هو.
    final Database raw = await databaseFactory.openDatabase(path);
    final int userVersion =
        (await raw.rawQuery('PRAGMA user_version')).first.values.first as int;
    final List<Map<String, Object?>> txs = await raw.query('transactions', orderBy: 'id');
    final List<Map<String, Object?>> accounts = await raw.query('accounts', orderBy: 'id');
    final List<Map<String, Object?>> custom = await raw.query('custom_categories');
    final List<Map<String, Object?>> meta = await raw.query('app_meta');
    final List<Map<String, Object?>> masters = await raw.rawQuery(
        "SELECT name FROM sqlite_master WHERE type = 'table' ORDER BY name");
    await raw.close();
    return <String, Object?>{
      'user_version': userVersion,
      'txs': txs,
      'accounts': accounts,
      'custom': custom,
      'meta': meta,
      'tables': masters.map((Map<String, Object?> r) => r['name']).toList(),
    };
  }

  test('gate 1: v6 to v7 keeps every row, every balance, and defaults the new columns',
      () async {
    final Map<String, Object?> before = await snapshotBefore();
    expect(before['user_version'], 6, reason: 'الفيكستشر لازم يكون v6 فعلاً');
    final List<Map<String, Object?>> txsBefore = before['txs']! as List<Map<String, Object?>>;
    final List<Map<String, Object?>> accountsBefore =
        before['accounts']! as List<Map<String, Object?>>;
    final List<Map<String, Object?>> customBefore =
        before['custom']! as List<Map<String, Object?>>;
    expect(txsBefore, hasLength(8));

    final DatabaseService db = await DatabaseService.openForTesting(path: path);
    addTearDown(db.closeForTesting);
    final Database handle = await db.database;

    final int userVersion =
        (await handle.rawQuery('PRAGMA user_version')).first.values.first as int;
    expect(userVersion, 7, reason: 'الفتح لازم يرقّي لـv7');
    expect(await handle.getVersion(), 7);

    // ١. نفس عدد الصفوف في كل جدول.
    expect(await db.getAccounts(), hasLength(accountsBefore.length));
    final List<Map<String, Object?>> txsAfter = await db.getTransactions();
    expect(txsAfter, hasLength(txsBefore.length));
    expect(await db.customCategories(), hasLength(customBefore.length));
    expect(await handle.query('app_meta'), hasLength(1));

    // ٢. كل صف زي ما هو، والعمودين الجديدين بقيمهم الافتراضية.
    for (final Map<String, Object?> old in txsBefore) {
      final Map<String, Object?> now =
          txsAfter.firstWhere((Map<String, Object?> t) => t['id'] == old['id']);
      expect(now['amount'], old['amount']);
      expect(now['type'], old['type']);
      expect(now['category'], old['category']);
      expect(now['raw_sms'], old['raw_sms']);
      expect(now['dedupe_key'], old['dedupe_key']);
      expect(now['account_id'], old['account_id']);
      expect(now['balance_applied'], 0,
          reason: 'صف قديم محدش يعرف إن كان حرّك رصيد، فبيبدأ 0 ومحدش يطبّقه');
      expect(now['category_source'], 'legacy');
    }

    // ٣. كل رصيد زي ما هو بالقرش.
    final List<Map<String, dynamic>> accounts = await db.getAccounts();
    for (final Map<String, dynamic> account in accounts) {
      final String last4 = account['last4'] as String;
      expect((account['balance'] as num).toDouble(), _expectedBalances[last4],
          reason: 'رصيد $last4 اتحرك في الترحيل');
    }
    final Map<String, dynamic> closed =
        accounts.firstWhere((Map<String, dynamic> a) => a['last4'] == '3091');
    expect(closed['closed_at'], isNotNull, reason: 'الحساب المقفول بيفضل مقفول');

    // ٤. التصنيفات: نظام واحد، والتصنيفات المحفوظة بتتحل.
    for (final Map<String, Object?> tx in txsAfter) {
      final AppCategory resolved = categoryById(tx['category'] as String?);
      expect(resolved.id, isNotEmpty,
          reason: 'التصنيف ${tx['category']} مابقاش بيتحل بعد الترقية');
    }

    // ٥. فتح تاني للملف: ولا صف اتحوّل لـ1، ولا رصيد اتحرك.
    await db.closeForTesting();
    final DatabaseService again = await DatabaseService.openForTesting(path: path);
    addTearDown(again.closeForTesting);
    final List<Map<String, dynamic>> reopened = await again.getTransactions();
    expect(reopened.every((Map<String, dynamic> t) => t['balance_applied'] == 0), isTrue,
        reason: 'الترحيل مابيطبّقش صفوف قديمة تلقائي');
    for (final Map<String, dynamic> account in await again.getAccounts()) {
      expect((account['balance'] as num).toDouble(), _expectedBalances[account['last4'] as String]);
    }
  });

  test('gate 2: a v6 file opens without the downgrade error', () async {
    final DatabaseService db = await DatabaseService.openForTesting(path: path);
    addTearDown(db.closeForTesting);
    // الفتح نفسه هو الاختبار: قبل v7 كان `version: 3` بيرمي
    // `Can't downgrade database from version 6 to 3`.
    expect(await (await db.database).getVersion(), 7);
    expect(await db.getTransactions(), hasLength(8));
  });

  test('gate 3: the import path is the only writer of balance_applied', () async {
    final DatabaseService db = await DatabaseService.openForTesting();
    addTearDown(db.closeForTesting);
    await db.addAccount(
        bankName: 'NBE', accountType: 'bank_account', last4: '4512', initialBalance: 1000);

    // صف حي بحساب مطابق: بيتطبق، فالعلامة 1.
    expect(
        await db.processIncomingSms('NBE',
            'تم خصم مبلغ 100.00 جم من حسابك رقم ***4512 بتاريخ 10/12/2026. رصيدك المتاح 900.00 جم.'),
        isTrue);
    // استيراد تاريخي: بيتحفظ من غير ما يحرّك الرصيد، فالعلامة 0.
    expect(
        await db.processIncomingSms('NBE',
            'تم خصم مبلغ 50.00 جم من حسابك رقم ***4512 بتاريخ 01/12/2026. رصيدك المتاح 950.00 جم.',
            isHistoricalImport: true),
        isTrue);
    // رسالة لحساب مش موجود: بتتحفظ بلا حساب، فالعلامة 0.
    expect(
        await db.processIncomingSms('NBE',
            'تم خصم مبلغ 70.00 جم من حسابك رقم ***9999 بتاريخ 02/12/2026. رصيدك المتاح 500.00 جم.'),
        isTrue);

    final List<Map<String, dynamic>> rows = await db.getTransactions();
    final Map<double, Map<String, dynamic>> byAmount = <double, Map<String, dynamic>>{
      for (final Map<String, dynamic> row in rows) (row['amount'] as num).toDouble(): row,
    };
    expect(byAmount[100.0]!['balance_applied'], 1);
    expect(byAmount[100.0]!['category_source'], 'auto');
    expect(byAmount[50.0]!['balance_applied'], 0,
        reason: 'الاستيراد التاريخي مابيحركش رصيد فمينفعش يقول اتحرّك');
    expect(byAmount[70.0]!['balance_applied'], 0,
        reason: 'صف من غير حساب مطابق مايتحسبش متطبّق');
    expect(byAmount[70.0]!['account_id'], isNull);
    expect((await db.getAccounts()).single['balance'], 900,
        reason: 'الرصيد اتحرك مرة واحدة بس');

    // إعادة نفس الدفعة: مفيش صف جديد ومفيش خصم تاني.
    expect(
        await db.processIncomingSms('NBE',
            'تم خصم مبلغ 100.00 جم من حسابك رقم ***4512 بتاريخ 10/12/2026. رصيدك المتاح 900.00 جم.'),
        isFalse);
    expect(await db.getTransactions(), hasLength(3));
    expect((await db.getAccounts()).single['balance'], 900);
  });

  test('gate 4: a backup without the new fields restores, and the new fields stay default',
      () async {
    final DatabaseService source = await DatabaseService.openForTesting();
    addTearDown(source.closeForTesting);
    await source.addAccount(
        bankName: 'CIB', accountType: 'credit_card', last4: '4456', initialBalance: 23002);
    await source.processIncomingSms('CIB',
        'Your credit card XXX-4456 was charged for EGP3399. Your available limit is now 19603');
    final String backup = await source.exportBackupJson();

    // نسخة البيلد (1.3.0) مابتعرفش balance_applied ولا category_source: بنشيلهم
    // من الـJSON عشان نحاكي نسخة قديمة حقيقية.
    final Map<String, dynamic> decoded =
        Map<String, dynamic>.from(jsonDecodeCompat(backup) as Map);
    for (final dynamic tx in decoded['transactions'] as List<dynamic>) {
      (tx as Map).remove('balance_applied');
      tx.remove('category_source');
    }
    final String oldStyle = jsonEncodeCompat(decoded);

    final DatabaseService target = await DatabaseService.openForTesting();
    addTearDown(target.closeForTesting);
    expect(await target.restoreBackupJson(oldStyle), 1, reason: 'مفيش كراش على مفتاح ناقص');
    final List<Map<String, dynamic>> rows = await target.getTransactions();
    expect(rows, hasLength(1));
    expect(rows.single['balance_applied'], 0,
        reason: 'الحقل الغايب بياخد الافتراضي، ومش بيتحسب كأنه اتحرّك');
    expect(rows.single['category_source'], 'legacy');
    expect((await target.getAccounts()).single['balance'], 19603);

    // استعادة نفس النسخة مرتين: مفيش صف تاني.
    expect(await target.restoreBackupJson(oldStyle), 0);
    expect(await target.getTransactions(), hasLength(1));

    // ونسخة v7 كاملة (بالحقول) بتترجع زي ما هي.
    final String v7Backup = await target.exportBackupJson();
    final DatabaseService third = await DatabaseService.openForTesting();
    addTearDown(third.closeForTesting);
    await third.restoreBackupJson(v7Backup);
    expect(await third.getTransactions(), hasLength(1));
    expect((await third.getAccounts()).single['balance'], 19603);
  });

  test('gate 7: one category system, and it is custom_categories', () async {
    final Map<String, Object?> before = await snapshotBefore();
    final List<String> tablesBefore =
        (before['tables']! as List<Object?>).map((Object? t) => t.toString()).toList();
    expect(tablesBefore, contains('custom_categories'));

    final DatabaseService db = await DatabaseService.openForTesting(path: path);
    addTearDown(db.closeForTesting);
    final Database handle = await db.database;
    final List<Map<String, Object?>> masters = await handle.rawQuery(
        "SELECT name FROM sqlite_master WHERE type = 'table' ORDER BY name");
    final List<String> tables =
        masters.map((Map<String, Object?> r) => (r['name'] ?? '').toString()).toList();

    // جدول تصنيفات واحد بالظبط، وبالاسم المتفق عليه.
    expect(tables.where((String t) => t.contains('categor')).toList(),
        <String>['custom_categories']);

    // ومفيش عمود category_id ولا هو بيشاور على جدول تاني.
    final List<Map<String, Object?>> columns =
        await handle.rawQuery('PRAGMA table_info(transactions)');
    final List<String> names = columns
        .map((Map<String, Object?> c) => (c['name'] ?? '').toString())
        .toList();
    expect(names, isNot(contains('category_id')));

    // وفحص السورس: مفيش جدول categories تاني ولا seedCategories.
    final String source = File('lib/main.dart').readAsStringSync();
    expect(source.contains('CREATE TABLE categories'), isFalse);
    expect(source.contains('seedCategories'), isFalse);
  });

  test('the migration is idempotent when it runs twice', () async {
    final DatabaseService db = await DatabaseService.openForTesting(path: path);
    addTearDown(db.closeForTesting);
    final Database handle = await db.database;
    await DatabaseService.migrateV6ToV7(handle);
    await DatabaseService.migrateV6ToV7(handle);
    final List<Map<String, Object?>> columns =
        await handle.rawQuery('PRAGMA table_info(transactions)');
    final List<String> names =
        columns.map((Map<String, Object?> c) => (c['name'] ?? '').toString()).toList();
    expect(names.where((String n) => n == 'balance_applied'), hasLength(1));
    expect(names.where((String n) => n == 'category_source'), hasLength(1));
    expect(await handle.getVersion(), 7);
  });
}

// ignore: avoid_dynamic_calls
Object? jsonDecodeCompat(String source) => const JsonCodec().decode(source);

String jsonEncodeCompat(Object? value) => const JsonEncoder.withIndent('  ').convert(value);
