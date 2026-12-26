/// أدوات قراءة النص العربي اللي بيتكلم أو اللي بيتقرا من صورة.
///
/// الكلام العربي المكتوب بيتكتب بأشكال مختلفة للحرف الواحد («قهوة» و«قهوه»
/// و«القهوة»)، والنص اللي جاي من التعرف الصوتي بيطلع بأرقام هندية أحياناً.
/// كل المطابقة في المسار ده بتعدي من هنا، فالكلمة الواحدة بتتطابق بنفس
/// القاعدة في الجملة وفي الفاتورة.
library;

import '../../categories.dart';
import '../../digits.dart';

/// كلمات زيادة على اللي في سجل التصنيفات: الكلام اليومي اللي المستخدم بيقوله
/// ومش مكتوب في السجل. المفاتيح معرّفات تصنيفات موجودة في `categories.dart`.
const Map<String, List<String>> _spokenKeywords = <String, List<String>>{
  'coffee': <String>[
    'قهوة',
    'كافيه',
    'كوفي',
    'ستاربكس',
    'كافيتيريا',
    'نسكافيه',
  ],
  'restaurants': <String>[
    'مطعم',
    'عشاء',
    'غدا',
    'فطار',
    'برجر',
    'بيتزا',
    'كشري',
    'فول',
    'طعمية',
    'ساندوتش',
    'وجبة',
    'ماكدونالدز',
    'كنتاكي',
    'بوفيه',
  ],
  'food': <String>[
    'سوبر ماركت',
    'بقالة',
    'خضار',
    'فاكهة',
    'جبنة',
    'لحمة',
    'فراخ',
    'سمك',
    'سوق',
    'اكل',
    'طعام',
  ],
  'transport': <String>[
    'تاكسي',
    'اوبر',
    'كريم',
    'مترو',
    'اتوبيس',
    'ميكروباص',
    'مشوار',
    'توك توك',
    'قطر',
    'قطار',
    'اندرايف',
  ],
  'fuel': <String>['بنزين', 'وقود', 'محطة', 'تعبية', 'سولار', 'ديزل'],
  'pharmacy': <String>['صيدلية', 'دوا', 'ادوية', 'روشتة', 'فيتامين'],
  'health': <String>[
    'دكتور',
    'عيادة',
    'مستشفى',
    'تحليل',
    'اشعة',
    'اسنان',
    'سنان',
  ],
  'bills': <String>['فاتورة', 'كهربا', 'غاز', 'مياه', 'تليفون ارضي'],
  'internet_mobile': <String>[
    'انترنت',
    'نت',
    'باقة',
    'شحن',
    'فودافون',
    'اورنج',
    'اتصالات',
    'وي',
  ],
  'clothing': <String>[
    'هدوم',
    'ملابس',
    'جزمة',
    'تيشيرت',
    'بنطلون',
    'قميص',
    'فستان',
  ],
  'electronics': <String>[
    'موبايل',
    'لاب توب',
    'شاشة',
    'سماعة',
    'تليفزيون',
    'شاحن',
  ],
  'entertainment': <String>['سينما', 'فيلم', 'لعبة', 'خروجة', 'حفلة'],
  'education': <String>['كورس', 'مدرسة', 'جامعة', 'كتاب', 'دروس', 'مذكرات'],
  'subscriptions': <String>[
    'اشتراك',
    'نتفليكس',
    'سبوتيفاي',
    'شاهد',
    'يوتيوب بريميوم',
  ],
  'gifts': <String>['هدية', 'هدايا'],
  'charity': <String>['صدقة', 'تبرع'],
  'sports': <String>['جيم', 'نادي', 'رياضة'],
  'personal_care': <String>['حلاق', 'كوافير', 'صالون', 'مساج'],
  'home_help': <String>['شغالة', 'تنظيف', 'خادمة'],
  'pets': <String>['اكل قطط', 'اكل كلاب', 'بيطري'],
  'travel': <String>['طيران', 'تذكرة', 'فندق', 'سفرية', 'عمرة', 'رحل'],
  'car': <String>['عربية', 'سيارة', 'رخصة'],
  'maintenance': <String>['صيانة', 'تصليح', 'ميكانيكي', 'كهربائي عربية'],
  'furniture': <String>['كنبة', 'سرير', 'اثاث', 'مرتبة'],
  'kids': <String>['بيبي', 'لعب اطفال', 'حضانة'],
  'atm_withdrawal': <String>['سحب', 'ماكينة', 'صراف'],
  'transfers': <String>['تحويل', 'حوالة'],
  'salary': <String>['راتب', 'مرتب'],
  'freelance': <String>['فريلانس', 'شغل حر'],
  'bonus': <String>['مكافاة', 'بونص'],
  'refund': <String>['استرداد', 'ارجاع'],
  'insurance': <String>['تامين'],
  'taxes_fees': <String>['ضرائب', 'رسوم', 'مخالفة'],
  'loans': <String>['قرض', 'قروض'],
  'installments': <String>['قسط', 'اقساط'],
  'savings': <String>['توفير', 'مدخرات'],
  'investment': <String>['استثمار', 'اسهم'],
  'bank_fees': <String>['عمولة', 'مصاريف بنك'],
  'mobile_wallet': <String>['محفظة', 'كاش'],
  'gam3eya': <String>['جمعية'],
  'rent': <String>['ايجار'],
};

