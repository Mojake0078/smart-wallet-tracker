// خانة الرصيد: اللي المستخدم بيكتبه بيتقرا صح، واللي مش رقم مابيتكتبش صفر.
//
// محمد، ١٢ ديسمبر: «عدلت الحساب الحساب متغييرش رصيده». الخانة كانت بتتقرا
// بـ`double.tryParse(...) ?? 0.0`، فأي مدخل مش رقم (أرقام عربية، فاصلة آلاف)
// كان بيتحفظ صفر — والحساب يفضل زي ما هو بالظبط.
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/main.dart';

void main() {
  test('أرقام لاتينية عادية', () {
    expect(parseMoneyInput('12500'), 12500);
    expect(parseMoneyInput('12500.50'), 12500.5);
    expect(parseMoneyInput(' 12500 '), 12500);
  });

  test('فاصلة الآلاف', () {
    expect(parseMoneyInput('12,500.00'), 12500);
    expect(parseMoneyInput('2,000,000'), 2000000);
  });

  test('أرقام عربية', () {
    expect(parseMoneyInput('١٢٥٠٠'), 12500);
    expect(parseMoneyInput('١٢٬٥٠٠٫٥٠'), 12500.5);
  });

  test('اللي مش رقم بيرجع null مش صفر', () {
    expect(parseMoneyInput(''), isNull);
    expect(parseMoneyInput('   '), isNull);
    expect(parseMoneyInput('خمسة آلاف'), isNull);
    expect(parseMoneyInput('12.5.7'), isNull);
  });

  test('سالب مقبول ومش بيتقص', () {
    expect(parseMoneyInput('-250.75'), -250.75);
    // والعلامة المطبعية كمان، لأنها بتتلزق من نصوص تانية.
    expect(parseMoneyInput('\u2212250.75'), -250.75);
  });
}
