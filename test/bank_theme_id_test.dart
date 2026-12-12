import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/bank_card_theme.dart';
import 'package:smart_bank_tracker_egypt/bank_directory.dart';

void main() {
  group('bankThemeIdFor adds only the card half to the register', () {
    test('banks with a designed card', () {
      expect(bankThemeIdFor('CIB'), 'cib');
      expect(bankThemeIdFor('البنك التجاري الدولي - CIB'), 'cib');
      expect(bankThemeIdFor('NBE'), 'nbe');
      expect(bankThemeIdFor('البنك الأهلي المصري'), 'nbe');
      expect(bankThemeIdFor('Banque Misr'), 'banque_misr');
      expect(bankThemeIdFor('بنك مصر'), 'banque_misr');
      expect(bankThemeIdFor('QNB'), 'qnb');
      expect(bankThemeIdFor('بنك قطر الوطني'), 'qnb');
      // «Alex Bank» بالمسافة اتضاف لأكواد السجل، فبقى بيروح لبنك الإسكندرية
      // وبيرجع theme الكارت بتاعه.
      expect(bankThemeIdFor('Alex Bank'), 'alex_bank');
      expect(bankThemeIdFor('بنك الإسكندرية'), 'alex_bank');
    });

    test('wallets answer from the register\'s own map, not a second one', () {
      expect(bankEntryFor('InstaPay')?.number, 105);
      expect(bankThemeIdFor('InstaPay'), 'instapay');
      expect(bankThemeIdFor('انستاباي'), 'instapay');
      expect(bankEntryFor('فودافون كاش')?.number, 101);
      expect(bankThemeIdFor('فودافون كاش'), 'vodafone_cash');
      // محفظة على السجل ومفيش لها theme في الخريطة: محايدة، مش لون بنك تاني.
      expect(bankEntryFor('أورنج كاش')?.number, 103);
      expect(bankThemeIdFor('أورنج كاش'), '');
    });

    test('a bank on the register with no card stays neutral', () {
      expect(bankEntryFor('HSBC')?.number, 29);
      expect(bankThemeIdFor('HSBC'), '');
      expect(cardThemeFor(bankThemeIdFor('HSBC')).id, 'unknown');
      expect(bankThemeIdFor('مصرف الراجحي'), '');
      expect(bankThemeIdFor(''), '');
    });

    test('every id it returns is a real theme', () {
      for (final String name in <String>[
        'CIB',
        'NBE',
        'بنك مصر',
        'QNB',
        'بنك الإسكندرية',
        'InstaPay',
        'فودافون كاش',
      ]) {
        final String id = bankThemeIdFor(name);
        expect(id, isNotEmpty, reason: name);
        expect(kBankCardThemes.containsKey(id), isTrue, reason: name);
      }
    });
  });
}
