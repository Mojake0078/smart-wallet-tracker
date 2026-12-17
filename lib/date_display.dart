// صيغة اليوم في التطبيق كله، في مكان واحد.
//
// محمد شاف تلات صيغ لتاريخ واحد: «12/12/2026 · 21:14» في قايمة المراجعة،
// «2026-12-17» في الإضافة، «ديسمبر 2026» في التقرير. القاعدة اللي اتفقت
// عليها: الشهر لوحده «ديسمبر 2026»، وأي يوم بيتسمى «12 ديسمبر 2026»،
// ولو معاه وقت «12 ديسمبر 2026 · 21:14».
//
// استثناءين مقصودين، مش سهو:
//
// ١. معاينة استيراد كشف الحساب بتفضل ISO (2026-12-01) لأنها بتعرض السطر
//    زي ما هو في الملف، وده اللي بيخلي المستخدم يتأكد إن الأعمدة اتقريت
//    بترتيبها. ما تتغيّرش لصيغة عربية.
//
// وخانة التاريخ في «إضافة حركة» مش استثناء: قرار محمد (١٧ ديسمبر ٢٠٢٦)
// إنها بتعرض «17 ديسمبر 2026» زي باقي التطبيق، حتى وهي خانة بيكتب فيها.
// عشان كده الخانة بتاخد أرقامه برضه: يوم/شهر/سنة أو سنة/شهر/يوم، ولو
// الرقمين الأولانيين يصلحوا للاتنين (12/13/2026 مثلاً) بتقول إنها مش
// واضحة وما بتختارش بدلًا عنه. قاعدة واحدة، من غير استثناء.
//
// أرقام لاتينية زي باقي التطبيق، والشهور عربية.
const List<String> kArabicMonths = <String>[
  'يناير',
  'فبراير',
  'مارس',
  'أبريل',
  'مايو',
  'يونيو',
  'يوليو',
  'أغسطس',
  'سبتمبر',
  'أكتوبر',
  'نوفمبر',
  'ديسمبر',
];

String arabicMonthName(int month) =>
    month >= 1 && month <= 12 ? kArabicMonths[month - 1] : '$month';

/// «12 ديسمبر 2026»
String formatDay(DateTime date) =>
    '${date.day} ${arabicMonthName(date.month)} ${date.year}';

/// «12 ديسمبر 2026 · 21:14»
String formatDayTime(DateTime date) {
  String two(int value) => value.toString().padLeft(2, '0');
  return '${formatDay(date)} · ${two(date.hour)}:${two(date.minute)}';
}

/// «ديسمبر 2026»
String formatMonth(DateTime date) => '${arabicMonthName(date.month)} ${date.year}';

/// «18:20» لوحده. التاريخ والوقت بيتعرضوا في Textين منفصلين: لو اتجمعوا في
/// سلسلة واحدة، علامة «·» المحايدة بتخلي الـbidi يرتّب اليوم في آخر السطر.
String formatTime(DateTime date) {
  String two(int value) => value.toString().padLeft(2, '0');
  return '${two(date.hour)}:${two(date.minute)}';
}

/// نتيجة قراءة تاريخ مكتوب بإيد المستخدم.
class TypedDay {
  const TypedDay.ok(this.date)
      : problem = null;
  const TypedDay.problem(this.problem) : date = null;

  final DateTime? date;
  final String? problem;

  bool get isOk => date != null;
}

/// بيقرا تاريخ مكتوب: «17/12/2026»، «2026-12-17»، «17.12.2026»، «17 12 2026».
///
/// الترتيبين المقبولين بس: يوم/شهر/سنة أو سنة/شهر/يوم. لو الأرقام تصلح
/// للاتنين وبيطلعوا تاريخين مختلفين (12/13/2026) بنقول مش واضح بدل ما
/// نختار لوحدنا — تاريخ بيتحرك شهر لوحده أسوأ حاجة في الخانة دي.
TypedDay parseTypedDay(String input) {
  final String normalised = _latinDigits(input.trim());
  if (normalised.isEmpty) return const TypedDay.problem('اكتب التاريخ');
  final List<String> parts =
      normalised.split(RegExp(r'[^0-9]+')).where((String p) => p.isNotEmpty).toList();
  if (parts.length != 3) {
    return const TypedDay.problem('اكتب التاريخ يوم/شهر/سنة');
  }
  final List<int> numbers = <int>[];
  for (final String part in parts) {
    final int? value = int.tryParse(part);
    if (value == null) return const TypedDay.problem('اكتب التاريخ يوم/شهر/سنة');
    numbers.add(value);
  }

  DateTime? build(int day, int month, int year) {
    if (year < 1900 || year > 2200) return null;
    if (month < 1 || month > 12) return null;
    if (day < 1 || day > 31) return null;
    final DateTime candidate = DateTime(year, month, day);
    // DateTime بيدوّر 31/02 لشهر تاني، فبنرفضه بدل ما نغيّر التاريخ في سرّه.
    if (candidate.day != day || candidate.month != month) return null;
    return candidate;
  }

  // سنة/شهر/يوم لما أول جزء أربع أرقام.
  if (parts[0].length == 4) {
    final DateTime? byYear = build(numbers[2], numbers[1], numbers[0]);
    if (byYear != null) return TypedDay.ok(byYear);
    return const TypedDay.problem('التاريخ ده مش موجود في التقويم');
  }

  // الترتيب المقبول هو يوم/شهر/سنة. لو الأرقام مش بتنفع كده لكن بتنفع
  // شهر/يوم، بنقول مش واضح بدل ما نقلب الترتيب في سرّه.
  final DateTime? dayFirst = build(numbers[0], numbers[1], numbers[2]);
  if (dayFirst != null) return TypedDay.ok(dayFirst);
  final DateTime? monthFirst = build(numbers[1], numbers[0], numbers[2]);
  if (monthFirst != null) {
    return TypedDay.problem(
        'مش واضح: ${numbers[0]}/${numbers[1]} ينفع شهر/يوم — اكتب يوم/شهر/سنة');
  }
  return const TypedDay.problem('التاريخ ده مش موجود في التقويم');
}

/// أرقام عربية (٠١٢…) أو فارسية (۰۱۲…) → لاتينية، عشان الخانة تقبل اللي
/// بيكتبه لوحة المفاتيح العربية من غير ما ترفضه.
String _latinDigits(String input) {
  final StringBuffer out = StringBuffer();
  for (final int code in input.runes) {
    if (code >= 0x0660 && code <= 0x0669) {
      out.writeCharCode(0x30 + code - 0x0660);
    } else if (code >= 0x06F0 && code <= 0x06F9) {
      out.writeCharCode(0x30 + code - 0x06F0);
    } else {
      out.writeCharCode(code);
    }
  }
  return out.toString();
}
