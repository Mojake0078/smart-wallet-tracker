// النسخة الاحتياطية لازم تكون ملف عادي: نصدّر، نكتبه على القرص، نمسح كل حاجة
// (زي إعادة تثبيت)، ونستعيد من الملف نفسه. الاختبار بيغطي المسار ده على مستوى
// البيانات؛ منتقي الملفات نفسه بيتجرب على جهاز.
import 'dart:io';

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

  test('backup file restores accounts and transactions after a wipe', () async {
    await db.addAccount(
        bankName: 'CIB',
        accountType: 'credit_card',
        last4: '6520',
        initialBalance: 48759.50);
    await db.addAccount(
        bankName: 'NBE',
        accountType: 'debit_card',
        last4: '4512',
        initialBalance: 18450);
    await db.processIncomingSms('CIB',
        'Your Credit Card ending with 6520 was used for EGP 1,240.50 at CARREFOUR EGYPT on 10-DEC-2026 18:20. Available credit limit is EGP 48,759.50.');
    await db.processIncomingSms('NBE',
        'تم خصم مبلغ 2,500.00 جم من حسابك رقم ***4512 بتاريخ 10/12/2026 الساعة 14:30 سحب نقدي من ماكينة ATM فرع الهرم. رصيدك المتاح هو 18,450.00 جم.');

    final String backupJson = await db.exportBackupJson();
    expect(backupJson, contains('SmartBankTrackerEgypt'));

    final File backupFile =
        File('${Directory.systemTemp.path}/swt-backup-roundtrip.json');
    await backupFile.writeAsString(backupJson);
    addTearDown(() async {
      if (await backupFile.exists()) await backupFile.delete();
    });
    expect(await backupFile.length(), greaterThan(0));

    // إعادة تثبيت: كل حاجة ات مسحت من الجهاز.
    await db.clearAllForTesting();
    expect(await db.getAccounts(), isEmpty);
    expect(await db.getTransactions(), isEmpty);

    final int restored = await db.restoreBackupJson(
        await backupFile.readAsString());
    expect(restored, greaterThan(0));

    final accounts = await db.getAccounts();
    expect(accounts.length, 2);
    expect(accounts.map((a) => a['last4']), containsAll(<String>['6520', '4512']));

    final txs = await db.getTransactions();
    expect(txs.length, 2);
    for (final tx in txs) {
      expect(tx['account_id'], isNotNull,
          reason: 'كل معاملة مستردة لازم تفضل مربوطة بحسابها');
    }
  });

  test('a file that is not a backup is rejected, data stays intact', () async {
    await db.addAccount(
        bankName: 'QNB',
        accountType: 'debit_card',
        last4: '3321',
        initialBalance: 1000);

    await expectLater(
      db.restoreBackupJson('{"hello":"world"}'),
      throwsA(isA<FormatException>()),
    );
    expect((await db.getAccounts()).length, 1,
        reason: 'الملف الغلط ميسيبش أثر');
  });
}
