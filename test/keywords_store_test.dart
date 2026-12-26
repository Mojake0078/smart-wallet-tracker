// تخزين قايمة الكلمات: قاعدة البيانات، والترحيل، وشيل الكلمة.
//
// أهم اختبار هنا هو اللي على الشيل: الكلمة لما تتشال، الرسايل اللي كانت
// اتقبلت بيها بتفضل حركات بمبالغها، وبتظهر في قايمة اللي اتشال بكلمته —
// يعني ما بتختفيش من المجاميع ولا من القوايم.
import 'package:smart_bank_tracker_egypt/money_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/keywords.dart';
import 'package:smart_bank_tracker_egypt/keywords_store.dart';
import 'package:smart_bank_tracker_egypt/main.dart' as app;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'db_isolation.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(isolateTestDatabases);
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  Future<app.DatabaseService> open() => app.DatabaseService.openForTesting();

  test('الترحيل بيعمل جدول الكلمات وعمود الكلمة على المعاملة', () async {
    final db = await open();
    addTearDown(db.closeForTesting);
    final raw = await db.database;
    final tables = await raw.rawQuery(
      "SELECT name FROM sqlite_master WHERE type='table' AND name='keywords'",
    );
    expect(tables, isNotEmpty);
    final columns = await raw.rawQuery('PRAGMA table_info(transactions)');
    expect(columns.any((c) => c['name'] == 'keyword_word'), isTrue);
  });

  test('القايمة بتبدأ بالجاهزة بس، وكلمات المستخدم فاضية', () async {
    final db = await open();
    addTearDown(db.closeForTesting);
    final store = await db.keywordsStore();
    final entries = await store.entries();
    expect(entries.length, seedKeywordEntries().length);
    expect(entries.every((e) => e.builtIn), isTrue);
  });

  test('الكلمة بتتكتب بحسابها، وبتغلب الجاهزة اللي بنفس الكتابة', () async {
    final db = await open();
    addTearDown(db.closeForTesting);
    await db.addAccount(
      bankName: 'CIB',
      accountType: 'credit_card',
      last4: '6520',
      initialBalance: 5000,
    );
    final store = await db.keywordsStore();

    final mine = await store.add(
      word: 'خصم',
      meaning: KeywordMeaning.income,
      accountId: 1,
    );
    expect(mine.id, isNotNull);

    final entries = await store.entries();
    // «خصم» ظهرت مرة واحدة: بمعناه هو، في الأول.
    expect(
      entries.where((e) => foldKeyword(e.word) == foldKeyword('خصم')).length,
      1,
    );
    expect(entries.first.word, 'خصم');
    expect(entries.first.meaning, KeywordMeaning.income);
    expect(entries.first.accountLabel, contains('6520'));
    expect(entries.length, seedKeywordEntries().length);
  });

  test('الكلمة ما بتنشئش حساب: حساب مش موجود بيترفض', () async {
    final db = await open();
    addTearDown(db.closeForTesting);
    final store = await db.keywordsStore();
    expect(
      () => store.add(
        word: 'كشف',
        meaning: KeywordMeaning.expense,
        accountId: 99,
      ),
      throwsA(isA<StateError>()),
    );
    expect((await store.entries()).length, seedKeywordEntries().length);
  });

  test('شيل الكلمة بيسيب الرسايل اللي قبلتها حركات، وبيوريها', () async {
    final db = await open();
    addTearDown(db.closeForTesting);
    await db.addAccount(
      bankName: 'CIB',
      accountType: 'credit_card',
      last4: '6520',
      initialBalance: 5000,
    );
    final store = await db.keywordsStore();
    final mine = await store.add(
      word: 'كشف',
      meaning: KeywordMeaning.expense,
      accountId: 1,
    );

    final raw = await db.database;
    final now = DateTime(2026, 12, 14, 10).toIso8601String();
    await raw.insertPounds('transactions', <String, Object?>{
      'account_id': 1,
      'title': 'كشف',
      'type': 'debit',
      'amount': 120.0,
      'category': 'مصاريف عامة',
      'raw_sms': 'كشف حسابك الشهري جاهز',
      'source_sender': 'cib',
      'received_at': now,
      'created_at': now,
      'keyword_word': 'كشف',
    });

    expect(await store.acceptedCount('كشف'), 1);
    expect(await store.messagesWithoutTheirWord(), isEmpty);

    await store.remove(mine.id!);

    // الحركة فضلت بمبلغها.
    final rows = await raw.query('transactions');
    expect(rows.length, 1);
    expect(rows.first['amount'], 12000);

    // وبقت ظاهرة في «رسايل اتشالت من الكلمات».
    final orphaned = await store.messagesWithoutTheirWord();
    expect(orphaned.length, 1);
    expect(orphaned.first['keyword_word'], 'كشف');
    // القايمة بتعرض المبلغ جنيه للجنيه في «رسايل اتشالت من الكلمات»، زي
    // باقي الشاشات: 120.0 مش 12000 (القرش اللي في العمود).
    expect(orphaned.first['amount'], 120.0);
  });
}
