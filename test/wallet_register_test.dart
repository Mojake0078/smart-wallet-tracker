import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/bank_directory.dart';
import 'package:smart_bank_tracker_egypt/bank_logo.dart';

void main() {
  group('the wallet register', () {
    test('every wallet resolves from its own number range', () {
      expect(bankEntryFor('فودافون كاش')?.number, 101);
      expect(bankEntryFor('اتصالات كاش')?.number, 102);
      expect(bankEntryFor('أورنج كاش')?.number, 103);
      expect(bankEntryFor('WE Pay')?.number, 104);
      expect(bankEntryFor('إنستاباي')?.number, 105);
      expect(bankEntryFor('ميزة')?.number, 106);
      expect(bankEntryFor('أهلي كاش')?.number, 107);
    });

    test('Vodafone Cash resolves to 101 and carries an asset', () {
      expect(bankEntryFor('Vodafone Cash')?.number, 101);
      expect(
        kBankLogos[101]?.assetLight,
        'assets/logos/vodafone.com.eg-on-light.png',
      );
      expect(
        kBankLogos[101]?.assetDark,
        'assets/logos/vodafone.com.eg-on-dark.png',
      );
      // السجل لسه بيقول عريضة، والمقاس في الشيت بيفضل ٦٨×٣٤.
      expect(kBankLogos[101]?.wideMark, isTrue);
      // الملف الجديد مربع بخلفية بيضا من نفسه، فمش محتاج بلاطة غامقة:
      // البلاطة الافتراضية بتقراه في الثيمين.
      expect(kBankLogos[101]?.lightPlate, isFalse);
      expect(kBankLogos[101]?.darkPlate, isFalse);
    });

    test('a full name wins at any length', () {
      // «ميزة» أربع حروف، وبتتطابق كاملة — الحد الأدنى للجزئي مش بيأثر عليها.
      expect(bankEntryFor('ميزة')?.number, 106);
    });

    test('Alex Bank with a space still finds the bank', () {
      expect(bankEntryFor('Alex Bank')?.number, 8);
      expect(bankEntryFor('ALEX BANK')?.number, 8);
      expect(bankEntryFor('AlexBank')?.number, 8);
    });

    test('a short bank word finds its bank', () {
      // «أهلي» اختصار بيتكتب كل يوم، والبنوك بتتجرب قبل المحافظ.
      expect(bankEntryFor('أهلي')?.number, 2);
      expect(bankEntryFor('اهلي')?.number, 2);
      expect(bankEntryFor('الأهلي')?.number, 2);
      // والكويتي بيفضل كويتي.
      expect(bankEntryFor('الأهلي الكويتي')?.number, 18);
    });

    test('a wallet is never matched from a short partial name', () {
      // المحافظ أسماء ماركات، والاختصار فيها أخطر، فبتفضل على ستة حروف.
      expect(bankEntryFor('ميز'), isNull);
      expect(bankEntryFor('فودافون')?.number, 101);
    });

    test('hamza spelling does not change the identity', () {
      expect(bankEntryFor('البنك الاهلي')?.number, 2);
      expect(bankEntryFor('البنك الأهلي الكويتي - مصر')?.number, 18);
      expect(bankEntryFor('انستاباي')?.number, 105);
    });

    test('a bank still resolves exactly as before', () {
      expect(bankEntryFor('بنك مصر - Banque Misr')?.number, 1);
      expect(bankEntryFor('البنك التجاري الدولي - CIB')?.number, 10);
      expect(bankEntryFor('HSBC')?.number, 29);
    });

    test('the card theme ids read the same register', () {
      expect(nonBankIdentityFor('فودافون كاش'), 'vodafone_cash');
      expect(nonBankIdentityFor('InstaPay'), 'instapay');
      expect(nonBankIdentityFor('بنك مصر'), '');
    });
  });

  // كل كلمة في kGenericBankWords ليها اختبارين: لوحدها مفيش، وجوه اسم حقيقي
  // بتفضل بتطابق. اللي يزوّد كلمة في القايمة يزوّد اختبارها هنا.
  group('kGenericBankWords', () {
    for (final String word in kGenericBankWords) {
      test('«$word» لوحدها مش بتعرّف بنك ولا محفظة', () {
        expect(bankEntryFor(word), isNull);
      });
    }

    test('الكلمة جوه اسم أطول مش بتأثر على المطابقة', () {
      expect(bankEntryFor('بنك مصر')?.number, 1);
      expect(bankEntryFor('مصرف أبوظبي الإسلامي - مصر')?.number, 25);
      expect(bankEntryFor('أهلي كاش')?.number, 107);
    });
  });
}
