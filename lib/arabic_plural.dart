// صيغة المعدود في العربي.
//
// العربي بيميّز المفرد والمثنى والجمع في نفس الكلمة: «1 معاملة»،
// «2 معاملتان»، «3-10 معاملات»، و«11 فأكتر» بترجع للمفرد «معاملة».
// الكتابة `$n معاملة` بتطلع غلط في تلات حالات من الأربعة، فالتحويل هنا
// في مكان واحد.
library;

/// الكلمة المناسبة للعدد. [count] ممكن يكون سالب، والعلامة مش مهمة هنا.
String arabicPlural(
  int count, {
  required String one,
  required String two,
  required String few,
  required String many,
}) {
  final int n = count.abs();
  if (n == 1) return one;
  if (n == 2) return two;
  if (n >= 3 && n <= 10) return few;
  return many;
}

/// «3 معاملات»، «1 معاملة»، «2 معاملتان»، «15 معاملة» — المعدود لوحده.
String arabicTransactionsCount(int count) =>
    '$count ${arabicPlural(count, one: 'معاملة', two: 'معاملتان', few: 'معاملات', many: 'معاملة')}';

/// نفس العدد لكن مفعول به («احذف ٢ معاملتين»): المثنى بس اللي بيتغيّر،
/// 3-10 و11+ زي ما هما في الحالتين.
String arabicTransactionsCountObject(int count) =>
    '$count ${arabicPlural(count, one: 'معاملة', two: 'معاملتين', few: 'معاملات', many: 'معاملة')}';
