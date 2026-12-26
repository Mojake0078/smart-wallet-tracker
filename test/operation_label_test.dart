// اسم الصف في قائمة المعاملات: من نص الرسالة بس.
//
// كل اختبار هنا اسمه هو الحالة اللي بيحميها، وكل حالة من الحالات دي صاحب المشروع قررها
// بنفسه. الاختبارات بتقيس العنوان اللي بيتكتب والتصنيف اللي بيروحله، لأن
// الاتنين بيظهروا للمستخدم في نفس الصف.
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/categories.dart';
import 'package:smart_bank_tracker_egypt/main.dart';
import 'package:smart_bank_tracker_egypt/operation_label.dart';

ParsedSmsResult _parse(String sender, String sms) {
  final ParsedSmsResult? parsed = EgyptSmsParser.parse(sender, sms);
  expect(parsed, isNotNull, reason: 'الرسالة اتلغت وهي معاملة حقيقية: $sms');
  return parsed!;
}

void main() {
  group('cash withdrawal', () {
    test('a cash withdrawal reads «سحب ATM» and drops the branch name', () {
      // الرسالتين الحقيقيتين عندنا، واحدة عربي وواحدة إنجليزي، والاتنين
      // بيسمّوا فرع. الفرع مش تاجر، فمش بيظهر في العنوان.
      final ParsedSmsResult arabic = _parse(
        'NBE',
        'تم خصم مبلغ 2,500.00 جم من حسابك رقم ***4512 بتاريخ 10/12/2026 الساعة 14:30 سحب نقدي من ماكينة ATM فرع الهرم. رصيدك المتاح هو 18,450.00 جم.',
      );
      expect(arabic.merchant, 'سحب ATM');
      expect(arabic.operation, OperationKind.atmWithdrawal);
      expect(arabic.merchant, isNot(contains('الهرم')));

      final ParsedSmsResult latin = _parse(
        'CIB',
        'تم سحب مبلغ EGP 2000.00 من بطاقة الخصم المباشر المنتهية بـ **8765 من CIB NASR CITY BR في 08/01/26 20:49 ، الرصيد المتاح EGP 10500.50',
      );
      expect(latin.merchant, 'سحب ATM');
      expect(latin.operation, OperationKind.atmWithdrawal);
      expect(latin.merchant, isNot(contains('NASR CITY')));
    });

    test('a withdrawal with no branch in the message reads the same label', () {
      // مفيش رسالة سحب عندنا من غير فرع، فالرسالة دي مكتوبة هنا للناقص ده.
      final ParsedSmsResult parsed = _parse(
        'NBE',
        'تم خصم مبلغ 1,000.00 جم من حسابك رقم ***4512 سحب نقدي بتاريخ 12/12/2026. رصيدك المتاح 20,000.00 جم.',
      );
      expect(parsed.merchant, 'سحب ATM');
      expect(parsed.operation, OperationKind.atmWithdrawal);
    });
  });

  test(
    'a deposit from a phone number keeps the number: «إيداع من 01098765432»',
    () {
      final ParsedSmsResult parsed = _parse(
        'NBE',
        'تم إيداع مبلغ 5,000.00 جم في حسابك رقم ***4512 من رقم 01098765432 بتاريخ 12/12/2026. رصيدك المتاح 23,450.00 جم.',
      );
      expect(parsed.type, 'credit');
      expect(parsed.merchant, 'إيداع من 01098765432');
      expect(parsed.operation, OperationKind.depositFromNumber);
      // الرقم هو المعلومة الوحيدة المفيدة في الرسالة دي، فمينفعش يضيع.
      expect(parsed.merchant, contains('01098765432'));
    },
  );

  test('a transfer to a wallet number keeps the number too', () {
    final ParsedSmsResult parsed = _parse(
      'VF-Cash',
      'تم تحويل مبلغ 500.00 جنيه لرقم 01012345678 بنجاح، مصاريف الخدمة 1 جنيه. رصيدك الحالي في فودافون كاش هو 2699.00 جنيه.',
    );
    expect(parsed.merchant, 'تحويل إلى محفظة 01012345678');
    // رسالة محفظة (فودافون كاش) بقى ليها نوعها: walletTransfer، مش التحويل
    // العام لرقم. wallet_transfer_format_test بيقيس نفس النوع من ناحية الشكل.
    expect(parsed.operation, OperationKind.walletTransfer);
  });

  test('a utility bill with no vendor reads «فاتورة كهرباء»', () {
    final ParsedSmsResult parsed = _parse(
      'NBE',
      'تم خصم مبلغ 320.00 جم من حسابك ***4512 سداد فاتورة كهرباء بتاريخ 12/12/2026. رصيدك المتاح 23,130.00 جم.',
    );
    expect(parsed.merchant, 'فاتورة كهرباء');
    expect(parsed.operation, OperationKind.utilityBill);
  });

  test('a utility bill that names a vendor keeps the vendor', () {
    final ParsedSmsResult parsed = _parse(
      'BM',
      'تم خصم مبلغ 640.00 جنيه مصري من حسابك ***3091 سداد فاتورة كهرباء جنوب القاهرة بتاريخ 10/12/2026. رصيدك المتاح 13,560.00 جنيه مصري.',
    );
    expect(parsed.merchant, 'كهرباء جنوب القاهرة');
    expect(parsed.operation, OperationKind.merchant);
  });

  test('salary reads «مرتب»', () {
    final ParsedSmsResult parsed = _parse(
      'NBE',
      'تم إضافة مبلغ 15,000.00 جم إلى حسابك رقم ***4512 بتاريخ 10/12/2026 الساعة 09:15 (تحويل راتب). رصيدك الحالي هو 33,450.00 جم.',
    );
    expect(parsed.merchant, 'مرتب');
    expect(parsed.operation, OperationKind.salary);
  });

  test('a card deposit reads «إيداع بطاقة»', () {
    final ParsedSmsResult parsed = _parse(
      'CIB',
      'تم إيداع مبلغ 1,000.00 جم في بطاقتك ***6520 بتاريخ 12/12/2026. الرصيد المتاح 49,759.50 جم.',
    );
    expect(parsed.merchant, 'إيداع بطاقة');
    expect(parsed.operation, OperationKind.cardDeposit);
  });

  test('a debit that names nothing reads «خصم من الحساب»', () {
    final ParsedSmsResult parsed = _parse(
      'Mashreq',
      'تم خصم مبلغ EGP 120.00 من حسابك # ******3091',
    );
    expect(parsed.merchant, 'خصم من الحساب');
    expect(parsed.operation, OperationKind.unnamedDebit);
  });

  test('a move between his own accounts is not a generic debit', () {
    final ParsedSmsResult parsed = _parse(
      'NBE',
      'تم تحويل مبلغ 700.00 جم من حسابك رقم ***4512 إلى حسابك الآخر ***3091 بتاريخ 12/12/2026.',
    );
    expect(parsed.merchant, 'تحويل بين حساباتك');
    expect(parsed.operation, OperationKind.ownAccountTransfer);
  });

  test('a real merchant is untouched: CARREFOUR, JOHN DOE, UBER', () {
    final ParsedSmsResult carrefour = _parse(
      'CIB',
      'Your Credit Card ending with 6520 was used for EGP 1,240.50 at CARREFOUR EGYPT on 10-DEC-2026 18:20. Available credit limit is EGP 48,759.50.',
    );
    expect(carrefour.merchant, 'CARREFOUR EGYPT');
    expect(carrefour.operation, OperationKind.merchant);

    final ParsedSmsResult person = _parse(
      'CIB',
      'تم خصم مبلغ EGP 100.00 من حساب ********1234 عبر شبكة المدفوعات اللحظية (IPN) بتاريخ 05-01-2026 14:30 إلى JOHN DOE برقم مرجعي FT26005ABCD3',
    );
    expect(person.merchant, 'JOHN DOE');
    expect(person.operation, OperationKind.merchant);

    final ParsedSmsResult uber = _parse(
      'NBE',
      'تم خصم مبلغ 180.00 جم من بطاقتك ***4512 لدى UBER EGYPT بتاريخ 11/12/2026. رصيدك المتاح 20,000.00 جم.',
    );
    expect(uber.merchant, 'UBER EGYPT');
    expect(uber.operation, OperationKind.merchant);
  });

  test('a declined message and an OTP are still dropped', () {
    expect(
      EgyptSmsParser.parse(
        'CIB',
        'رمز التحقق الخاص بك هو 123456 لا تشارك الرقم مع أي شخص',
      ),
      isNull,
    );
    expect(
      EgyptSmsParser.parse(
        'CIB',
        'Declined: Transaction of EGP 1,500.00 on card ***6520 at IKEA EGYPT was declined.',
      ),
      isNull,
    );
    expect(
      EgyptSmsParser.parse(
        'CIB',
        'تم رفض عملية شراء بمبلغ 300.00 جم على بطاقتك',
      ),
      isNull,
    );
  });

  test('the bank that sent the message is never used as the merchant name', () {
    // الرسالة دي ما بتسمّي أي جهة. قبل التغيير كان العنوان بيطلع «MASHREQ»
    // لأن المرسل كان بديل اسم التاجر. دلوقتي المرسل بيقول البنك وبس.
    final ParsedSmsResult parsed = _parse(
      'Mashreq',
      'تم خصم مبلغ EGP 120.00 من حسابك # ******3091',
    );
    expect(parsed.merchant.toUpperCase(), isNot('MASHREQ'));
    expect(parsed.merchant, 'خصم من الحساب');
  });

  test('a withdrawal lands on the atm_withdrawal category, not «أخرى»', () {
    final ParsedSmsResult parsed = _parse(
      'NBE',
      'تم خصم مبلغ 2,500.00 جم من حسابك رقم ***4512 بتاريخ 10/12/2026 الساعة 14:30 سحب نقدي من ماكينة ATM فرع الهرم. رصيدك المتاح هو 18,450.00 جم.',
    );
    final AppCategory category = categoryFor(parsed.category);
    expect(category.id, 'atm_withdrawal');
    expect(category.id, isNot('other'));
    expect(category.nameAr, 'سحب ATM');
  });

  test('a salary lands on the salary category', () {
    final ParsedSmsResult parsed = _parse(
      'NBE',
      'تم إضافة مبلغ 15,000.00 جم إلى حسابك رقم ***4512 بتاريخ 10/12/2026 (تحويل راتب).',
    );
    final AppCategory category = categoryFor(parsed.category);
    expect(category.id, 'salary');
    expect(category.kind, CategoryKind.income);
  });

  test('the subtitle drops the category only when the title is the type', () {
    // القاعدة اللي بيستخدمها الصف: العنوان نوع عملية => السطر التاني «رسالة SMS»
    // بس. العنوان اسم تاجر => التصنيف بيفضل زي ما هو.
    expect(isOperationTitle('سحب ATM'), isTrue);
    expect(isOperationTitle('مرتب'), isTrue);
    expect(isOperationTitle('إيداع من 01098765432'), isTrue);
    expect(isOperationTitle('تحويل إلى محفظة 01012345678'), isTrue);
    expect(isOperationTitle('فاتورة كهرباء'), isTrue);
    expect(isOperationTitle('خصم من الحساب'), isTrue);
    expect(isOperationTitle('CARREFOUR EGYPT'), isFalse);
    expect(isOperationTitle('كهرباء جنوب القاهرة'), isFalse);
    expect(isOperationTitle(null), isFalse);
  });

  test('every label the parser can write is recognised as an operation title', () {
    // نفس القايمة اللي بتتكتب هي اللي بتتقرأ: لو اتفرّقوا، الصف بيكرر التصنيف.
    const List<List<String>> fixtures = <List<String>>[
      <String>[
        'NBE',
        'تم خصم مبلغ 2,500.00 جم من حسابك رقم ***4512 سحب نقدي من ماكينة ATM فرع الهرم.',
      ],
      <String>[
        'NBE',
        'تم إيداع مبلغ 5,000.00 جم في حسابك رقم ***4512 من رقم 01098765432.',
      ],
      <String>['VF-Cash', 'تم تحويل مبلغ 500.00 جنيه لرقم 01012345678 بنجاح.'],
      <String>[
        'NBE',
        'تم خصم مبلغ 320.00 جم من حسابك ***4512 سداد فاتورة كهرباء.',
      ],
      <String>[
        'NBE',
        'تم إضافة مبلغ 15,000.00 جم إلى حسابك رقم ***4512 (تحويل راتب).',
      ],
      <String>['CIB', 'تم إيداع مبلغ 1,000.00 جم في بطاقتك ***6520.'],
      <String>['Mashreq', 'تم خصم مبلغ EGP 120.00 من حسابك # ******3091'],
    ];
    for (final List<String> fixture in fixtures) {
      final ParsedSmsResult parsed = _parse(fixture[0], fixture[1]);
      expect(
        parsed.operation,
        isNot(OperationKind.merchant),
        reason: fixture[1],
      );
      expect(
        isOperationTitle(parsed.merchant),
        isTrue,
        reason: 'العنوان "${parsed.merchant}" مش معروف كأنه نوع عملية',
      );
    }
  });

  test('شحن رصيد موبايل: العنوان نوع العملية، مش قطعة من نص الرسالة', () {
    final ParsedSmsResult parsed = _parse(
      'MOB-WALLET',
      'Mobile recharge of EGP 100.00 to 010XXXX4582 successful. Service Fee: EGP 1.00. Total Deducted: EGP 101.00. Wallet Balance: EGP 899.00.',
    );
    expect(parsed.operation, OperationKind.mobileRecharge);
    expect(parsed.merchant, kMobileRechargeLabel);
    expect(isOperationTitle(parsed.merchant), isTrue);
    // «Service Fee» في رسالة شحن مش رسالة رسوم.
    expect(parsed.category, 'فواتير واتصالات');
  });

  test('شحن رصيد بالعربي زي ما هو', () {
    final ParsedSmsResult parsed = _parse(
      'VF-Cash',
      'تم شحن رصيدك بمبلغ 100 جنيه لرقم 01012345678. مصاريف الخدمة 1 جنيه. رصيدك الحالي 899 جنيه.',
    );
    expect(parsed.operation, OperationKind.mobileRecharge);
    expect(parsed.merchant, kMobileRechargeLabel);
    expect(parsed.category, 'فواتير واتصالات');
  });
}
