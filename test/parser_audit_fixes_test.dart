// الأربعة اللي طلعت من تدقيق المحلّل: كل واحد بيحوّل رسالة لحاجة مش موجودة
// في حساب محمد. الاختبار بيشتغل على نصوص الرسايل نفسها، مش على وصفها.
//
// المصدر: cases-add.tsv من تدقيق ١٣ ديسمبر، وأول صفين هنا هم نفس الرسالتين
// اللي التقرير قال إنهم بيتسجلوا مصروف مش موجود.
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/main.dart' as app;

void main() {
  group('a declined message records nothing', () {
    test('declined transfer, Arabic', () {
      final app.ParsedSmsResult? parsed = app.EgyptSmsParser.parse(
        'بنك مصر',
        'بنك مصر: تم رفض تحويل بمبلغ 1,000.00 ج.م من حسابك 1234 لعدم كفاية الرصيد',
      );
      expect(parsed, isNull, reason: 'الرفض مكانش المفروض يتسجل معاملة');
    });

    test('declined transfer, English', () {
      final app.ParsedSmsResult? parsed = app.EgyptSmsParser.parse(
        'NBE',
        'Your transfer of EGP 1,000.00 from account 1234 was declined due to insufficient funds. Available balance EGP 250.00',
      );
      expect(parsed, isNull);
    });

    test('declined purchase, Arabic', () {
      final app.ParsedSmsResult? parsed = app.EgyptSmsParser.parse(
        'CIB',
        'تم رفض عملية الشراء بمبلغ 5,000.00 جم على بطاقتك ***3321 لدى IKEA EGYPT بتاريخ 10/12/2026 لعدم كفاية الرصيد.',
      );
      expect(parsed, isNull);
    });

    test('declined purchase, English', () {
      final app.ParsedSmsResult? parsed = app.EgyptSmsParser.parse(
        'CIB',
        'Declined: Transaction of EGP 5,000.00 on card ***3321 at IKEA EGYPT on 10/12/2026 was declined due to insufficient funds. For help call 19000',
      );
      expect(parsed, isNull);
    });
  });

  test('an English mobile top-up is spending, not income', () {
    final app.ParsedSmsResult? parsed = app.EgyptSmsParser.parse(
      'VODAFONE',
      'Top-up of EGP 50.00 to 01012345678 was successful',
    );
    expect(parsed, isNotNull);
    expect(parsed!.amount, 50.0);
    expect(parsed.type, 'debit',
        reason: 'شحن رصيد الموبايل فلوس خارجة، مش دخل');
  });

  test('an Arabic reversal is income, not an expense', () {
    final app.ParsedSmsResult? parsed = app.EgyptSmsParser.parse(
      'CIB',
      'تم عكس عملية بمبلغ 250.00 ج.م على بطاقتك المنتهية بـ 4321. رصيدك الحالي 3,500.00 ج.م',
    );
    expect(parsed, isNotNull);
    expect(parsed!.amount, 250.0);
    expect(parsed.type, 'credit', reason: 'العكس بيرجّع فلوس، مش بيصرفها');
  });
}
