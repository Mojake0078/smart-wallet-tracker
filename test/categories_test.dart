// سجل التصنيفات: كل تصنيف له معرّف وأيقونة واسمين، والنص المحفوظ في
// المعاملات (عربي حر من المحلل) بيوصل لتصنيف واحد بس.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/categories.dart';

void main() {
  test('ids are unique and every entry carries an icon and both names', () {
    final Set<String> ids = <String>{};
    for (final AppCategory c in kCategories) {
      expect(ids.add(c.id), isTrue, reason: 'معرّف مكرر: ${c.id}');
      expect(c.nameAr.trim(), isNotEmpty);
      expect(c.nameEn.trim(), isNotEmpty);
      expect(c.icon, isNotNull);
    }
  });

  test('every category the parser can store lands on a real category', () {
    // دي النصوص اللي `_classifyCategory` في main.dart بيحفظها بالحرف.
    const List<String> stored = <String>[
      'طعام وبقالة',
      'تحويلات',
      'فواتير واتصالات',
      'مواصلات ووقود',
      'تسوق واشتراكات',
      'دخل واسترداد',
      'مصاريف عامة',
    ];
    for (final String s in stored) {
      final AppCategory c = categoryFor(s);
      expect(c.id, isNot(''), reason: s);
      expect(kCategories.contains(c), isTrue);
    }
    // أهم تلاتة لصاحب المشروع، بالاسم.
    expect(categoryFor('طعام وبقالة').id, 'food');
    expect(categoryFor('مواصلات ووقود').id, 'transport');
    expect(categoryFor('فواتير واتصالات').id, 'bills');
    // «اتصالات» موجودة في النص، لكن الفواتير بتفوز بالترتيب.
    expect(categoryFor('فواتير واتصالات').id, 'bills');
    expect(categoryFor('باقة إنترنت').id, 'internet_mobile');
    expect(categoryFor('مصاريف عامة').id, 'other');
  });

  test('the registry is the 52-concept union, in order', () {
    // اتحاد قوائم HomeSum وORA وSAY بعد حذف المكرر: 46 مصروف + 6 دخل
    // (خمسة مسمّاة، و«دخل» العام اللي المحلّل بيرجّعه)، زائد «رسوم بنكية»
    // اللي صاحب المشروع طلبها عشان الرسوم ماتختلطش بـ«أخرى».
    expect(kCategories.map((AppCategory c) => c.id).toList(), <String>[
      'food',
      'restaurants',
      'coffee',
      'transport',
      'fuel',
      'car',
      'maintenance',
      'shopping',
      'clothing',
      'furniture',
      'electronics',
      'bills',
      'utilities',
      'rent',
      'internet_mobile',
      'subscriptions',
      'installments',
      'home',
      'health',
      'pharmacy',
      'sports',
      'education',
      'kids',
      'entertainment',
      'travel',
      'personal_care',
      'work',
      'business',
      'home_help',
      'pets',
      'gifts',
      'insurance',
      'taxes_fees',
      'loans',
      'savings',
      'investment',
      'transfers',
      'mobile_wallet',
      'atm_withdrawal',
      'card_payment',
      'charity',
      'zakat',
      'gam3eya',
      'family',
      'bank_fees',
      'other',
      'salary',
      'freelance',
      'bonus',
      'cashback',
      'refund',
      'income',
    ]);
    expect(kCategories.length, 52);
    expect(
      kCategories
          .where((AppCategory c) => c.kind == CategoryKind.expense)
          .length,
      46,
    );
    expect(
      kCategories
          .where((AppCategory c) => c.kind == CategoryKind.income)
          .length,
      6,
    );
  });

  test('food and restaurants stay two top-level rows, as he asked', () {
    final AppCategory food = categoryById('food');
    final AppCategory restaurants = categoryById('restaurants');
    expect(food.nameAr, 'أكل');
    expect(restaurants.nameAr, 'مطاعم');
    expect(food.id, isNot(restaurants.id));
    // المرجع بيحطهم تحت «أكل»، والمنتقي بيعرضهم مسطّحين.
    expect(restaurants.parent, 'food');
    expect(food.parent, isNull);
  });

  test('unknown or empty text falls back to other instead of throwing', () {
    expect(categoryFor(null).id, 'other');
    expect(categoryFor('').id, 'other');
    expect(categoryFor('حاجة غريبة خالص').id, 'other');
    expect(categoryById('nope').id, 'other');
    expect(categoryById('food').nameEn, 'Food');
  });
}
