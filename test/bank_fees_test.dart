// «رسوم بنكية»: الرسوم والعمولات بقت تصنيف لوحدها بدل ما تختلط بـ«أخرى».
//
// القاعدة اللي بيحميها الملف ده: رسالة عن الرسم نفسه بتتقرا رسم، ورسالة تحويل
// بتحكي مصاريفها في آخرها بتفضل تحويل — لأن المبلغ اللي بيتسجل هو مبلغ التحويل
// مش الرسم.
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/categories.dart';
import 'package:smart_bank_tracker_egypt/main.dart';

ParsedSmsResult _parse(String sender, String sms) {
  final ParsedSmsResult? parsed = EgyptSmsParser.parse(sender, sms);
  expect(parsed, isNotNull, reason: 'الرسالة اتلغت وهي معاملة حقيقية: $sms');
  return parsed!;
}

void main() {
  test('the category exists with its own id', () {
    expect(categoryFor('رسوم بنكية').id, 'bank_fees');
    expect(categoryFor('bank_fees').id, 'bank_fees');
    expect(categoryFor('رسوم').id, 'bank_fees');
    expect(categoryFor('عمولة').id, 'bank_fees');
  });

  test('a bank fee charge lands on «رسوم بنكية»', () {
    final ParsedSmsResult parsed = _parse(
      'NBE',
      'تم خصم مبلغ 25.00 جم من حسابك رقم ***4512 رسوم تحويل بتاريخ 12/12/2026. رصيدك المتاح 18,425.00 جم.',
    );
    expect(parsed.type, 'debit');
    expect(parsed.category, 'رسوم بنكية');
  });

  test('an English fee notice lands on «رسوم بنكية»', () {
    final ParsedSmsResult parsed = _parse(
      'CIB',
      'Bank fees of EGP 50.00 have been charged to your account ending 6520 on 12-DEC-2026. Available balance is EGP 48,709.50.',
    );
    expect(parsed.category, 'رسوم بنكية');
  });

  test('a commission notice lands on «رسوم بنكية»', () {
    final ParsedSmsResult parsed = _parse(
      'BM',
      'تم خصم عمولة تحويل مبلغ 10.00 جم من حسابك ***3091 بتاريخ 12/12/2026. رصيدك المتاح 13,550.00 جم.',
    );
    expect(parsed.category, 'رسوم بنكية');
  });

  test('a wallet transfer that mentions its fee stays a transfer', () {
    // «مصاريف الخدمة 1 جنيه» جوّه رسالة تحويل. المبلغ المسجّل 500 جنيه
    // (التحويل)، فالصف تحويل مش رسم.
    final ParsedSmsResult parsed = _parse(
      'VF-Cash',
      'تم تحويل مبلغ 500.00 جنيه لرقم 01012345678 بنجاح، مصاريف الخدمة 1 جنيه. رصيدك الحالي في فودافون كاش هو 2699.00 جنيه.',
    );
    expect(parsed.category, 'تحويلات');
    expect(parsed.amount, 500.0);
  });

  test('a normal card purchase is not a fee', () {
    final ParsedSmsResult parsed = _parse(
      'CIB',
      'Your Credit Card ending with 6520 was used for EGP 1,240.50 at CARREFOUR EGYPT on 10-DEC-2026 18:20. Available credit limit is EGP 48,759.50.',
    );
    expect(parsed.category, isNot('رسوم بنكية'));
  });
}
