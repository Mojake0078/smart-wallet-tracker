import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/main.dart';

class Case {
  final String name;
  final String sender;
  final String sms;
  final String? type;
  final double? amount;
  final String? last4;
  final double? balance;
  final double? availableCredit;
  final String? merchant;
  const Case(
    this.name,
    this.sender,
    this.sms, {
    this.type,
    this.amount,
    this.last4,
    this.balance,
    this.availableCredit,
    this.merchant,
  });
}

// Formats collected from real Egyptian bank SMS layouts (CIB, NBE, Mashreq).
const cases = <Case>[
  Case(
    'CIB IPN debit',
    'CIB',
    'تم خصم مبلغ EGP 100.00 من حساب ********1234 عبر شبكة المدفوعات اللحظية (IPN) بتاريخ 05-01-2026 14:30 إلى JOHN DOE برقم مرجعي FT26005ABCD3',
    type: 'debit',
    amount: 100.00,
    last4: '1234',
    merchant: 'JOHN DOE',
  ),
  Case(
    'CIB transfer in',
    'CIB',
    'تم تنفيذ تحويل لحظي بمبلغ 1500.00 جم إلى حسابك المنتهي بـ ********5678 من JANE DOE برقم مرجعي a1b2c3d4',
    type: 'credit',
    amount: 1500.00,
    last4: '5678',
    merchant: 'JANE DOE',
  ),
  Case(
    'CIB transfer out',
    'CIB',
    'تم تنفيذ تحويل لحظي بمبلغ 3000.00 جم من حسابك المنتهي بـ ********1234 برقم مرجعي b2c3d4e5',
    type: 'debit',
    amount: 3000.00,
    last4: '1234',
  ),
  Case(
    'CIB card refund',
    'CIB',
    'لقد تم رد EGP450.00 على بطاقتكم الائتمانية المنتهية بـ# 4321 من Amazon Marketplace.',
    type: 'credit',
    amount: 450.00,
    last4: '4321',
    merchant: 'Amazon Marketplace',
  ),
  // السحب مابياخدش اسم الفرع: «CIB NASR CITY BR» مش تاجر، فالعنوان بقى نوع
  // العملية، والفرع لسه موجود في نص الرسالة تحت الصف.
  Case(
    'CIB ATM withdrawal',
    'CIB',
    'تم سحب مبلغ EGP 2000.00 من بطاقة الخصم المباشر المنتهية بـ **8765 من CIB NASR CITY BR في 08/01/26 20:49 ، الرصيد المتاح EGP 10500.50',
    type: 'debit',
    amount: 2000.00,
    last4: '8765',
    balance: 10500.50,
    merchant: 'سحب ATM',
  ),
  Case(
    'CIB instant purchase',
    'CIB',
    'تم تنفيذ عملية شراء لحظي من حسابك المنتهي بـ ********1234 بمبلغ 250.00 جم من CARREFOUR برقم مرجعي X1 ، الرصيد المتاح 4750.00 جم',
    type: 'debit',
    amount: 250.00,
    last4: '1234',
    balance: 4750.00,
    merchant: 'CARREFOUR',
  ),
  Case(
    'NBE card debit',
    'NBE',
    'تم خصم 250.00 جم من بطاقة الائتمان رقم 6520 عند CARREFOUR يوم 10/12/2026. المتاح 4750.00',
    type: 'debit',
    amount: 250.00,
    last4: '6520',
    availableCredit: 4750.00,
    merchant: 'CARREFOUR',
  ),
  Case(
    'NBE instant transfer in',
    'NBE',
    'تم إضافة تحويل لحظي لحسابكم رقم 3091 بمبلغ 1500.00 جم من AHMED ALI رقم مرجعي 123456',
    type: 'credit',
    amount: 1500.00,
    last4: '3091',
    merchant: 'AHMED ALI',
  ),
  Case(
    'Mashreq card purchase',
    'Mashreq',
    'Your Card ending with 4410 has been used at AMAZON for EGP 320.50',
    type: 'debit',
    amount: 320.50,
    last4: '4410',
    merchant: 'AMAZON',
  ),
  Case(
    'Mashreq IPN in',
    'Mashreq',
    'استقبلت تحويل لحظي على 5678 بمبلغ 900.00 جم عبر IPN من AHMED يوم 10/12/2026 الساعة 14:30 رقم المعاملة 998877',
    type: 'credit',
    amount: 900.00,
    last4: '5678',
    merchant: 'AHMED',
  ),
  Case(
    'Mashreq IPN out',
    'Mashreq',
    'قمت بتحويل لحظي من 5678 بمبلغ 300.00 جم عبر IPN يوم 10/12/2026 الساعة 15:00 رقم المعاملة 998878',
    type: 'debit',
    amount: 300.00,
    last4: '5678',
  ),
  Case(
    'Mashreq account debit',
    'Mashreq',
    'تم خصم مبلغ EGP 120.00 من حسابك # ******3091',
    type: 'debit',
    amount: 120.00,
    last4: '3091',
  ),
  Case(
    'Mashreq account credit',
    'Mashreq',
    'تمت إضافة مبلغ EGP 500.00 إلى حسابك # ******3091',
    type: 'credit',
    amount: 500.00,
    last4: '3091',
  ),
];

