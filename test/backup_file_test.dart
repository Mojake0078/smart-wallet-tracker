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
      initialBalance: 48759.50,
    );
    await db.addAccount(
      bankName: 'NBE',
      accountType: 'debit_card',
      last4: '4512',
      initialBalance: 18450,
    );
    await db.processIncomingSms(
      'CIB',
      'Your Credit Card ending with 6520 was used for EGP 1,240.50 at CARREFOUR EGYPT on 10-DEC-2026 18:20. Available credit limit is EGP 48,759.50.',
    );
    await db.processIncomingSms(
      'NBE',
      'تم خصم مبلغ 2,500.00 جم من حسابك رقم ***4512 بتاريخ 10/12/2026 الساعة 14:30 سحب نقدي من ماكينة ATM فرع الهرم. رصيدك المتاح هو 18,450.00 جم.',
    );

    final String backupJson = await db.exportBackupJson();
    expect(backupJson, contains('SmartBankTrackerEgypt'));

    final File backupFile = File(
      '${Directory.systemTemp.path}/swt-backup-roundtrip.json',
    );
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
      await backupFile.readAsString(),
    );
    expect(restored, greaterThan(0));

    final accounts = await db.getAccounts();
    expect(accounts.length, 2);
    expect(
      accounts.map((a) => a['last4']),
      containsAll(<String>['6520', '4512']),
    );

    final txs = await db.getTransactions();
    expect(txs.length, 2);
    for (final tx in txs) {
      expect(
        tx['account_id'],
        isNotNull,
        reason: 'كل معاملة مستردة لازم تفضل مربوطة بحسابها',
      );
    }
  });

  test('a file that is not a backup is rejected, data stays intact', () async {
    await db.addAccount(
      bankName: 'QNB',
      accountType: 'debit_card',
      last4: '3321',
      initialBalance: 1000,
    );

    await expectLater(
      db.restoreBackupJson('{"hello":"world"}'),
      throwsA(isA<FormatException>()),
    );
    expect(
      (await db.getAccounts()).length,
      1,
      reason: 'الملف الغلط ميسيبش أثر',
    );
  });

  test(
    'نسخة قديمة من غير علامة معنى الرصيد: الكارت بيتحوّل زي الترقية',
    () async {
      // ملف 1.7.1: مفيش card_balance_model، والرصيد هو «الحد المتاح».
      const String oldBackup =
          '{"app":"SmartBankTrackerEgypt","version":"1.1.0",'
          '"accounts":['
          '{"id":1,"bank_name":"CIB","account_type":"credit_card","last4":"6520","balance":47519,"credit_limit":50000},'
          '{"id":2,"bank_name":"CIB","account_type":"credit_card","last4":"1111","balance":12000},'
          '{"id":3,"bank_name":"NBE","account_type":"bank_current","last4":"4512","balance":5000}'
          '],"transactions":[]}';
      await db.restoreBackupJson(oldBackup);
      final accounts = await db.getAccounts();
      final card = accounts.firstWhere((a) => a['last4'] == '6520');
      expect(
        (card['balance'] as num).toDouble(),
        2481.0,
        reason: 'الحد معروف: 50,000 − 47,519',
      );
      expect(card['legacy_available'], 0);
      final noLimit = accounts.firstWhere((a) => a['last4'] == '1111');
      expect(
        (noLimit['balance'] as num).toDouble(),
        12000.0,
        reason: 'من غير حد مفيش تحويل، ومفيش رقم بيتألف',
      );
      expect(noLimit['legacy_available'], 1);
      expect(
        (accounts.firstWhere((a) => a['last4'] == '4512')['balance'] as num)
            .toDouble(),
        5000.0,
      );

      // ملف التطبيق الجديد بيقول معنى الرصيد بنفسه، فالاستعادة التانية
      // مابتحوّلش تاني — وإلا كل استعادة كانت هتقلب الرقم.
      final String roundTrip = await db.exportBackupJson();
      expect(roundTrip, contains('card_balance_model'));
      await db.clearAllForTesting();
      await db.restoreBackupJson(roundTrip);
      final again = (await db.getAccounts()).firstWhere(
        (a) => a['last4'] == '6520',
      );
      expect(
        (again['balance'] as num).toDouble(),
        2481.0,
        reason: 'مفيش تحويل مرتين',
      );
      final againNoLimit = (await db.getAccounts()).firstWhere(
        (a) => a['last4'] == '1111',
      );
      expect(
        againNoLimit['legacy_available'],
        1,
        reason: 'العلامة بتفضل مع النسخة',
      );
    },
  );
}
