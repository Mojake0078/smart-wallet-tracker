// شارة البنك في صف المعاملة بتقرا المرسل زي ما البنك بيبعته.
//
// صاحب المشروع، ١٢ ديسمبر: صفوف الإمارات دبي الوطني وڤودافون كانت بتتعرض بحرفين من
// أول اسم المرسل («EM»، «VO») بدل لوجو البنك. السبب إن السجل مكتوب بمسافة
// («EMIRATES NBD») والمرسل بييجي من غيرها.
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/bank_directory.dart';

void main() {
  test('المرسل من غير مسافات بيلاقي بنكه في السجل', () {
    expect(bankNumberFor('EmiratesNBD'), 14);
    expect(bankMonogram('EmiratesNBD'), 'ENB');
    expect(bankMarkLetters('EmiratesNBD'), 'ENB');
  });

  test('والمسافة نفسها مابتفرقش', () {
    expect(bankNumberFor('EMIRATES NBD'), 14);
    expect(bankNumberFor('BanqueMisr'), 1);
    expect(bankNumberFor('VodafoneCash'), 101);
  });

  test('الاسم العربي زي ما هو', () {
    expect(bankNumberFor('بنك الإمارات دبي الوطني'), 14);
    expect(bankNumberFor('البنك التجاري الدولي - CIB'), 10);
  });

  test('اللي مش على السجل مابيتخمّنش', () {
    expect(bankNumberFor('16664'), isNull);
    expect(bankNumberFor('VO'), isNull);
  });

  test('مرسل مالوش بنك بياخد أول حرف من كل كلمة، مش حرفين مقطوعين', () {
    // «MO» و«PA» كانوا بيبانوا كاسم مقطوع على صفوف المحاكاة.
    expect(bankMarkLetters('MOB-WALLET'), 'MW');
    expect(bankMarkLetters('PAY-SERVICE'), 'PS');
    expect(bankMarkLetters('CARD-ALERT'), 'CA');
    expect(bankMarkLetters('ATM-NOTIFY'), 'AN');
  });

  test('كلمة واحدة من غير بنك: أول حرف واحد', () {
    expect(bankMarkLetters('BANK'), 'B');
    expect(bankMarkLetters('NILEBANK'), 'N');
  });

  test('البنك المعروف بيفضل بعلامته زي ما هي', () {
    expect(bankMarkLetters('CIB'), 'CIB');
    expect(bankMarkLetters('EG-BANK'), 'EGB');
    expect(bankMarkLetters('NBE'), 'NBE');
  });
}
