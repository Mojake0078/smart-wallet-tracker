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
final RegExp _maskRun =
    RegExp(r'(?:[Xx*•]{2,}|(?<![A-Za-z0-9])[Xx*•](?=\d)|\.{3,})');

/// هل في النص قناع؟ لو فيه، الرقم المقنّع هو اللي بيحكم، مش أي أرقام تانية في
/// الرسالة.
bool hasMaskedTail(String text) => _maskRun.hasMatch(text);

/// آخر أربع خانات من الرقم المقنّع نفسه.
///
/// الرقم المقنّع هو اللي حوالين **آخر** قناع: الأرقام الملزوقة قبله، والقناع،
/// والأرقام اللي بعده (مسافة أو شرطة واحدة بينهم مقبولة، لأن البنوك بتكتب
/// «XXX-4456»). والذيل هو آخر أربع حروف من الرقم ده زي ما هو، والقناع بيتكتب
/// X: الخانة المقنّعة بتفضل ظاهرة بدل ما نخمّن رقمها.
///
/// «1234XXXXXXX3091» → 3091، و«XXX005» → X005، و«878XXX86XXX07» → XX07:
/// رقم الحساب آخره رقمين ظاهرين والقناع قبلهم، وده بالظبط اللي صاحب الحساب
/// بيكتبه في خانة آخر الأرقام. قبل كده كان الذيل بيرجع null لما اللي بعد
/// القناع أقل من تلات أرقام، فالرسالة كانت بتتسجل من غير حساب.
///
/// ولو اللي بعد القناع خمس أرقام أو أكتر، ده رقم تاني مش آخر أربعة:
/// «XXX 12345» مالهاش آخر أربع معروف، والجواب null مش تخمين.
String? maskedTailLast4(String text) {
  final List<RegExpMatch> runs = _maskRun.allMatches(text).toList();
  if (runs.isEmpty) return null;
  // من الآخر للأول: القناع اللي وراه أرقام هو المقصود. قناع زيادة في آخر
  // الرسالة («... 4456 x») ما بيلغيش الرقم اللي قبله.
  for (final RegExpMatch run in runs.reversed) {
    // الأرقام الملزوقة قبل القناع.
    int start = run.start;
    while (start > 0 && _isAsciiDigit(text.codeUnitAt(start - 1))) {
      start--;
    }
    // اللي بعد القناع: مسافات أو شرطة اختيارية، وبعدها أرقام.
    int end = run.end;
    while (end < text.length && _isTailSeparator(text[end])) {
      end++;
    }
    final int digitsStart = end;
    while (end < text.length && _isAsciiDigit(text.codeUnitAt(end))) {
      end++;
    }
    final int digitCount = end - digitsStart;
    if (digitCount == 0 || digitCount > 4) continue;
    final String number = text
        .substring(start, end)
        .replaceAll(RegExp(r'[\s\-–—]'), '')
        .replaceAll(RegExp(r'\.{3,}'), '')
        .replaceAll(RegExp(r'[x*•]'), 'X');
    if (number.length < 3) continue;
    if (!RegExp(r'\d').hasMatch(number)) continue;
    return number.length <= 4 ? number : number.substring(number.length - 4);
  }
  return null;
}

bool _isAsciiDigit(int codeUnit) => codeUnit >= 0x30 && codeUnit <= 0x39;

bool _isTailSeparator(String ch) =>
    ch == ' ' || ch == '-' || ch == '–' || ch == '—';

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
