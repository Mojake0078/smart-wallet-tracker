/// توحيد «آخر 4» في مكان واحد.
///
/// آخر 4 مش لازم يكونوا أرقام: ممكن يبقوا حروف أو خليط (A4B2). والقيمة اللي
/// بتتكتب لازم تتحوّل لشكل واحد قبل المقارنة والتخزين، وإلا `a4b2` و`A4B2`
/// يبقوا حسابين مختلفين، و`٤٥١٢` ما يتطابقش مع `4512` اللي جاي من رسالة البنك.
library;

const Map<String, String> _arabicIndicDigits = <String, String>{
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

/// أرقام عربية/فارسية → لاتينية.
String toLatinDigits(String input) {
  String out = input;
  for (final MapEntry<String, String> entry in _arabicIndicDigits.entries) {
    out = out.replaceAll(entry.key, entry.value);
  }
  return out;
}

/// الشكل المخزَّن والمقارَن به لآخر 4: أرقام لاتينية، حروف لاتينية كبيرة،
/// ومسافات/شرط زيادة بتتشال. `a4b2` و`A4B2` و` ٤`… → نفس القيمة.
String normalizeLast4(String raw) {
  return toLatinDigits(raw).replaceAll(RegExp(r'\s+'), '').trim().toUpperCase();
}

/// هل القيمة صالحة كآخر 4 بعد التوحيد؟
bool isValidLast4(String raw) => normalizeLast4(raw).length == 4;
