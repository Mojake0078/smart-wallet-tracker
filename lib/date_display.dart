// صيغة اليوم في التطبيق كله، في مكان واحد.
//
// محمد شاف تلات صيغ لتاريخ واحد: «12/12/2026 · 21:14» في قايمة المراجعة،
// «2026-12-17» في الإضافة، «ديسمبر 2026» في التقرير. القاعدة اللي اتفقت
// عليها: الشهر لوحده «ديسمبر 2026»، وأي يوم بيتسمى «12 ديسمبر 2026»،
// ولو معاه وقت «12 ديسمبر 2026 · 21:14».
//
// استثناء واحد مقصود: معاينة استيراد كشف الحساب بتفضل ISO (2026-12-01)
// لأنها بتعرض السطر زي ما هو في الملف، وده اللي بيخلي المستخدم يتأكد إن
// الأعمدة اتقريت بترتيبها. ما تتغيّرش لصيغة عربية.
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
