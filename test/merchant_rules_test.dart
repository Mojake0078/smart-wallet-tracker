// قواعد التصنيف: التعلّم من التعديل، التطبيق على الرسايل الجديدة، والرجوع.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:smart_bank_tracker_egypt/main.dart' as app;
import 'package:smart_bank_tracker_egypt/merchant_rules.dart';
import 'package:smart_bank_tracker_egypt/sms_inbox.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'db_isolation.dart';

const String _carrefourSms =
    'Your Credit Card ending with 6520 was used for EGP 1,240.50 at '
    'CARREFOUR EGYPT on 10-DEC-2026 18:20. Available credit limit is EGP 48,759.50.';
const String _talabatSms =
    'Purchase of EGP 350.00 on card ***6520 at TALABAT EGYPT on 10/12/2026 '
    '21:05. Avl Bal: EGP 11,010.00.';
// رسالتين ما بيسمّوش متجر: العنوان بيبقى نوع العملية، والبنك مختلف والنص مختلف.
const String _cibWithdrawalSms =
    'تم خصم مبلغ 500.00 ج.م من حسابك 878XXX86XXX07 بتاريخ 10/12/2026 '
    'الساعة 14:20. الرصيد المتاح 12,300.00 ج.م';
const String _nbeWithdrawalSms =
    'Dear Customer, EGP 200.00 has been debited from your account ending 1234 '
    'on 11/12/2026. Available balance EGP 5,000.00';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(isolateTestDatabases);
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  group('مفتاح المتجر', () {
    test('صيغ كارفور المختلفة بتشترك في نفس القاعدة', () {
      expect(ruleKeyFor('CARREFOUR'), 'كارفور');
      expect(ruleKeyFor('Carrefour Egypt'), 'كارفور');
      expect(ruleKeyFor('  carrefour   egypt. '), 'كارفور');
    });

    test('الاسم الفاضي مالوش مفتاح، فمفيش قاعدة عليه', () {
      expect(ruleKeyFor(''), isNull);
      expect(ruleKeyFor('   '), isNull);
      expect(ruleKeyFor(null), isNull);
    });
  });

  group('التعلّم والتطبيق', () {
    late app.DatabaseService db;

    setUp(() async {
      db = await app.DatabaseService.openForTesting();
      await db.addAccount(
          bankName: 'CIB',
          accountType: 'credit_card',
          last4: '6520',
          initialBalance: 50000);
    });

    tearDown(() async {
      await db.closeForTesting();
    });

    test('قاعدة جديدة بترجع null (مفيش تصنيف قديم)', () async {
      final String? previous =
          await db.learnMerchantRule(merchant: 'CARREFOUR EGYPT', category: 'health');
      expect(previous, isNull);
      final MerchantRule rule = (await db.merchantRules()).single;
      expect(rule.key, 'كارفور');
      expect(rule.category, 'health');
      expect(await db.merchantRuleCount(), 1);
    });

    test('تعديل التصنيف تاني بيحدّث نفس القاعدة وبيرجّع القديم', () async {
      await db.learnMerchantRule(merchant: 'CARREFOUR', category: 'health');
      final String? previous =
          await db.learnMerchantRule(merchant: 'Carrefour Egypt', category: 'food');
      expect(previous, 'health');
      expect((await db.merchantRules()).single.category, 'food',
          reason: 'قاعدة واحدة للمتجر، مش واحدة لكل صيغة اسم');
    });

    test('رسالة جديدة من نفس المتجر بتتسجل بالتصنيف المتعلّم', () async {
      await db.learnMerchantRule(merchant: 'CARREFOUR EGYPT', category: 'health');
      await db.importSms('CIB', _carrefourSms,
          receivedAt: DateTime(2026, 12, 10, 18, 20));

      final Map<String, dynamic> row = (await db.getTransactions()).single;
      expect(row['category'], 'health');
      expect(row['category_rule'], 'كارفور',
          reason: 'الصف بيقول التصنيف جه من قاعدة أنهي متجر');
    });

    test('متجر تاني ما بيتأثرش بالقاعدة', () async {
      await db.learnMerchantRule(merchant: 'CARREFOUR EGYPT', category: 'health');
      await db.importSms('CIB', _talabatSms,
          receivedAt: DateTime(2026, 12, 10, 21, 5));

      final Map<String, dynamic> row = (await db.getTransactions()).single;
      expect(row['category'], isNot('health'));
      expect(row['category_rule'], isNull);
    });

    test('الصفوف القديمة ما بتتغيّرش لما القاعدة تتعلم', () async {
      await db.importSms('CIB', _carrefourSms,
          receivedAt: DateTime(2026, 12, 10, 18, 20));
      final Map<String, dynamic> before = (await db.getTransactions()).single;
      expect(before['category'], isNot('health'));

      await db.learnMerchantRule(merchant: 'CARREFOUR EGYPT', category: 'health');

      final Map<String, dynamic> after = (await db.getTransactions()).single;
      expect(after['category'], before['category'],
          reason: 'القاعدة للرسايل الجديدة بس، مش إعادة كتابة التاريخ');
      expect(after['category_rule'], isNull);
    });

    test('مسح القاعدة بيرجّع التصنيف التلقائي للرسايل الجديدة', () async {
      await db.learnMerchantRule(merchant: 'CARREFOUR EGYPT', category: 'health');
      await db.deleteMerchantRule('كارفور');
      expect(await db.merchantRuleCount(), 0);

      await db.importSms('CIB', _carrefourSms,
          receivedAt: DateTime(2026, 12, 11, 9, 0));
      final Map<String, dynamic> row = (await db.getTransactions()).single;
      expect(row['category_rule'], isNull);
      expect(row['category'], isNot('health'));
    });

    test('التراجع بيرجّع القاعدة زي ما كانت', () async {
      await db.learnMerchantRule(merchant: 'CARREFOUR EGYPT', category: 'health');
      await db.learnMerchantRule(merchant: 'CARREFOUR EGYPT', category: 'food');
      // تراجع عن التعديل التاني: كان 'health'.
      await db.restoreMerchantRule('كارفور', 'health');
      expect((await db.merchantRules()).single.category, 'health');

      // تراجع عن أول تعلّم: مفيش قاعدة خالص.
      await db.restoreMerchantRule('كارفور', null);
      expect(await db.merchantRules(), isEmpty);
    });

    test('التصنيف اليدوي على صف قديم بيشيل علامة القاعدة', () async {
      await db.learnMerchantRule(merchant: 'CARREFOUR EGYPT', category: 'health');
      await db.importSms('CIB', _carrefourSms,
          receivedAt: DateTime(2026, 12, 10, 18, 20));
      final Map<String, dynamic> row = (await db.getTransactions()).single;
      expect(row['category_rule'], 'كارفور');

      await db.updateTransactionFields(row['id'] as int, category: 'shopping');
      final Map<String, dynamic> after = (await db.getTransactions()).single;
      expect(after['category'], 'shopping');
      expect(after['category_rule'], isNull,
          reason: 'الصف بقى اختيار المستخدم، مش قاعدة');
    });

    test('قاعدة متجرة على قاعدة موجودة في ملف القاعدة بعد إعادة الفتح', () async {
      final String path = p.join(
          Directory.systemTemp.createTempSync('swt_rules_').path, 'rules.db');
      final app.DatabaseService first =
          await app.DatabaseService.openForTesting(path: path);
      await first.learnMerchantRule(merchant: 'CARREFOUR', category: 'health');
      await first.closeForTesting();

      final app.DatabaseService second =
          await app.DatabaseService.openForTesting(path: path);
      expect((await second.merchantRules()).single.category, 'health');
      await second.closeForTesting();
    });
  });

  test('صف الرسالة اللي المحلّل رفضها ما بيعملش قاعدة', () async {
    final app.DatabaseService db = await app.DatabaseService.openForTesting();
    final InboxImportOutcome outcome = await db.importSms(
        'CIB', 'عزيزنا العميل، تم تحديث شروط الحساب.');
    expect(outcome, InboxImportOutcome.rejected);
    expect(await db.merchantRuleCount(), 0);
    await db.closeForTesting();
  });

  test('قاعدة على نوع عملية مش بتتعلّم ومش بتوصل لبنك تاني', () async {
    final app.DatabaseService db = await app.DatabaseService.openForTesting();
    await db.addAccount(
        bankName: 'CIB',
        accountType: 'current',
        last4: 'XX07',
        initialBalance: 0);
    await db.importSms('CIB', _cibWithdrawalSms,
        receivedAt: DateTime(2026, 12, 10, 14, 20));
    final Map<String, dynamic> cib = (await db.getTransactions()).single;
    expect(cib['title'], 'خصم من الحساب',
        reason: 'الرسالة ما سمّتش متجر، فالعنوان نوع العملية');

    // ده اللي الورقة بتعمله لما يغيّر التصنيف على الصف ده.
    final String? previous = await db.learnMerchantRule(
        merchant: cib['title'].toString(), category: 'health');
    expect(previous, isNull);
    expect(await db.merchantRuleCount(), 0,
        reason: 'نوع العملية مش متجر، فمفيش قاعدة تتعلم منه');

    await db.importSms('NBE', _nbeWithdrawalSms,
        receivedAt: DateTime(2026, 12, 11, 9, 0));
    final Map<String, dynamic> nbe = (await db.getTransactions()).firstWhere(
        (Map<String, dynamic> t) => t['source_sender'] == 'nbe');
    expect(nbe['category'], isNot('health'),
        reason: 'قاعدة اتعلّمت من صف CIB ما وصلتش لرسالة NBE');
    expect(nbe['category_rule'], isNull);
    await db.closeForTesting();
  });

  test('التصنيف من قايمة المراجعة بيكتب قاعدة بتوصل للرسالة اللي بعدها',
      () async {
    final app.DatabaseService db = await app.DatabaseService.openForTesting();
    await db.addAccount(
        bankName: 'CIB',
        accountType: 'credit_card',
        last4: '6520',
        initialBalance: 50000);
    await db.recordRejectedMessages(<InboxSms>[
      InboxSms(
        sender: 'CIB',
        body: 'عزيزنا العميل، تم تحديث شروط الحساب. للاستفسار 19666.',
        receivedAt: '2026-12-10T18:20:00.000',
        parts: 1,
        source: 'sms_receiver',
      ),
    ]);
    final int reviewId = (await db.pendingReviewMessages()).single.id;

    // ده اللي بيحصل لما يقبل الرسالة من قايمة المراجعة ويختار التصنيف.
    await db.createTransactionFromReviewMessage(
      reviewId: reviewId,
      title: 'CARREFOUR EGYPT',
      type: 'debit',
      amount: 1240.50,
      category: 'health',
      date: DateTime(2026, 12, 10),
    );

    final MerchantRule rule = (await db.merchantRules()).single;
    expect(rule.key, 'كارفور');
    expect(rule.category, 'health');

    await db.importSms('CIB', _carrefourSms,
        receivedAt: DateTime(2026, 12, 12, 9, 30));
    final Map<String, dynamic> learned = (await db.getTransactions())
        .firstWhere((Map<String, dynamic> t) => t['category_rule'] != null);
    expect(learned['category'], 'health',
        reason: 'رسالة تانية من نفس المتجر جت بالتصنيف اللي اختاره في المراجعة');
    expect(learned['category_rule'], 'كارفور');
    await db.closeForTesting();
  });
}
