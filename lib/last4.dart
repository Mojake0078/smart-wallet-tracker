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

/// قناع رقم الحساب: X أو * أو • بتتكرر، أو واحدة في أول الكلمة وراها رقم،
/// أو ثلاث نقط أو أكتر.
///
/// النقط اتحدّت بثلاثة مش اتنين عن قصد: نقطتين في نص عادي («..») مش قناع،
/// ولو حسبناها قناع كنا هنضيّع آخر أربعة حقيقي في رسالة سليمة.
///
/// والقناع الواحد («x007») مقبول لما يكون في أول الكلمة وراه رقم على طول:
/// البنوك بتكتب الحساب كده، ومن غير الحالة دي الرسالة دي مالهاش آخر أربعة
/// خالص. الشرط (مش جوّه كلمة ولا قبل حرف) عشان «tax» و«extra» ما يبقوش قناع.
final RegExp _maskRun = RegExp(
  r'(?:[Xx*•]{2,}|(?<![A-Za-z0-9])[Xx*•](?=\d)|\.{3,})',
);

/// هل في النص قناع؟ لو فيه، الأرقام اللي بعد القناع هي اللي بتحكم، مش أي أرقام
/// تانية في الرسالة.
bool hasMaskedTail(String text) => _maskRun.hasMatch(text);

/// آخر 4 من نص فيه قناع: الأرقام اللي بعد **آخر** قناع، وأربعة بالظبط.
///
/// «1234XXXXXXX3091» → 3091: الرقم المهم هو اللي بعد القناع، مش أول أربعة أرقام
/// في الرسالة. و«101XX58XXX01» → null: آخر قناع وراه رقمين مش أربعة، فالإجابة
/// الصح إننا ما نعرفش الرقم، مش إننا نخمّن. ونفس الحكم لو ورا القناع أربعة
/// أرقام وبعدهم رقم خامس: ده مش آخر أربعة.
///
/// المسافة والشرطة بين القناع والأرقام مقبولين، لأن البنوك بتكتب «XXX-4456».
String? maskedTailLast4(String text) {
  final List<RegExpMatch> runs = _maskRun.allMatches(text).toList();
  if (runs.isEmpty) return null;
  // من الآخر للأول: القناع اللي وراه أرقام هو المقصود. قناع زيادة في آخر
  // الرسالة («... 4456 x») ما بيلغيش الرقم اللي قبله.
  for (final RegExpMatch run in runs.reversed) {
    final String after = text.substring(run.end);
    final RegExpMatch? tail = RegExp(r'^\s*[-–—]?\s*(\d{3,4})(?!\d)')
        .firstMatch(after);
    if (tail == null) continue;
    final String digits = tail.group(1)!;
    // تلات أرقام ورا القناع معناها إن أول خانة من الأربع نفسها مقنّعة:
    // «XXX675» آخر أربع خانات فيها هي «X675». الخانة المقنّعة بتفضل ظاهرة
    // في العرض، والمطابقة بتستخدم الأرقام الظاهرة بس.
    return digits.length == 4 ? digits : 'X$digits';
  }
  return null;
}

/// آخر أربع خانات من اللي المستخدم كتبه.
///
/// الخانة بتسأل عن آخر أرقام الحساب، فالجواب آخر أربعة من اللي اتكتب، مش أول
/// أربعة. «01012345678» → «5678». ولو المكتوب أربع خانات أو أقل بيرجع زي ما
/// هو بعد التوحيد، فـ«A4B2» و«X675» و«6520» ما بيتغيروش.
String trailingLast4(String raw) {
  final String value = normalizeLast4(raw);
  return value.length <= 4 ? value : value.substring(value.length - 4);
}

/// أرقام لاتينية بس. بتستخدمها إصلاحات الأرقام اللي بتتقارن كأرقام تليفون،
/// مش كذيل حساب.
String digitsOnly(String raw) =>
    toLatinDigits(raw).replaceAll(RegExp(r'[^0-9]'), '');

/// رقم محفظة موحّد للمقارنة.
///
/// أرقام لاتينية بس، من غير مسافات ولا شرط ولا أقواس، ومن غير كود الدولة
/// («+20» أو «0020» أو «20») ومن غير الصفر اللي قدام الرقم. يعني
/// «01012345678» و«+20 101 234 5678» و«00201012345678» و«٠١٠١٢٣٤٥٦٧٨»
/// كلهم «1012345678».
String normalizeWalletNumber(String raw) {
  String digits = digitsOnly(raw);
  if (digits.startsWith('00')) digits = digits.substring(2);
  if (digits.startsWith('20') && digits.length > 10) {
    digits = digits.substring(2);
  }
  if (digits.startsWith('0') && digits.length > 10) {
    digits = digits.substring(1);
  }
  return digits;
}
