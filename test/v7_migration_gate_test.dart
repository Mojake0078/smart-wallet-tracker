// بوابة v7 — التلاتة اللي بتتقفل بالتشغيل مش بالمراجعة.
//
// الفيكستشر test/fixtures/db_v6_full.db متولّد من كود 1.3.0 نفسه
// (tool/make_db_v6_fixture_test.dart)، ومش مكتوب بالإيد. اللي تحت بيفتح نسخة
// منه بالكود الجديد ويقارن قبل/بعد.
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
    final int version = await raw.getVersion();
    final List<Map<String, Object?>> txs =
        await raw.query('transactions', orderBy: 'id');
    final List<Map<String, Object?>> accounts =
        await raw.query('accounts', orderBy: 'id');
    final List<Map<String, Object?>> custom = await raw.query('custom_categories');
    final List<Map<String, Object?>> meta = await raw.query('app_meta');
    await raw.close();
    return <String, Object?>{
      'version': version,
      'txs': txs,
      'accounts': accounts,
      'custom': custom,
      'meta': meta,
    };
  }

  test('gate 1: v6 → v7 keeps every row, zeroes balance_applied, marks legacy', () async {
    final Map<String, Object?> before = await snapshotBefore();
    expect(before['version'], 6, reason: 'الفيكستشر لازم يكون v6 فعلاً');
    final List<Map<String, Object?>> txsBefore =
        (before['txs']! as List<Map<String, Object?>>);
    expect(txsBefore, hasLength(8));

    final DatabaseService db = await DatabaseService.openForTesting(path: path);
    addTearDown(db.closeForTesting);
    final Database handle = await db.database;

    expect(await handle.getVersion(), 7, reason: 'الفتح لازم يرقّي لـv7');

    // ١. الصفوف زي ما هي.
    final List<Map<String, Object?>> txsAfter = await db.getTransactions();
    expect(txsAfter, hasLength(txsBefore.length));
    for (final Map<String, Object?> old in txsBefore) {
      final Map<String, Object?> now =
          txsAfter.firstWhere((Map<String, Object?> t) => t['id'] == old['id']);
      expect(now['amount'], old['amount']);
      expect(now['type'], old['type']);
      expect(now['category'], old['category']);
      expect(now['raw_sms'], old['raw_sms']);
      expect(now['dedupe_key'], old['dedupe_key']);
      expect(now['account_id'], old['account_id']);
      // ٢. العمودين الجديدين: 0 و legacy لكل صف قديم.
      expect(now['balance_applied'], 0,
          reason: 'صف قديم محدش يعرف إن كان حرّك رصيد، فبيبدأ 0');
      expect(now['category_source'], 'legacy');
    }

    // ٣. مفيش رصيد بيتحرك.
    final List<Map<String, dynamic>> accounts = await db.getAccounts();
    expect(accounts, hasLength(5));
    for (final Map<String, dynamic> account in accounts) {
      final String last4 = account['last4'] as String;
      expect((account['balance'] as num).toDouble(), _expectedBalances[last4],
          reason: 'رصيد $last4 اتحرك في الترحيل');
    }
    final Map<String, dynamic> closed =
        accounts.firstWhere((Map<String, dynamic> a) => a['last4'] == '3091');
    expect(closed['closed_at'], isNotNull, reason: 'الحساب المقفول بيفضل مقفول');

    // ٤. التصنيفات: المخصصة لسه موجودة، وكل تصنيف محفوظ على صف بيتحل للـregistry.
    expect(await db.customCategories(), hasLength(2));
    for (final Map<String, Object?> tx in txsAfter) {
      final AppCategory resolved = categoryById(tx['category'] as String?);
      expect(resolved.id, isNotEmpty,
          reason: 'التصنيف ${tx['category']} مابقاش بيتحل بعد الترقية');
    }
    expect((await handle.query('app_meta')), hasLength(1),
        reason: 'علامة آخر استيراد بتفضل');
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
      for (final Map<String, dynamic> row in rows)
        (row['amount'] as num).toDouble(): row,
    };
    expect(byAmount[100.0]!['balance_applied'], 1);
    expect(byAmount[100.0]!['category_source'], 'auto');
    expect(byAmount[50.0]!['balance_applied'], 0,
        reason: 'الاستيراد التاريخي مابيحركش رصيد فمينفعش يقول اتحرّك');
    expect(byAmount[70.0]!['balance_applied'], 0,
        reason: 'صف من غير حساب مطابق مايتحسبش متطبّق');
    expect(byAmount[70.0]!['account_id'], isNull);

    // الرصيد اتغيّر مرة واحدة بس: 1000 - 100.
    expect((await db.getAccounts()).single['balance'], 900);
  });

  test('the migration is idempotent when it runs twice', () async {
    final DatabaseService db = await DatabaseService.openForTesting(path: path);
    addTearDown(db.closeForTesting);
    final Database handle = await db.database;
    await DatabaseService.migrateV6ToV7(handle);
    await DatabaseService.migrateV6ToV7(handle);
    final List<Map<String, Object?>> columns =
        await handle.rawQuery('PRAGMA table_info(transactions)');
    final List<String> names = columns
        .map((Map<String, Object?> c) => (c['name'] ?? '').toString())
        .toList();
    expect(names.where((String n) => n == 'balance_applied'), hasLength(1));
    expect(names.where((String n) => n == 'category_source'), hasLength(1));
    expect(await handle.getVersion(), 7);
  });
}
