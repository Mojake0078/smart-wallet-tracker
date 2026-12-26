/// بنوك خارج مصر، للدليل اللي جنب سجل البنك المركزي المصري.
///
/// السجل المصري في `bank_directory.dart` فيه 37 بنك و8 محافظ. الناقص كان
/// بنوك بره مصر، وده اللي هنا: البنوك المرخّصة المحلية في سبع دول عربية،
/// بأسمائها العربية زي ما قوائم البنوك المركزية وقوائم ويكيبيديا العربية
/// كتبتها (اتقرت في 17 ديسمبر 2026).
///
/// **مفيش لوجو هنا، وده مقصود.** اللوجوهات في التطبيق اللي في `assets/logos`
/// اتاخدت من مواقع البنوك المصرية بس ومعاها ملف مصدر. اللوجو علامة تجارية،
/// واستخدام علامة بنك ما عندناش حق استخدامها مخالف — فكل بنك هنا بياخد
/// **علامة محايدة**: أول حرفين من اسمه العربي على بلاطة، والشاشة بتقول إنها
/// علامة محايدة مش لوجو البنك. البنك اللي يتضاف ليه لوجو بعدين لازم يبقى
/// معاه مصدر وحق استخدام زي باقي اللي في الريبو.
///
/// اللي مش هنا: البنوك المركزية، والبنوك الحكومية المتخصصة (إسكان وتنمية)،
/// وفروع البنوك الأجنبية اللي أصلها في بلد تانية (بتتلقى في بلدها)، والبنوك
/// اللي اندمجت أو اتشالت.
library;

import 'package:flutter/foundation.dart' show immutable;

/// بنك واحد بره مصر.
@immutable
class OraBankAbroad {
  const OraBankAbroad(this.countryCode, this.countryAr, this.nameAr);

  /// كود الدولة (ISO-2)، للتصفية.
  final String countryCode;

  /// اسم الدولة بالعربي زي ما بيتعرض في الشيب.
  final String countryAr;

  /// اسم البنك بالعربي.
  final String nameAr;
}

/// مصدر القايمة وتاريخ قراءتها — بيتعرض في الشاشة، مش مخفي في تعليق.
const String kOraBanksAbroadSource =
    'قوائم البنوك المرخّصة المنشورة، ومقالات «قائمة البنوك» في ويكيبيديا '
    'العربية، اتقرت في 17 ديسمبر 2026';

/// ترتيب الدول في شيب التصفية.
const List<String> kOraBankCountryOrder = <String>[
  'SA',
  'AE',
  'KW',
  'QA',
  'BH',
  'OM',
  'JO',
];