/// بيوحّد النص للمقارنة: أرقام لاتينية، من غير تشكيل ولا تطويل، والحروف
/// اللي بتتكتب بأكتر من شكل بتتوحّد.
///
/// ده مش تعديل على النص المعروض: النص الأصلي بيتخزن زي ما هو، وده بيتبني
/// على نسخة مؤقتة للمقارنة بس.
String normalizeForMatch(String input) {
  var out = normalizeDigits(input);
  out = out.replaceAll(RegExp(r'[\u064B-\u0652\u0670\u0640]'), '');
  out = out.replaceAll(RegExp(r'[\u200e\u200f\u061c\u202a-\u202e]'), ' ');
  out = out
      .replaceAll('أ', 'ا')
      .replaceAll('إ', 'ا')
      .replaceAll('آ', 'ا')
      .replaceAll('ى', 'ي')
      .replaceAll('ة', 'ه')
      .replaceAll('ؤ', 'و')
      .replaceAll('ئ', 'ي');
  return out.replaceAll(RegExp(r'\s+'), ' ').trim().toLowerCase();
}

/// كلمات النص، من غير علامات ولا أرقام هندية (اللي اتحوّلت قبل كده).
List<String> tokensOf(String text) =>
    normalizeForMatch(text)
        .split(RegExp(r'[^0-9a-z\u0621-\u064a]+'))
        .where((String token) => token.isNotEmpty)
        .toList();

