// من اختار التصنيف: التطبيق وقت الاستيراد، ولا المستخدم لما يعدّل الصف.
// العمود موجود من v7، والاختبار ده بيثبت إنه بيتكتب صح في الحالتين وإن
// «تراجع» بيرجّعه زي ما كان.
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/main.dart' as app;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'db_isolation.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(isolateTestDatabases);
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  final db = app.DatabaseService.instance;

  setUp(() async {
    await db.clearAllForTesting();
  });

  Future<Map<String, Object?>> row(int id) async {
    final Database raw = await db.database;
    final List<Map<String, Object?>> rows =
        await raw.query('transactions', where: 'id = ?', whereArgs: <Object?>[id]);
    return rows.single;
  }

  test('an imported row is auto, an edited one is manual, undo puts it back',
      () async {
    final Database raw = await db.database;
    final int id = await raw.insert('transactions', <String, Object?>{
      'title': 'CARREFOUR',
      'type': 'debit',
      'amount': 380.0,
      'category': 'بقالة',
      'raw_sms': 'CIB: تم خصم 380.00 لدى CARREFOUR',
      'received_at': DateTime.now().toIso8601String(),
      'balance_applied': 0,
      'category_source': 'auto',
      'created_at': DateTime.now().toIso8601String(),
    });

    expect((await row(id))['category_source'], 'auto');

    await db.updateTransactionFields(id, category: 'طعام');
    final Map<String, Object?> edited = await row(id);
    expect(edited['category'], 'طعام');
    expect(edited['category_source'], 'manual');

    await db.restoreTransactionFields(
      id,
      type: 'debit',
      title: 'CARREFOUR',
      category: 'بقالة',
      categorySource: 'auto',
      accountId: null,
    );
    final Map<String, Object?> restored = await row(id);
    expect(restored['category'], 'بقالة');
    expect(restored['category_source'], 'auto');
  });

  test('an edit that does not touch the category leaves the source alone',
      () async {
    final Database raw = await db.database;
    final int id = await raw.insert('transactions', <String, Object?>{
      'title': 'UBER',
      'type': 'debit',
      'amount': 95.0,
      'category': 'مواصلات',
      'raw_sms': 'NBE: خصم 95.00 لدى UBER',
      'received_at': DateTime.now().toIso8601String(),
      'balance_applied': 0,
      'category_source': 'auto',
      'created_at': DateTime.now().toIso8601String(),
    });

    await db.updateTransactionFields(id, title: 'UBER TRIP');
    final Map<String, Object?> edited = await row(id);
    expect(edited['title'], 'UBER TRIP');
    expect(edited['category_source'], 'auto');
  });
}
