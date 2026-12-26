// وحدة الفلوس على حدود سطح الشاشة الرئيسية.
//
// الودجت بيقرا أرقام الشهر من نفس جدول المعاملات، والقاعدة بتحملها بالقرش.
// الاختبار ده على القاعدة الحقيقية (مش مصدر مزيف)، عشان يمسك الفرق اللي
// بيضيع لما الاختبارات التانية بتغذي الأسطح بأرقام جاهزة بالجنيه:
// إجمالي الشهر في الودجت لازم يساوي اللي التطبيق بيعرضه، مش ١٠٠ ضعفه.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/main.dart' as app;
import 'package:smart_bank_tracker_egypt/money_format.dart';
import 'package:smart_bank_tracker_egypt/money_storage.dart';
import 'package:smart_bank_tracker_egypt/tracks/surface/surface_publisher.dart';
import 'package:smart_bank_tracker_egypt/tracks/surface/surface_snapshot.dart';
import 'package:smart_bank_tracker_egypt/tracks/surface/surface_store.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../db_isolation.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(isolateTestDatabases);
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  late app.DatabaseService db;
  late Directory dir;
  late SurfaceFiles files;
  late Database raw;

  setUp(() async {
    db = await app.DatabaseService.openForTesting();
    raw = await db.database;
    await db.addAccount(
      bankName: 'CIB',
      accountType: 'debit_card',
      last4: '4512',
      initialBalance: 5000,
    );
    final int accountId = (await raw.query('accounts')).single['id']! as int;
    // بنكتب بمحرر التطبيق نفسه (الجنيه اللي جاي بيتحول قرش مرة واحدة).
    await raw.insertPounds('transactions', <String, Object?>{
      'account_id': accountId,
      'title': 'سوبر ماركت',
      'type': 'debit',
      'amount': 1200.0,
      'category': 'مصاريف عامة',
      'raw_sms': 'شراء بمبلغ 1200 جنيه',
      'source_sender': 'cib',
      'received_at': DateTime(2026, 12, 17, 12).toIso8601String(),
      'created_at': DateTime(2026, 12, 17, 12).toIso8601String(),
    });
    dir = await Directory.systemTemp.createTemp('ora_surface_units_');
    files = SurfaceFiles(dir);
  });

  tearDown(() async {
    await db.closeForTesting();
    if (await dir.exists()) await dir.delete(recursive: true);
  });

  test('مصدر أرقام الودجت بيرجّع المبلغ بالجنيه زي الشاشة', () async {
    final DatabaseSurfaceDataSource source = DatabaseSurfaceDataSource(raw);
    final List<Map<String, dynamic>> rows = await source.transactionsInMonth(
      DateTime(2026, 12, 1),
    );

    expect(rows.length, 1);
    expect(rows.single['amount'], 1200.0);
  });

  test('إجمالي الشهر اللي الودجت بيعرضه هو نفس رقم التطبيق', () async {
    final SurfacePublisher publisher = SurfacePublisher(
      source: DatabaseSurfaceDataSource(raw),
      files: files,
      clock: () => DateTime(2026, 12, 17, 16, 0),
    );

    final SurfaceSnapshot? snapshot = await publisher.publish();

    expect(snapshot, isNotNull);
    expect(snapshot!.expenseText, formatMoney(1200));
    expect(snapshot.expenseText, contains('1,200.00'));
    expect(snapshot.hasNumbers, isTrue);
  });
}
