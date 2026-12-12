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

  test('the ids are the agreed canonical set, in order', () {
    // القائمة المتفق عليها مع مسار المالية (ترحيل v3). الترتيب جزء من العقد.
    expect(kCategories.map((AppCategory c) => c.id).toList(), <String>[
      'food',
      'transport',
      'bills',
      'internet_mobile',
      'shopping',
      'health',
      'education',
      'entertainment',
      'transfers',
      'income',
      'other',
    ]);
  });

  test('unknown or empty text falls back to other instead of throwing', () {
    expect(categoryFor(null).id, 'other');
    expect(categoryFor('').id, 'other');
    expect(categoryFor('حاجة غريبة خالص').id, 'other');
    expect(categoryById('nope').id, 'other');
    expect(categoryById('food').nameEn, 'Food & dining');
  });
}