const List<OraBankAbroad> kOraBanksAbroad = <OraBankAbroad>[
  // ── السعودية ──────────────────────────────────────────────────────────
  OraBankAbroad('SA', 'السعودية', 'البنك الأهلي السعودي'),
  OraBankAbroad('SA', 'السعودية', 'مصرف الراجحي'),
  OraBankAbroad('SA', 'السعودية', 'بنك الرياض'),
  OraBankAbroad('SA', 'السعودية', 'البنك السعودي الأول'),
  OraBankAbroad('SA', 'السعودية', 'البنك العربي الوطني'),
  OraBankAbroad('SA', 'السعودية', 'مصرف الإنماء'),
  OraBankAbroad('SA', 'السعودية', 'البنك السعودي الفرنسي'),
  OraBankAbroad('SA', 'السعودية', 'البنك السعودي للاستثمار'),
  OraBankAbroad('SA', 'السعودية', 'بنك البلاد'),
  OraBankAbroad('SA', 'السعودية', 'بنك الجزيرة'),
  OraBankAbroad('SA', 'السعودية', 'بنك الخليج الدولي - السعودية'),
  OraBankAbroad('SA', 'السعودية', 'بنك إس تي سي'),
  OraBankAbroad('SA', 'السعودية', 'بنك دال 360'),
  OraBankAbroad('SA', 'السعودية', 'بنك فيجن'),
  // ── الإمارات ──────────────────────────────────────────────────────────
  OraBankAbroad('AE', 'الإمارات', 'بنك أبوظبي التجاري'),
  OraBankAbroad('AE', 'الإمارات', 'مصرف أبوظبي الإسلامي'),
  OraBankAbroad('AE', 'الإمارات', 'مصرف عجمان'),
  OraBankAbroad('AE', 'الإمارات', 'بنك المارية المحلي'),
  OraBankAbroad('AE', 'الإمارات', 'المصرف العربي للاستثمار والتجارة الخارجية'),
  OraBankAbroad('AE', 'الإمارات', 'بنك الشارقة'),
  OraBankAbroad('AE', 'الإمارات', 'البنك التجاري الدولي'),
  OraBankAbroad('AE', 'الإمارات', 'بنك دبي التجاري'),
  OraBankAbroad('AE', 'الإمارات', 'بنك دبي المالي'),
  OraBankAbroad('AE', 'الإمارات', 'بنك دبي الإسلامي'),
  OraBankAbroad('AE', 'الإمارات', 'بنك الإمارات للاستثمار'),
  OraBankAbroad('AE', 'الإمارات', 'بنك الإمارات الإسلامي'),
  OraBankAbroad('AE', 'الإمارات', 'بنك الإمارات دبي الوطني'),
  OraBankAbroad('AE', 'الإمارات', 'بنك أبوظبي الأول'),
  OraBankAbroad('AE', 'الإمارات', 'بنك الاستثمار'),
  OraBankAbroad('AE', 'الإمارات', 'بنك المشرق'),
  OraBankAbroad('AE', 'الإمارات', 'بنك الفجيرة الوطني'),
  OraBankAbroad('AE', 'الإمارات', 'بنك رأس الخيمة الوطني'),
  OraBankAbroad('AE', 'الإمارات', 'بنك أم القيوين الوطني'),
  OraBankAbroad('AE', 'الإمارات', 'مصرف الشارقة الإسلامي'),
  OraBankAbroad('AE', 'الإمارات', 'البنك العربي المتحد'),
  OraBankAbroad('AE', 'الإمارات', 'ويو بنك'),
  OraBankAbroad('AE', 'الإمارات', 'مصرف الإمارات للتنمية'),
  // ── الكويت ────────────────────────────────────────────────────────────
  OraBankAbroad('KW', 'الكويت', 'بنك الكويت الوطني'),
  OraBankAbroad('KW', 'الكويت', 'بنك الخليج'),
  OraBankAbroad('KW', 'الكويت', 'البنك التجاري الكويتي'),
  OraBankAbroad('KW', 'الكويت', 'البنك الأهلي الكويتي'),
  OraBankAbroad('KW', 'الكويت', 'بنك الكويت الدولي'),
  OraBankAbroad('KW', 'الكويت', 'بنك برقان'),
  OraBankAbroad('KW', 'الكويت', 'بيت التمويل الكويتي'),
  OraBankAbroad('KW', 'الكويت', 'بنك بوبيان'),
  OraBankAbroad('KW', 'الكويت', 'بنك وربة'),
  // ── قطر ───────────────────────────────────────────────────────────────
  OraBankAbroad('QA', 'قطر', 'مصرف قطر الإسلامي'),
  OraBankAbroad('QA', 'قطر', 'بنك قطر الدولي الإسلامي'),
  OraBankAbroad('QA', 'قطر', 'مصرف الريان'),
  OraBankAbroad('QA', 'قطر', 'بنك قطر الوطني'),
  OraBankAbroad('QA', 'قطر', 'البنك التجاري القطري'),
  OraBankAbroad('QA', 'قطر', 'بنك الدوحة'),
  OraBankAbroad('QA', 'قطر', 'بنك بروة'),
  OraBankAbroad('QA', 'قطر', 'البنك الأهلي (قطر)'),
  OraBankAbroad('QA', 'قطر', 'بنك قطر للتنمية'),
  // ── البحرين ───────────────────────────────────────────────────────────
  OraBankAbroad('BH', 'البحرين', 'بنك البحرين الوطني'),
  OraBankAbroad('BH', 'البحرين', 'بنك البحرين والكويت'),
  OraBankAbroad('BH', 'البحرين', 'البنك الأهلي المتحد'),
  OraBankAbroad('BH', 'البحرين', 'بنك المستقبل'),
  OraBankAbroad('BH', 'البحرين', 'بنك البحرين الإسلامي'),
  OraBankAbroad('BH', 'البحرين', 'بنك البحرين للتنمية'),
  OraBankAbroad('BH', 'البحرين', 'بنك الخليج الدولي'),
  OraBankAbroad('BH', 'البحرين', 'بنك طيب'),
  OraBankAbroad('BH', 'البحرين', 'البنك البحريني السعودي'),
  OraBankAbroad('BH', 'البحرين', 'بنك البركة الإسلامي'),
  OraBankAbroad('BH', 'البحرين', 'المصرف الخليجي التجاري'),
  OraBankAbroad('BH', 'البحرين', 'بنك الإثمار'),
  OraBankAbroad('BH', 'البحرين', 'مجموعة جي إف إتش المالية'),
  OraBankAbroad('BH', 'البحرين', 'بنك الاستثمار الفلسطيني'),
  OraBankAbroad('BH', 'البحرين', 'بنك إلى الرقمي'),
  // ── عُمان ─────────────────────────────────────────────────────────────
  OraBankAbroad('OM', 'عُمان', 'بنك ظفار'),
  OraBankAbroad('OM', 'عُمان', 'بنك مسقط'),
  OraBankAbroad('OM', 'عُمان', 'البنك الوطني العماني'),
  OraBankAbroad('OM', 'عُمان', 'بنك عمان العربي'),
  OraBankAbroad('OM', 'عُمان', 'بنك صحار الدولي'),
  OraBankAbroad('OM', 'عُمان', 'بنك نزوى'),
  OraBankAbroad('OM', 'عُمان', 'بنك العز الإسلامي'),
  // ── الأردن ────────────────────────────────────────────────────────────
  OraBankAbroad('JO', 'الأردن', 'البنك العربي'),
  OraBankAbroad('JO', 'الأردن', 'المؤسسة العربية المصرفية (الأردن)'),
  OraBankAbroad('JO', 'الأردن', 'بنك الأردن'),
  OraBankAbroad('JO', 'الأردن', 'بنك القاهرة عمان'),
  OraBankAbroad('JO', 'الأردن', 'بنك الاستثمار العربي الأردني'),
  OraBankAbroad('JO', 'الأردن', 'بنك المال الأردني'),
  OraBankAbroad('JO', 'الأردن', 'البنك التجاري الأردني'),
  OraBankAbroad('JO', 'الأردن', 'بنك الكويت الأردني'),
  OraBankAbroad('JO', 'الأردن', 'البنك الأهلي الأردني'),
  OraBankAbroad('JO', 'الأردن', 'بنك الإسكان للتجارة والتمويل'),
  OraBankAbroad('JO', 'الأردن', 'بنك الاستثمار (الأردن)'),
  OraBankAbroad('JO', 'الأردن', 'بنك الاتحاد'),
  OraBankAbroad('JO', 'الأردن', 'البنك العربي الإسلامي الدولي'),
  OraBankAbroad('JO', 'الأردن', 'البنك الإسلامي الأردني'),
  OraBankAbroad('JO', 'الأردن', 'بنك صفوة الإسلامي'),
  OraBankAbroad('JO', 'الأردن', 'بنك بلينك'),
  OraBankAbroad('JO', 'الأردن', 'ريفلكت'),
];

