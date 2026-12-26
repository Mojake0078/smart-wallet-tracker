import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/main.dart';

void main() {
  group('normalizeTo123', () {
    test('converts arabic-indic digits to western digits', () {
      expect(EgyptSmsParser.normalizeTo123('٠١٢٣٤٥٦٧٨٩'), '0123456789');
    });
  });

  group('noise filter', () {
    test('OTP message is dropped', () {
      expect(
        EgyptSmsParser.parse(
          'CIB',
          'رمز التحقق الخاص بك هو 123456 لا تشارك الرقم مع أي شخص',
        ),
        isNull,
      );
    });
    test('declined transaction is dropped', () {
      expect(
        EgyptSmsParser.parse(
          'CIB',
          'تم رفض عملية شراء بمبلغ 300.00 جم على بطاقتك',
        ),
        isNull,
      );
    });
    test('message without an amount is dropped', () {
      expect(
        EgyptSmsParser.parse('CIB', 'مرحبا بك في خدمة الرسائل البنكية'),
        isNull,
      );
    });
  });

  group('debit parsing', () {
    test('NBE ATM withdrawal', () {
      final r = EgyptSmsParser.parse(
        'NBE',
        'تم خصم مبلغ 2,500.00 جم من حسابك رقم ***4512 بتاريخ 10/12/2026 الساعة 14:30 سحب نقدي من ماكينة ATM فرع الهرم. رصيدك المتاح هو 18,450.00 جم.',
      );
      expect(r, isNotNull);
      expect(r!.type, 'debit');
      expect(r.amount, 2500.00);
      expect(r.last4Digits, '4512');
      expect(r.newBalance, 18450.00);
    });
    test('ATM withdrawal is named by the operation, not by the branch', () {
      final r = EgyptSmsParser.parse(
        'NBE',
        'تم خصم مبلغ 2,500.00 جم من حسابك رقم ***4512 بتاريخ 10/12/2026 الساعة 14:30 سحب نقدي من ماكينة ATM فرع الهرم. رصيدك المتاح هو 18,450.00 جم.',
      );
      expect(r, isNotNull);
      // 1.2.0 printed the branch here because the alternative was the bank
      // code. The row now names the operation itself: a branch is not a
      // merchant, and «سحب ATM» says what happened without inventing a shop.
      expect(r!.merchant, 'سحب ATM');
      expect(r.merchant, isNot(contains('الهرم')));
    });
    test('bill with a vendor keeps the vendor', () {
      final r = EgyptSmsParser.parse(
        'BM',
        'تم خصم مبلغ 640.00 جنيه مصري من حسابك ***3091 سداد فاتورة كهرباء جنوب القاهرة بتاريخ 10/12/2026. رصيدك المتاح 13,560.00 جنيه مصري.',
      );
      expect(r, isNotNull);
      expect(r!.merchant, 'كهرباء جنوب القاهرة');
    });
    test('bill with no vendor is named by its utility, not the bank', () {
      final r = EgyptSmsParser.parse(
        'NBE',
        'تم خصم مبلغ 180.00 جم من حسابك رقم ***4512 بتاريخ 08/12/2026 مقابل فاتورة كهرباء. رصيدك المتاح 18,270.00 جم.',
      );
      expect(r, isNotNull);
      // 1.2.0 kept the bank code here rather than guess a vendor. The bank is
      // not a merchant either, so the row names the bill: «فاتورة كهرباء».
      expect(r!.merchant, 'فاتورة كهرباء');
      expect(r.merchant, isNot('NBE'));
      expect(r.category, 'فواتير واتصالات');
    });
    test('CIB credit card purchase, english text', () {
      final r = EgyptSmsParser.parse(
        'CIB',
        'Your Credit Card ending with 6520 was used for EGP 1,240.50 at CARREFOUR EGYPT on 10-DEC-2026 18:20. Available credit limit is EGP 48,759.50.',
      );
      expect(r, isNotNull);
      expect(r!.type, 'debit');
      expect(r.amount, 1240.50);
      expect(r.last4Digits, '6520');
      expect(r.newAvailableCredit, 48759.50);
      expect(r.newBalance, isNull);
      expect(r.category, 'طعام وبقالة');
    });
    test('QNB online purchase from amazon', () {
      final r = EgyptSmsParser.parse(
        'QNB',
        'تم خصم مبلغ 450.00 جم من بطاقة الخصم المباشر ***3321 مقابل عملية شراء عبر الإنترنت لدى AMAZON.EG بتاريخ 10/12/2026. رصيدك المتاح 11,360.00 جم.',
      );
      expect(r, isNotNull);
      expect(r!.amount, 450.00);
      expect(r.last4Digits, '3321');
      expect(r.category, 'تسوق واشتراكات');
    });
    test('arabic-indic digits are parsed', () {
      final r = EgyptSmsParser.parse(
        'CIB',
        'تم خصم مبلغ ١٢٥٫٠٠ جم من بطاقتك المنتهية بـ ٦٥٢٠ لدى UBER',
      );
      expect(r, isNotNull);
      expect(r!.amount, 125.00);
      expect(r.last4Digits, '6520');
      expect(r.category, 'مواصلات ووقود');
    });
  });

  group('credit parsing', () {
    test('NBE salary credit', () {
      final r = EgyptSmsParser.parse(
        'NBE',
        'تم إضافة مبلغ 15,000.00 جم إلى حسابك رقم ***4512 بتاريخ 10/12/2026 الساعة 09:15 (تحويل راتب). رصيدك الحالي هو 33,450.00 جم.',
      );
      expect(r, isNotNull);
      expect(r!.type, 'credit');
      expect(r.amount, 15000.00);
      // الراتب بقى له تصنيفه في السجل («راتب») بعد ما الصف بقى يكتب «مرتب»،
      // والاتنين دخل في التحليلات لأن الحساب فيها بالنوع مش بالتصنيف.
      expect(r.merchant, 'مرتب');
      expect(r.category, 'راتب');
    });
    test('CIB refund credit', () {
      final r = EgyptSmsParser.parse(
        'CIB',
        'Refund Alert: EGP 450.00 from NOON.COM has been credited back to your card ending with 6520 on 10/12/2026. Available balance is EGP 49,209.50.',
      );
      expect(r, isNotNull);
      expect(r!.type, 'credit');
      expect(r.amount, 450.00);
    });
  });

  group('categories', () {
    void expectCategory(String sms, String category) {
      final r = EgyptSmsParser.parse('CIB', sms);
      expect(r, isNotNull, reason: sms);
      expect(r!.category, category, reason: sms);
    }

    test('transfers via instapay', () {
      expectCategory(
        'تم تحويل مبلغ 500.00 جم عبر إنستاباي إلى 01012345678',
        'تحويلات',
      );
    });
    test('food and groceries', () {
      expectCategory('تم خصم مبلغ 200.00 جم لدى CARREFOUR', 'طعام وبقالة');
    });
    test('bills and telecom', () {
      expectCategory(
        'تم خصم مبلغ 300.00 جم سداد فاتورة VODAFONE',
        'فواتير واتصالات',
      );
    });
    test('transport and fuel', () {
      expectCategory('تم خصم مبلغ 80.00 جم لدى UBER', 'مواصلات ووقود');
    });
    test('shopping and subscriptions', () {
      expectCategory('تم خصم مبلغ 120.00 جم لدى NETFLIX', 'تسوق واشتراكات');
    });
    test('general spending fallback', () {
      expectCategory('تم خصم مبلغ 60.00 جم لدى مكتبة الصفا', 'مصاريف عامة');
    });
  });
}