// must be dropped, not booked
const mustDrop = <Case>[
  Case(
    'CIB OTP',
    'CIB',
    'O\u200FTP 000000 لتأكيد العملية: تم خصم مبلغ EGP 100.00 من حساب ********1234',
  ),
  Case(
    'CIB refund request (not yet money)',
    'CIB',
    'تم استلام الطلب لرد مبلغ من NETFLIX.COM بقيمة USD -15.99 وسيتم اضافته للبطاقة الائتمانية # 4321 بمجرد استلام المبلغ من التاجر.',
  ),
  Case(
    'declined',
    'CIB',
    'Declined: Transaction of EGP 1,500.00 on card ***6520 at IKEA EGYPT was declined.',
  ),
];

void main() {
  test('bank formats', () {
    var pass = 0;
    for (final c in cases) {
      final r = EgyptSmsParser.parse(c.sender, c.sms);
      final problems = <String>[];
      if (r == null) {
        problems.add('NOT PARSED');
      } else {
        if (c.type != null && r.type != c.type)
          problems.add('type=${r.type} want ${c.type}');
        if (c.amount != null && (r.amount - c.amount!).abs() > 0.01)
          problems.add('amount=${r.amount} want ${c.amount}');
        if (c.last4 != null && r.last4Digits != c.last4)
          problems.add('last4=${r.last4Digits} want ${c.last4}');
        if (c.balance != null &&
            (r.newBalance == null ||
                (r.newBalance! - c.balance!).abs() > 0.01)) {
          problems.add('balance=${r.newBalance} want ${c.balance}');
        }
        if (c.availableCredit != null &&
            (r.newAvailableCredit == null ||
                (r.newAvailableCredit! - c.availableCredit!).abs() > 0.01)) {
          problems.add(
            'availableCredit=${r.newAvailableCredit} want ${c.availableCredit}',
          );
        }
        if (c.merchant != null && r.merchant != c.merchant)
          problems.add('merchant="${r.merchant}" want "${c.merchant}"');
      }
      if (problems.isEmpty) {
        pass++;
        print('OK   ${c.name}');
      } else {
        print('FAIL ${c.name}: ${problems.join(', ')}');
      }
    }
    for (final c in mustDrop) {
      final r = EgyptSmsParser.parse(c.sender, c.sms);
      if (r == null) {
        pass++;
        print('OK   ${c.name} (dropped)');
      } else {
        print('FAIL ${c.name}: booked as ${r.type} ${r.amount}');
      }
    }
    print('SUMMARY $pass/${cases.length + mustDrop.length}');
    expect(
      pass,
      cases.length + mustDrop.length,
      reason: 'All expected bank formats must pass.',
    );
  });
}
