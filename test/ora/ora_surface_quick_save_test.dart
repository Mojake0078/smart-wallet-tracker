// الحفظ السريع من الودجت: من إدخال على القرص لمعاملة حقيقية.
//
// اللي بيتحاسب هنا: الإدخال بيتسجل مرة واحدة بس، والحساب اللي اختاره المستخدم
// رصيده بيتحرك زي ما التطبيق بيحرّكه، والحساب اللي اتشال مابيضيّعش الإدخال،
// والإدخال الغلط بيتشال من الطابور بدل ما يقف حال الباقي.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/main.dart' as app;
import 'package:smart_bank_tracker_egypt/ora/surface/surface_quick_save.dart';
import 'package:smart_bank_tracker_egypt/ora/surface/surface_store.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../db_isolation.dart';

PendingQuickSave _entry({
  String id = 'entry-1',
  String type = 'debit',
  double amount = 75.5,
  int? accountId,
  String note = 'قهوة',
}) =>
    PendingQuickSave(
      id: id,
      type: type,
      amount: amount,
      accountId: accountId,
      note: note,
      createdAt: DateTime(2026, 12, 17, 15, 30),
    );

Future<void> _writePending(SurfaceFiles files, List<PendingQuickSave> entries) async {
  await files.directory.create(recursive: true);
  await files.pendingFile.writeAsString(
    entries.map((PendingQuickSave e) => jsonEncode(e.toJson())).join('\n'),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(isolateTestDatabases);
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  late app.DatabaseService db;
  late Directory dir;
  late SurfaceFiles files;
  late int accountId;

  setUp(() async {
    db = await app.DatabaseService.openForTesting();
    await db.addAccount(
      bankName: 'CIB',
      accountType: 'credit_card',
      last4: '6520',
      initialBalance: 1000,
    );
    final Database raw = await db.database;
    accountId = (await raw.query('accounts')).single['id']! as int;
    dir = await Directory.systemTemp.createTemp('ora_quick_save_');
    files = SurfaceFiles(dir);
  });

  tearDown(() async {
    await db.closeForTesting();
    if (await dir.exists()) await dir.delete(recursive: true);
  });

  Future<double> balanceOf(int id) async {
    final Database raw = await db.database;
    final List<Map<String, Object?>> rows =
        await raw.query('accounts', where: 'id = ?', whereArgs: <Object?>[id]);
    return (rows.single['balance']! as num).toDouble();
  }

  test('إدخال مصروف بيتسجل معاملة والرصيد بينقص', () async {
    await _writePending(files, <PendingQuickSave>[
      _entry(accountId: accountId),
    ]);

    final QuickSaveReport report = await QuickSaveDrainer(
      database: await db.database,
      files: files,
      clock: () => DateTime(2026, 12, 17, 16, 0),
    ).drain();

    expect(report.booked, 1);
    expect(report.dropped, isEmpty);

    final List<Map<String, dynamic>> rows = await db.getTransactions();
    expect(rows.length, 1);
    final Map<String, dynamic> tx = rows.single;
    expect(tx['type'], 'debit');
    expect(tx['amount'], 75.5);
    expect(tx['title'], 'قهوة');
    expect(tx['account_id'], accountId);
    expect(tx['category'], kQuickSaveExpenseCategory);
    expect(tx['raw_sms'], kQuickSaveSourceNote);
    expect(tx['manual_account_choice'], 1);
    expect(await balanceOf(accountId), 1000 - 75.5);

    // الطابور اتفضّى: الإدخال ما يتسجلش تاني في الفتحة الجاية.
    expect(await files.readPending(), isEmpty);
  });

  test('إدخال دخل بيزوّد الرصيد وبياخد تصنيف الدخل', () async {
    await _writePending(files, <PendingQuickSave>[
      _entry(id: 'entry-income', type: 'credit', amount: 200, accountId: accountId),
    ]);

    await QuickSaveDrainer(database: await db.database, files: files).drain();

    final Map<String, dynamic> tx = (await db.getTransactions()).single;
    expect(tx['type'], 'credit');
    expect(tx['category'], kQuickSaveIncomeCategory);
    expect(await balanceOf(accountId), 1200);
  });

  test('نفس الإدخال ما بيتسجلش مرتين لو الطابور اتقرا تاني', () async {
    await _writePending(files, <PendingQuickSave>[
      _entry(accountId: accountId),
    ]);
    await QuickSaveDrainer(database: await db.database, files: files).drain();

    // الودجت كتب نفس الإدخال تاني (نفس المعرّف) قبل ما التطبيق يقفل.
    await _writePending(files, <PendingQuickSave>[
      _entry(accountId: accountId),
    ]);
    final QuickSaveReport second =
        await QuickSaveDrainer(database: await db.database, files: files).drain();

    expect(second.booked, 0);
    expect(second.alreadyBooked, 1);
    expect((await db.getTransactions()).length, 1);
    expect(await balanceOf(accountId), 1000 - 75.5);
  });

  test('حساب اتشال: الإدخال بيتسجل من غير حساب بدل ما يضيع', () async {
    await _writePending(files, <PendingQuickSave>[
      _entry(id: 'entry-orphan', accountId: 9999),
    ]);

    final QuickSaveReport report =
        await QuickSaveDrainer(database: await db.database, files: files).drain();

    expect(report.booked, 1);
    final Map<String, dynamic> tx = (await db.getTransactions()).single;
    expect(tx['account_id'], isNull);
    expect(tx['manual_account_choice'], 0);
    expect(await balanceOf(accountId), 1000);
  });

  test('إدخال بمبلغ مش صالح بيتشال من الطابور من غير معاملة', () async {
    await _writePending(files, <PendingQuickSave>[
      _entry(id: 'bad-1', amount: 0),
      _entry(id: 'bad-2', amount: -20),
      _entry(id: 'good', amount: 30, accountId: accountId),
    ]);

    final QuickSaveReport report =
        await QuickSaveDrainer(database: await db.database, files: files).drain();

    expect(report.booked, 1);
    expect(report.dropped.length, 2);
    expect((await db.getTransactions()).single['amount'], 30);
    expect(await files.readPending(), isEmpty);
  });

  test('سطر مكسور في الطابور ما بيوقفش الإدخال اللي بعده', () async {
    await files.directory.create(recursive: true);
    await files.pendingFile.writeAsString(
      '{"id":"broken"\n'
      '${jsonEncode(_entry(id: 'entry-ok', amount: 12, accountId: accountId).toJson())}',
    );

    final QuickSaveReport report =
        await QuickSaveDrainer(database: await db.database, files: files).drain();

    expect(report.booked, 1);
    expect((await db.getTransactions()).single['amount'], 12);
    expect(await files.readPending(), isEmpty);
  });

  test('السطر اللي ورقة الودجت بتكتبه بيتقرا وبيتسجل زي ما هو', () async {
    // نفس الشكل اللي OraQuickSaveActivity بيكتبه: مفتاح id، نوع، مبلغ،
    // account_id أو null، ملاحظة، ووقت محلي بدون منطقة زمنية.
    await files.directory.create(recursive: true);
    await files.pendingFile.writeAsString(
      '{"id":"0b6f4c7e-1111-4222-8333-944455556666","type":"debit",'
      '"amount":75.5,"account_id":$accountId,"note":"قهوة",'
      '"created_at":"2026-12-17T15:40:12.123"}\n',
    );

    final QuickSaveReport report =
        await QuickSaveDrainer(database: await db.database, files: files).drain();

    expect(report.booked, 1);
    final Map<String, dynamic> tx = (await db.getTransactions()).single;
    expect(tx['amount'], 75.5);
    expect(tx['title'], 'قهوة');
    expect(tx['received_at'], '2026-12-17T15:40:12.123');
    expect(await balanceOf(accountId), 1000 - 75.5);
  });

  test('أثر الإدخال على الرصيد زي قاعدة التطبيق نفسها', () {
    for (final String type in <String>['debit', 'credit', 'transfer']) {
      expect(
        quickSaveBalanceEffect(type, 250),
        app.DatabaseService.balanceEffectOf(type, 250),
        reason: type,
      );
    }
  });

  test('تصنيف الإدخال السريع تصنيف معروف للتطبيق', () {
    expect(quickSaveCategoryMatchesKind(kQuickSaveExpenseCategory, income: false),
        isTrue);
    expect(quickSaveCategoryMatchesKind(kQuickSaveIncomeCategory, income: true),
        isTrue);
  });
}
