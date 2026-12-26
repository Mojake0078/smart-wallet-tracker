// تصنيفات المستخدم: جدول لوحده، وترقية v3 -> v4 إضافة بس — الحسابات
// والمعاملات بتفضل زي ما هي، والتصنيف اللي المستخدم كتبه بيفضل بعد إعادة الفتح.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:smart_bank_tracker_egypt/main.dart' as app;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'db_isolation.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(isolateTestDatabases);
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  test('a version 3 database upgrades to 4 and keeps its accounts', () async {
    final Directory dir = await Directory.systemTemp.createTemp('swt_v3_');
    final String path = p.join(dir.path, 'old.db');

    // ملف نسخة 3 مبني بالإيد: نفس الجداول اللي التطبيق كان بيعملها.
    final Database old = await openDatabase(
      path,
      version: 3,
      onCreate: (Database db, int version) async {
        await db.execute('''
        CREATE TABLE accounts (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          bank_name TEXT NOT NULL,
          account_type TEXT NOT NULL,
          last4 TEXT NOT NULL,
          balance REAL NOT NULL,
          closed_at TEXT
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
      },
    );
    await old.insert('accounts', <String, Object?>{
      'bank_name': 'CIB',
      'account_type': 'credit_card',
      'last4': '6520',
      'balance': 48759.50,
    });
    await old.insert('transactions', <String, Object?>{
      'title': 'CARREFOUR',
      'type': 'debit',
      'amount': 1240.50,
      'category': 'طعام وبقالة',
      'raw_sms': 'x',
      'created_at': DateTime.now().toIso8601String(),
    });
    await old.close();

    final app.DatabaseService svc = await app.DatabaseService.openForTesting(
      path: path,
    );
    addTearDown(svc.closeForTesting);

    final List<Map<String, dynamic>> accounts = await svc.getAccounts();
    expect(accounts.length, 1, reason: 'الترقية ما تلمسش الحسابات');
    expect(accounts.first['last4'], '6520');
    final List<Map<String, dynamic>> txs = await svc.getTransactions();
    expect(txs.length, 1, reason: 'ولا المعاملات');

    // والجدول الجديد موجود وفاضي.
    expect(await svc.customCategories(), isEmpty);

    // تصنيف مخصص بيتحفظ، وبيرجع مرة واحدة لو نفس الاسم اتكتب تاني.
    final int id = await svc.addCustomCategory('مدرسة الولاد');
    expect(await svc.addCustomCategory('مدرسة الولاد'), id);
    final List<Map<String, dynamic>> custom = await svc.customCategories();
    expect(custom.length, 1);
    expect(custom.first['name'], 'مدرسة الولاد');

    // وبعد إعادة الفتح لسه هناك.
    await svc.closeForTesting();
    final app.DatabaseService again = await app.DatabaseService.openForTesting(
      path: path,
    );
    addTearDown(again.closeForTesting);
    final List<Map<String, dynamic>> after = await again.customCategories();
    expect(after.length, 1);
    expect(after.first['name'], 'مدرسة الولاد');
    await dir.delete(recursive: true);
  });

  test('an empty name is refused instead of stored', () async {
    final app.DatabaseService svc = await app.DatabaseService.openForTesting();
    addTearDown(svc.closeForTesting);
    expect(() => svc.addCustomCategory('   '), throwsArgumentError);
  });
}
