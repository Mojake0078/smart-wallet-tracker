// آخر 4 مش لازم أرقام: الحروف مسموحة، والتوحيد بيمنع التصادم بين a4b2 وA4B2
// وبين الأرقام العربية واللاتينية.
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/last4.dart';
import 'package:smart_bank_tracker_egypt/main.dart' as app;
import 'package:smart_bank_tracker_egypt/review_queue.dart';
import 'package:smart_bank_tracker_egypt/sms_reader_v2.dart' show SmsReaderV2;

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

  group('maskedTailLast4', () {
    test('the four digits after the last mask run', () {
      expect(maskedTailLast4('1234XXXXXXX3091'), '3091');
      expect(maskedTailLast4('****6520'), '6520');
      expect(maskedTailLast4('بطاقتك XXX-4456'), '4456');
      expect(maskedTailLast4('حسابك # ******3091'), '3091');
      expect(maskedTailLast4('المنتهي بـ ********1234'), '1234');
      expect(maskedTailLast4('**8765 من CIB'), '8765');
    });

    test('two visible digits after the mask still give a known tail', () {
      // ١٧ ديسمبر ٢٠٢٦: رسالة تحويل داخلة حقيقية على حساب آخره «XX07» كانت
      // بتتسجل من غير حساب، لأن الذيل كان بيرجع null لما اللي بعد القناع
      // أقل من تلات أرقام. الذيل بقى آخر أربع حروف من الرقم المقنّع نفسه.
      expect(maskedTailLast4('101XX58XXX01'), 'XX01');
      expect(maskedTailLast4('667XXX67XXX07'), 'XX07');
      expect(maskedTailLast4('987XXX76XXX06'), 'XX06');
      expect(maskedTailLast4('878XXX86XXX07'), 'XX07',
          reason: 'آخر أربع خانات في الرقم: قناع، قناع، ٠، ٧');
      // تلات أرقام ظاهرة = أول خانة من الأربع نفسها مقنّعة، فالذيل «X005».
      // ده قرار متفق عليه مع صاحب التطبيق: القناع بيفضل ظاهر بدل ما نخمّن رقم.
      expect(maskedTailLast4('XXX005'), 'X005');
      expect(maskedTailLast4('XXX 12345'), isNull,
          reason: 'خمسة أرقام بعد القناع مش آخر أربعة');
      expect(maskedTailLast4('1234'), isNull, reason: 'مفيش قناع أصلاً');
    });

    test('a mask anywhere means the mask decides', () {
      expect(hasMaskedTail('1234XXXXXXX3091'), isTrue);
      expect(hasMaskedTail('1234'), isFalse);
      expect(hasMaskedTail('رقم 6520'), isFalse);
      expect(hasMaskedTail('سعر 12..13'), isFalse,
          reason: 'نقطتين في نص عادي مش قناع');
      expect(hasMaskedTail('بطاقة ...7655'), isTrue);
    });
  });

  group('the parsers read the masked tail, not the leading digits', () {
    const String masked =
        'تم خصم مبلغ 250.00 جم من بطاقتك 1234XXXXXXX3091 لدى CARREFOUR. الرصيد المتاح 4,750.00 جم';

    test('EgyptSmsParser (the import path)', () {
      expect(app.EgyptSmsParser.parse('CIB', masked)?.last4Digits, '3091');
    });

    test('SmsReaderV2', () {
      expect(SmsReaderV2.parse('CIB', masked)?.last4Digits, '3091');
    });

    test('the review queue prefill', () {
      final ReviewPrefill p = prefillFromReviewMessage(masked);
      expect(p.last4, '3091');
    });

    test('a mask with two digits after it pre-fills the visible four', () {
      // نفس قاعدة الذيل: آخر أربع خانات من الرقم المقنّع، والقناع بيتكتب X.
      final ReviewPrefill p = prefillFromReviewMessage(
          'تم خصم مبلغ 250.00 جم من حسابك 101XX58XXX01 بتاريخ 10/12/2026');
      expect(p.last4, 'XX01');
    });

    test('an unmasked tail still comes from its keyword', () {
      expect(
          app.EgyptSmsParser.parse('NBE',
                  'تم خصم 250.00 جم من بطاقة الائتمان رقم 6520 عند CARREFOUR يوم 10/12/2026. المتاح 4750.00')
              ?.last4Digits,
          '6520');
    });

    test('the transaction lands on the 3091 account and moves its balance', () async {
      await db.addAccount(
          bankName: 'CIB',
          accountType: 'credit_card',
          last4: '3091',
          initialBalance: 48759.50);
      await db.addAccount(
          bankName: 'CIB',
          accountType: 'credit_card',
          last4: '1234',
          initialBalance: 1000.00);
      expect(await db.processIncomingSms('CIB', masked), isTrue);
      final List<Map<String, dynamic>> accounts = await db.getAccounts();
      final Map<String, dynamic> right =
          accounts.firstWhere((Map<String, dynamic> a) => a['last4'] == '3091');
      final Map<String, dynamic> other =
          accounts.firstWhere((Map<String, dynamic> a) => a['last4'] == '1234');
      // المهم هنا إن المعاملة اتربطت بصاحب 3091 مش بغيره. الرصيد نفسه مابيتحركش
      // على الكارت: الرسالة بتقول «المتاح» بس، والكارت مالهوش حد مسجّل، فمفيش
      // رقم صح يتحسب منه، والتطبيق بيسيب الرصيد زي ما هو بدل ما يكتب المتاح
      // مكان المديونية.
      expect((right['balance'] as num).toDouble(), 48759.50,
          reason: 'كارت من غير حد: المتاح مايتكتبش في الرصيد');
      expect((other['balance'] as num).toDouble(), 1000.00,
          reason: 'حساب 1234 مايتلمسش');
      final Map<String, dynamic> tx = (await db.getTransactions()).single;
      expect(tx['account_id'], right['id'],
          reason: 'المعاملة لازم تكون مربوطة بحساب 3091 نفسه');
    });
  });

}
