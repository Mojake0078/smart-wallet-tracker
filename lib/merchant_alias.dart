// نفس المحل بييجي من البنوك بصيغ مختلفة: CARREFOUR، CARREFOUR EGYPT،
// Carrefour Egypt. القائمة دي صريحة، مدخل لكل صيغة، عشان تزيد واحدة واحدة
// من غير مطابقة تقريبية (fuzzy) تخمّن غلط.
//
// المفتاح بيتقارن بعد تنظيف: حروف كابيتال، علامات الترقيم بتتشال، والمسافات
// بتتوحّد. الصيغة اللي مش في القائمة بترجع بتنضيفها بس، فـ Metro و METRO
// يبقوا صف واحد برضه.
const Map<String, String> kMerchantAliases = <String, String>{
  // كارفور
  'CARREFOUR': 'كارفور',
  'CARREFOUR EGYPT': 'كارفور',
};

/// مفتاح التاجر اللي بيتجمّع عليه الترتيب، أو '' لو الاسم فاضي.
String merchantKey(String raw) {
  final String cleaned = raw
      .toUpperCase()
      .replaceAll(
        RegExp(
          r'[.,،؛:•*_/\\()\[\]"'
          "'"
          r'-]+',
        ),
        ' ',
      )
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
  if (cleaned.isEmpty) return '';
  return kMerchantAliases[cleaned] ?? cleaned;
}
