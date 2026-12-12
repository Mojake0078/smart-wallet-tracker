// آخر 4 مش لازم أرقام: الحروف مسموحة، والتوحيد بيمنع التصادم بين a4b2 وA4B2
// وبين الأرقام العربية واللاتينية.
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/last4.dart';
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

  group('normalizeLast4', () {
    test('letters are upper-cased and spaces are dropped', () {
      expect(normalizeLast4('a4b2'), 'A4B2');
      expect(normalizeLast4(' A4b2 '), 'A4B2');
      expect(normalizeLast4('A 4 B 2'), 'A4B2');
    });

    test('arabic-indic digits become latin', () {
      expect(normalizeLast4('٦٥٢٠'), '6520');
      expect(normalizeLast4('۴۵۱۲'), '4512');
      expect(normalizeLast4('أ٤ب٢'.replaceAll('أ', 'a').replaceAll('ب', 'b')),
          'A4B2');
    });

    test('validity needs exactly four characters after normalising', () {
      expect(isValidLast4('6520'), isTrue);
      expect(isValidLast4('A4B2'), isTrue);
      expect(isValidLast4('٦٥٢٠'), isTrue);
      expect(isValidLast4('652'), isFalse);
      expect(isValidLast4('A4B22'), isFalse);
      expect(isValidLast4(''), isFalse);
    });
  });

  group('end to end with a letter-bearing tail', () {
    test('add, list and uniqueness agree on the same value', () async {
      await db.addAccount(
          bankName: 'CIB',
          accountType: 'credit_card',
          last4: 'a4b2',
          initialBalance: 1000);

      var accounts = await db.getAccounts();
      expect(accounts.length, 1);
      expect(accounts.single['last4'], 'A4B2', reason: 'بيتخزن كبير');

      // نفس الأرقام بشكل تاني: ما يعملش حساب تاني.
      await db.addAccount(
          bankName: 'CIB',
          accountType: 'credit_card',
          last4: ' A4B2 ',
          initialBalance: 1500);
      accounts = await db.getAccounts();
      expect(accounts.length, 1,
          reason: 'التوحيد بيمنع تكرار a4b2/A4B2 كحسابين');
      expect((accounts.single['balance'] as num).toDouble(), 1500,
          reason: 'التكرار بيحدّث نفس الحساب');

      // حروف عربية/أرقام عربية لنفس القيمة.
      await db.addAccount(
          bankName: 'CIB',
          accountType: 'credit_card',
          last4: 'A٤B٢',
          initialBalance: 1600);
      expect((await db.getAccounts()).length, 1);
    });

    test('editing to a letter-bearing tail closes and reopens', () async {
      await db.addAccount(
          bankName: 'NBE',
          accountType: 'debit_card',
          last4: '4512',
          initialBalance: 5000);
      final old = (await db.getAccounts()).single;

      final int newId = await db.replaceAccountWithNewIdentity(
        accountId: old['id'] as int,
        bankName: 'NBE',
        accountType: 'debit_card',
        last4: 'c9d8',
        balance: 5000,
      );

      final accounts = await db.getAccounts();
      expect(accounts.length, 2);
      expect(accounts.firstWhere((a) => a['id'] == newId)['last4'], 'C9D8');
      expect(accounts.firstWhere((a) => a['id'] == old['id'])['closed_at'],
          isNotNull);
    });
  });
}
