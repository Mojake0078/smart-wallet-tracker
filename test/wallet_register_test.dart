import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/bank_directory.dart';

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

    test('a short wallet name still finds its wallet', () {
      expect(bankEntryFor('فودافون')?.number, 101);
    });

    test('a short bank word stays with the bank, not the wallet', () {
      // «أهلي» أقرب للبنك الأهلي المصري منها لأهلي كاش.
      expect(bankEntryFor('أهلي')?.number, 2);
      expect(bankEntryFor('اهلي')?.number, 2);
    });

    test('the generic word for wallet matches nothing', () {
      expect(bankEntryFor('كاش'), isNull);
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
}
