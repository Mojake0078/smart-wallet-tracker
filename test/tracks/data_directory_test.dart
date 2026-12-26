/// دليل البنوك: تكامل القايمة، والبحث، والعلامة المحايدة.
///
/// الاختبار بيتأكد إن مفيش اسم فاضي، ومفيش تكرار، وكل بنك ليه دولة من السبعة،
/// وإن البحث بيلاقي بالشكل اللي المستخدم بيكتبه (بدون همزات ولا تشكيل).
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/bank_directory.dart'
    show kEgyptDirectory, kEgyptBanks, kEgyptWallets;
import 'package:smart_bank_tracker_egypt/bank_logo.dart' show kBankLogos;
import 'package:smart_bank_tracker_egypt/tracks/data/banks_abroad.dart';

final RegExp _arabic = RegExp(r'[\u0600-\u06FF]');

void main() {
  group('بيانات البنوك خارج مصر', () {
    test('كل بنك ليه اسم عربي ودولة معروفة', () {
      expect(kOraBanksAbroad.length, greaterThanOrEqualTo(90));
      for (final OraBankAbroad bank in kOraBanksAbroad) {
        expect(bank.nameAr.trim(), isNotEmpty);
        expect(
          _arabic.hasMatch(bank.nameAr),
          isTrue,
          reason: 'الاسم لازم عربي: ${bank.nameAr}',
        );
        expect(_arabic.hasMatch(bank.countryAr), isTrue);
        expect(
          kOraBankCountryOrder.contains(bank.countryCode),
          isTrue,
          reason: 'دولة مش في الترتيب: ${bank.countryCode}',
        );
        expect(oraCountryNameAr(bank.countryCode), bank.countryAr);
      }
    });

    test('سبع دول، ومفيش بنك مكرر في نفس الدولة', () {
      final Set<String> seen = <String>{};
      for (final OraBankAbroad bank in kOraBanksAbroad) {
        final String key = '${bank.countryCode}|${bank.nameAr}';
        expect(seen.contains(key), isFalse, reason: 'مكرر: $key');
        seen.add(key);
      }
      expect(oraBankCountries().length, 7);
      expect(oraBankCountries(), <String>[
        'SA',
        'AE',
        'KW',
        'QA',
        'BH',
        'OM',
        'JO',
      ]);
    });

    test('مفيش اسم لاتيني على الشاشة: كل الأسماء عربية', () {
      for (final OraBankAbroad bank in kOraBanksAbroad) {
        expect(
          RegExp(r'[A-Za-z]{3,}').hasMatch(bank.nameAr),
          isFalse,
          reason: 'اسم فيه لاتيني: ${bank.nameAr}',
        );
      }
    });
  });

  group('العلامة المحايدة', () {
    test('حرفين من الاسم بعد شيل «بنك» و«مصرف» و«ال»', () {
      expect(oraNeutralMark('مصرف الراجحي'), 'را');
      expect(oraNeutralMark('بنك ظفار'), 'ظف');
      expect(oraNeutralMark('بنك الإمارات دبي الوطني'), 'إد');
      expect(oraNeutralMark('البنك الأهلي السعودي'), 'أس');
    });

    test('كل بنك ليه علامة، ومفيش علامة فاضية', () {
      for (final OraBankAbroad bank in kOraBanksAbroad) {
        final String mark = oraNeutralMark(bank.nameAr);
        expect(mark.trim(), isNotEmpty);
        expect(mark.length, lessThanOrEqualTo(2));
        expect(_arabic.hasMatch(mark), isTrue);
      }
    });
  });

  group('البحث والتصفية', () {
    test('البحث بيلاقي من غير همزات ولا تشكيل', () {
      final List<OraBankAbroad> found = filterOraBanksAbroad('الراجحي');
      expect(found.length, 1);
      expect(found.first.nameAr, 'مصرف الراجحي');

      final List<OraBankAbroad> ahli = filterOraBanksAbroad('الاهلي');
      expect(
        ahli.any((OraBankAbroad bank) => bank.nameAr.contains('الأهلي')),
        isTrue,
      );
    });

    test('التصفية بالدولة بترجّع بنوك الدولة بس', () {
      final List<OraBankAbroad> kuwait = filterOraBanksAbroad(
        '',
        countryCode: 'KW',
      );
      expect(kuwait.isNotEmpty, isTrue);
      expect(
        kuwait.every((OraBankAbroad bank) => bank.countryCode == 'KW'),
        isTrue,
      );
      expect(
        kuwait.length,
        kOraBanksAbroad
            .where((OraBankAbroad b) => b.countryCode == 'KW')
            .length,
      );
    });

    test('بحث مفيش عليه نتيجة بيرجع فاضي مش كله', () {
      expect(filterOraBanksAbroad('بنك مش موجود خالص'), isEmpty);
    });

    test('البحث بالدولة كمان بيشتغل', () {
      expect(
        filterOraBanksAbroad('السعودية')
            .every((OraBankAbroad b) => b.countryCode == 'SA'),
        isTrue,
      );
    });
  });

  group('السجل المصري اللي في التطبيق', () {
    test('سجل مصر 44 (37 بنك و7 محافظ)، واللي ليه لوجو معروف', () {
      expect(kEgyptBanks.length, 37);
      expect(kEgyptWallets.length, 7);
      expect(kEgyptDirectory.length, 44);
      final int withLogo = kEgyptDirectory
          .where((dynamic e) => kBankLogos.containsKey(e.number))
          .length;
      expect(withLogo, greaterThan(20));
      // المحافظ أرقامها من 101، والبنوك من 1.
      expect(kEgyptDirectory.any((dynamic e) => e.number >= 101), isTrue);
    });

    test('مجموع الدليل أكبر من سجل مصر لوحده', () {
      final int total = kEgyptDirectory.length + kOraBanksAbroad.length;
      expect(total, greaterThan(120));
    });
  });
}