/// النص اللي بيتعرض للمستخدم: أرقام لاتينية ومن غير تشكيل، والحروف زي ما
/// كتبها. المطابقة بتستخدم [normalizeForMatch]، لكن الاسم اللي بيتحفظ لازم
/// يفضل «القهوة» مش «القهوه».
String displayText(String input) =>
    normalizeDigits(input)
        .replaceAll(RegExp(r'[\u064B-\u0652\u0670\u0640]'), '')
        .replaceAll(RegExp(r'[\u200e\u200f\u061c\u202a-\u202e]'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();

/// «ال» في أول الكلمة مش بتغيّر معناها: «القهوة» هي «قهوة».
String _bare(String token) =>
    token.length > 3 && token.startsWith('ال') ? token.substring(2) : token;

/// هل العبارة موجودة في النص ككلمة أو كجملة كاملة، مش كجزء من كلمة أطول؟
///
/// المطابقة الجزئية كانت هتخلّي «نت» تطابق «بنت»، و«سوق» تطابق «سواق».
bool containsPhrase(String text, String phrase) {
  final List<String> haystack = tokensOf(text)
      .map(_bare)
      .toList(growable: false);
  final List<String> needle = tokensOf(phrase)
      .map(_bare)
      .toList(growable: false);
  if (needle.isEmpty || haystack.length < needle.length) return false;
  for (int i = 0; i + needle.length <= haystack.length; i++) {
    var matched = true;
    for (int j = 0; j < needle.length; j++) {
      if (haystack[i + j] != needle[j]) {
        matched = false;
        break;
      }
    }
    if (matched) return true;
  }
  return false;
}

/// التصنيف اللي النص بيشاور عليه، أو null لو النص ما قالش تصنيف.
///
/// الترتيب مقصود: تصنيفات المستخدم الأول (لو هو سمّى حاجة، اختياره بيفوز)،
/// بعدها كلام الشارع المصري، وبعدها أسماء السجل نفسه.
String? categoryIdFromText(String text) {
  for (final AppCategory category in kCustomCategories) {
    if (containsPhrase(text, category.nameAr)) return category.id;
  }
  for (final MapEntry<String, List<String>> entry in _spokenKeywords.entries) {
    for (final String word in entry.value) {
      if (containsPhrase(text, word)) return entry.key;
    }
  }
  for (final AppCategory category in kCategories) {
    if (containsPhrase(text, category.nameAr)) return category.id;
    for (final String word in category.matches) {
      if (containsPhrase(text, word)) return category.id;
    }
  }
  return null;
}

/// رقم واحد من نص زي `1,240.50` أو `١٢٠٠` أو `50,5`.
///
/// الفاصلة بتتقري آلاف أو عشرية حسب اللي بعدها، ومش بنفترض.
double? parseMoneyToken(String token) {
  final String cleaned = normalizeDigits(token).trim();
  if (cleaned.isEmpty) return null;
  final bool hasComma = cleaned.contains(',');
  final bool hasDot = cleaned.contains('.');
  String normalized;
  if (hasComma && hasDot) {
    normalized = cleaned.replaceAll(',', '');
  } else if (hasComma) {
    final int after = cleaned.length - cleaned.lastIndexOf(',') - 1;
    normalized = after == 3
        ? cleaned.replaceAll(',', '')
        : cleaned.replaceAll(',', '.');
  } else {
    normalized = cleaned;
  }
  final double? value = double.tryParse(normalized);
  if (value == null || value <= 0 || value >= 100000000) return null;
  return value;
}

/// كل الأرقام اللي ممكن تكون مبلغ في سطر واحد.
///
/// السنين والتواريخ والنسب والأرقام الملزوقة في شرطة أو نقطتين (تواريخ،
/// ساعات، أرقام موبايل) بتتخطى: الرقم اللي في «10/12/2026» مش مبلغ.
List<double> moneyNumbersIn(String line) {
  final String text = normalizeDigits(line);
  final List<double> out = <double>[];
  final RegExp pattern = RegExp(r'\d+(?:[.,]\d{3})*(?:[.,]\d{1,2})?');
  for (final RegExpMatch match in pattern.allMatches(text)) {
    final String token = match.group(0)!;
    final String before = match.start > 0 ? text[match.start - 1] : '';
    final String after = match.end < text.length ? text[match.end] : '';
    if (before == '/' || before == ':' || before == '%' || before == '-') {
      continue;
    }
    if (after == '/' || after == ':' || after == '%' || after == '-') continue;
    final bool plainInteger = !token.contains(',') && !token.contains('.');
    if (plainInteger && token.length == 4) {
      final int year = int.parse(token);
      if (year >= 1990 && year <= 2100) continue;
    }
    if (plainInteger && token.length > 6) continue;
    final double? value = parseMoneyToken(token);
    if (value == null) continue;
    out.add(value);
  }
  return out;
}

/// التاريخ اللي النص بيقوله، أو null لو ما قالش.
///
/// التاريخ المستحيل (32/13) بيرجع null بدل ما يتصلّح بالتخمين، والكلام
/// اليومي («امبارح»، «أول امبارح») بيتحسب من [now].
DateTime? dateFromText(String text, {DateTime? now}) {
  final DateTime today = now ?? DateTime.now();
  final String normalized = normalizeDigits(text);
  final RegExpMatch? iso = RegExp(r'(\d{4})-(\d{2})-(\d{2})')
      .firstMatch(normalized);
  if (iso != null) {
    final DateTime? parsed = _safeDate(
      int.parse(iso.group(1)!),
      int.parse(iso.group(2)!),
      int.parse(iso.group(3)!),
    );
    if (parsed != null) return parsed;
  }
  final RegExpMatch? dmy = RegExp(r'(\d{1,2})[/\-.](\d{1,2})[/\-.](\d{4})')
      .firstMatch(normalized);
  if (dmy != null) {
    final DateTime? parsed = _safeDate(
      int.parse(dmy.group(3)!),
      int.parse(dmy.group(2)!),
      int.parse(dmy.group(1)!),
    );
    if (parsed != null) return parsed;
  }
  final DateTime day = DateTime(today.year, today.month, today.day);
  if (containsPhrase(normalized, 'اول امبارح')) {
    return day.subtract(const Duration(days: 2));
  }
  if (containsPhrase(normalized, 'من يومين')) {
    return day.subtract(const Duration(days: 2));
  }
  if (containsPhrase(normalized, 'امبارح')) {
    return day.subtract(const Duration(days: 1));
  }
  if (containsPhrase(normalized, 'النهاردة') ||
      containsPhrase(normalized, 'دلوقتي') ||
      containsPhrase(normalized, 'اليوم')) {
    return day;
  }
  return null;
}

DateTime? _safeDate(int year, int month, int day) {
  if (year < 2000 || year > 2100 || month < 1 || month > 12) return null;
  if (day < 1 || day > 31) return null;
  final DateTime date = DateTime(year, month, day);
  if (date.month != month || date.day != day) return null;
  return date;
}
