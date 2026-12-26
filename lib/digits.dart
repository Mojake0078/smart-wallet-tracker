/// تحويل الأرقام العربية/الفارسية لأرقام لاتينية، والفاصلة العشرية العربية.
///
/// الرسائل البنكية بتوصل بالأرقام الهندية كتير، والمحلّل لازم يقارنها بأرقام
/// عادية. الحاجة دي كانت جوّه `EgyptSmsParser.normalizeTo123`، واتنقلت هنا
/// عشان قايمة المراجعة تستخدم نفس التحويل بالظبط من غير ما تستورد التطبيق كله.
library;

const Map<String, String> _digitMap = <String, String>{
  '٠': '0',
  '١': '1',
  '٢': '2',
  '٣': '3',
  '٤': '4',
  '٥': '5',
  '٦': '6',
  '٧': '7',
  '٨': '8',
  '٩': '9',
  '۰': '0',
  '۱': '1',
  '۲': '2',
  '۳': '3',
  '۴': '4',
  '۵': '5',
  '۶': '6',
  '۷': '7',
  '۸': '8',
  '۹': '9',
};

String normalizeDigits(String input) {
  var out = input;
  for (final MapEntry<String, String> entry in _digitMap.entries) {
    out = out.replaceAll(entry.key, entry.value);
  }
  return out.replaceAll('٫', '.').replaceAll('٬', ',');
}