/// الدول اللي في القايمة، بترتيب العرض.
List<String> oraBankCountries() {
  final List<String> codes = <String>[];
  for (final OraBankAbroad bank in kOraBanksAbroad) {
    if (!codes.contains(bank.countryCode)) codes.add(bank.countryCode);
  }
  codes.sort((String a, String b) {
    final int ia = kOraBankCountryOrder.indexOf(a);
    final int ib = kOraBankCountryOrder.indexOf(b);
    return (ia < 0 ? 99 : ia).compareTo(ib < 0 ? 99 : ib);
  });
  return codes;
}

/// اسم الدولة من كودها.
String oraCountryNameAr(String code) {
  for (final OraBankAbroad bank in kOraBanksAbroad) {
    if (bank.countryCode == code) return bank.countryAr;
  }
  return 'مصر';
}

/// الكلمات اللي مش بتدخل في العلامة المحايدة: بتتكرر في كل اسم، فلو دخلت
/// كل البنوك هتاخد نفس الحرفين.
const List<String> _kNameFillers = <String>[
  'بنك',
  'مصرف',
  'البنك',
  'المصرف',
  'شركة',
];

/// العلامة المحايدة: أول حرفين من الاسم العربي بعد شيل «بنك» و«مصرف» و«ال».
///
/// «مصرف الراجحي» → «را»، «بنك ظفار» → «ظف». دي علامة التطبيق، مش لوجو
/// البنك، وبتتعرض على بلاطة مربعة زي المونوجرام المصري.
String oraNeutralMark(String nameAr) {
  final List<String> words = nameAr
      .replaceAll(RegExp(r'[\(\)\[\]،,\.\-]'), ' ')
      .split(RegExp(r'\s+'))
      .map((String word) => word.trim())
      .where((String word) => word.isNotEmpty && !_kNameFillers.contains(word))
      .map(
        (String word) =>
            word.startsWith('ال') && word.length > 3 ? word.substring(2) : word,
      )
      .where((String word) => word.isNotEmpty)
      .toList();
  if (words.isEmpty) return nameAr.isEmpty ? '؟' : nameAr.substring(0, 1);
  if (words.length == 1) {
    final String only = words.first;
    return only.length >= 2 ? only.substring(0, 2) : only;
  }
  return '${words[0][0]}${words[1][0]}';
}

/// فلترة الدليل: بحث بالاسم أو الدولة، وتصفية بالدولة.
///
/// البحث بيتجاهل الهمزات والألف المقصورة والتشكيل، عشان «الاهلي» تلاقي
/// «الأهلي» و«مصطفي» تلاقي «مصطفى» — اللي بيكتب على الموبايل بيكتب بالشكل
/// الأسهل.
List<OraBankAbroad> filterOraBanksAbroad(String query, {String? countryCode}) {
  final String needle = oraFoldArabic(query);
  return <OraBankAbroad>[
    for (final OraBankAbroad bank in kOraBanksAbroad)
      if ((countryCode == null || bank.countryCode == countryCode) &&
          (needle.isEmpty ||
              oraFoldArabic(bank.nameAr).contains(needle) ||
              oraFoldArabic(bank.countryAr).contains(needle)))
        bank,
  ];
}

String oraFoldArabic(String text) => text
    .replaceAll('أ', 'ا')
    .replaceAll('إ', 'ا')
    .replaceAll('آ', 'ا')
    .replaceAll('ى', 'ي')
    .replaceAll('ة', 'ه')
    .replaceAll(RegExp(r'[\u064B-\u0652]'), '')
    .trim()
    .toLowerCase();
