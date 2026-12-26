/// أكتر من كتابة لنفس الحساب، والمطابقة بين الكتابة والرسالة.
///
/// الحساب الواحد بيوصل في رسايل البنك بأكتر من شكل: «6520» مرة، «x6520» مرة،
/// «xx20» مرة، و«20» لو الرسالة قصّرت. قبل كده الحساب كان بياخد قيمة واحدة،
/// فأي رسالة كتبته بشكل تاني كانت تفضل من غير ربط. الملف ده بيحوّل الشكل
/// المخزَّن والشكل اللي جاي من الرسالة لقيمة واحدة قابلة للمقارنة، وبيقول
/// القواعد اللي بتمنع كتابة قصيرة إنها تخبط حسابين.
library;

import 'bank_directory.dart';
import 'last4.dart';

/// أقصى عدد كتابات للحساب الواحد.
const int kMaxAccountTails = 5;

/// المثال الوحيد اللي بيظهر كـhint في خانة الكتابة. ديكور بس: مابيدخلش
/// الـcontroller، ومابيتحفظش — والعنوان فوق الخانة مابيحملش أمثلة، عشان
/// المثال مايتكررش في مكانين.
const String kAccountTailExample = '6520';

/// أقل عدد حروف ظاهرة في الكتابة. الحرف المقنّع (X أو * أو •) مش ظاهر.
///
/// «ظاهر» يعني رقم أو حرف لاتيني: آخر 4 مش لازم أرقام — «A4B2» حساب حقيقي،
/// والخانة نفسها بتقول كده في المثال.
///
/// واحد، لأن صاحب الحساب هو اللي بيوصف حسابه: لو البنك كتب «07» يبقى «07»
/// كتابة صحيحة. التصادم بين حسابين مش بيوقف الحفظ؛ بيتحل وقت الرسالة في
/// قايمة المراجعة، والمستخدم هو اللي بيختار.
const int kMinVisibleDigits = 1;

/// أطول كتابة: أربع خانات، نفس آخر 4 اللي التطبيق بيعرفه.
const int kMaxTailLength = 4;

/// أقل طول مقبول للكتابة: حرفين. «07» كتابة يقصدها صاحب الحساب.
const int kMinTailLength = 2;

/// توحيد الكتابة: أرقام لاتينية، حروف كبيرة، من غير مسافات أو شرط، وكل أشكال
/// القناع (x, X, *, •) بتبقى حرف X واحد. «x007» و«X007» و«*007» قيمة واحدة،
/// و«٦٥٢٠» و«6520» قيمة واحدة.
String normalizeAccountTail(String raw) {
  String out = toLatinDigits(raw).toUpperCase();
  out = out.replaceAll(RegExp(r'[\s\-–—_]'), '');
  out = out.replaceAll('*', 'X').replaceAll('•', 'X');
  return out;
}

bool _isDigitChar(String ch) =>
    ch.codeUnitAt(0) >= 0x30 && ch.codeUnitAt(0) <= 0x39;

/// حرف لاتيني ظاهر. X مستثنى لأنه القناع: «A4B2» حروف ظاهرة، «X675» مش.
bool _isLetterChar(String ch) =>
    !_isMaskChar(ch) && ch.codeUnitAt(0) >= 0x41 && ch.codeUnitAt(0) <= 0x5A;

bool _isMaskChar(String ch) => ch == 'X';

bool _isVisibleChar(String ch) => _isDigitChar(ch) || _isLetterChar(ch);

/// عدد الحروف الظاهرة في كتابة متوحّدة.
int visibleDigitCount(String normalized) =>
    normalized.split('').where(_isVisibleChar).length;

/// عيب في الكتابة، أو null لو مقبولة.
enum TailIssue {
  /// مفيش كتابة خالص.
  empty,

  /// أقل من ٣ خانات.
  tooShort,

  /// أطول من ٤ خانات.
  tooLong,

  /// حرف غير مسموح: أرقام وX بس.
  badChar,

  /// أقل من ٣ أرقام ظاهرة — القناع كله مش رقم.
  tooFewVisible,
}

/// بيفحص كتابة واحدة زي ما المستخدم كتبها.
TailIssue? tailIssue(String raw) {
  final String value = normalizeAccountTail(raw);
  if (value.isEmpty) return TailIssue.empty;
  for (final String ch in value.split('')) {
    if (!_isVisibleChar(ch) && !_isMaskChar(ch)) return TailIssue.badChar;
  }
  if (value.length > kMaxTailLength) return TailIssue.tooLong;
  if (value.length < kMinTailLength) return TailIssue.tooShort;
  if (visibleDigitCount(value) < kMinVisibleDigits)
    return TailIssue.tooFewVisible;
  return null;
}

/// نص العيب زي ما بيتعرض تحت الخانة.
String tailIssueMessage(TailIssue issue) {
  switch (issue) {
    case TailIssue.empty:
      return 'اكتب آخر أرقام الحساب';
    case TailIssue.tooShort:
      return 'أقل حاجة ٣ خانات';
    case TailIssue.tooLong:
      return 'أربع خانات بالكتير';
    case TailIssue.badChar:
      return 'أرقام وحروف إنجليزي بس، وX للخانة المقنّعة';
    case TailIssue.tooFewVisible:
      return 'لازم حرف ظاهر على الأقل';
  }
}

/// مفتاح رقم المحفظة: أرقام لاتينية، ومن غير كود الدولة والصفر اللي قبله.
/// «01012345678» و«+201012345678» و«00201012345678» كلهم «1012345678» —
/// الرسالة بتبعت الرقم بشكل والحساب بيتكتب بشكل تاني، والاتنين واحد.
String walletNumberKey(String raw) {
  final String digits = toLatinDigits(raw).replaceAll(RegExp(r'[^0-9]'), '');
  if (digits.length <= 10) return digits;
  return digits.substring(digits.length - 10);
}

/// هل المفتاح شكله رقم موبايل مصري؟ ١٠ أرقام تبدأ بـ1 وبعدها 0/1/2/5.
/// الفلتر ده بيمنع أرقام مرجعية طويلة في رسايل البنوك إنها تتقري كأرقام محافظ.
bool isEgyptianMobileKey(String key) =>
    RegExp(r'^1[0125][0-9]{8}$').hasMatch(key);

/// أرقام المحافظ اللي في نص الرسالة: كل سلسلة ١٠ أرقام أو أكتر، بمفتاحها.
/// آخر أربع أرقام مش هوية، فالمطابقة لمحفظة ليها رقم بتتم بالأرقام دي.
List<String> walletNumberKeysIn(String raw) => <String>[
  for (final Match match in RegExp(
    r'[0-9]{10,}',
  ).allMatches(toLatinDigits(raw)))
    walletNumberKey(match.group(0)!),
];

/// هل الكتابة [variant] بتطابق الذيل [tail] اللي جاي من رسالة؟
///
/// المقارنة من اليمين للشمال (آخر الخانات)، والحرف X في أي ناحية بيقف مكان
/// أي حرف في الناحية التانية. الشرطين اللي بيمنعوا الخلط:
///
/// 1. **كتابة من ٣ خانات ما بتطابقش ذيل كامل من ٤ أرقام.** لو الرسالة كتبت
///    الأربعة كاملين، عندنا معلومة كاملة، والرجوع لكتابة أقصر بيقلّل الدقة
///    بدل ما يزوّدها. يعني «520» مش هتاخد رسالة «6520».
/// 2. المقارنة لازم تكون على ٣ خانات على الأقل، ومفيش قناع في الناحيتين.
bool tailMatchesVariant(String variant, String tail) {
  final String v = normalizeAccountTail(variant);
  final String t = normalizeAccountTail(tail);
  if (v.length < kMinTailLength || t.length < kMinTailLength) return false;
  final bool tailIsFullNumber = t.length == kMaxTailLength && !t.contains('X');
  if (v.length < kMaxTailLength && tailIsFullNumber) return false;
  final int compared = v.length < t.length ? v.length : t.length;
  if (compared < kMinVisibleDigits) return false;
  for (int i = 1; i <= compared; i++) {
    final String a = v[v.length - i];
    final String b = t[t.length - i];
    if (a == b || a == 'X' || b == 'X') continue;
    return false;
  }
  return true;
}

/// هل الكتابتين ممكن يتطابقوا مع نفس الرسالة؟
///
/// دي أوسع من [tailMatchesVariant] عن قصد: هنا مش عندنا رسالة، عندنا احتمال.
/// «520» و«6520» ممكن يكونوا حسابين، ورسالة مكتوب فيها «X520» تنفع للاتنين —
/// فالحفظ بيوقف ويقول. المطابقة نفسها بتحل الحالة دي بقاعدة «الكتابة القصيرة
/// ما بتاخدش رقم كامل»، لكن الحفظ مالوش حق يقرر لوحده أي حساب المقصود.
bool tailsOverlap(String a, String b) {
  final String first = normalizeAccountTail(a);
  final String second = normalizeAccountTail(b);
  if (first.length < kMinTailLength || second.length < kMinTailLength) {
    return false;
  }
  final int compared = first.length < second.length
      ? first.length
      : second.length;
  if (compared < kMinTailLength) return false;
  for (int i = 1; i <= compared; i++) {
    final String x = first[first.length - i];
    final String y = second[second.length - i];
    if (x == y || x == 'X' || y == 'X') continue;
    return false;
  }
  return true;
}

/// كتابات متكررة داخل نفس الحساب، بعد التوحيد.
List<String> duplicateTails(List<String> variants) {
  final Set<String> seen = <String>{};
  final List<String> repeated = <String>[];
  for (final String raw in variants) {
    final String value = normalizeAccountTail(raw);
    if (value.isEmpty) continue;
    if (!seen.add(value) && !repeated.contains(value)) repeated.add(value);
  }
  return repeated;
}

/// كتابة المستخدم الجديدة بتخبط حساب تاني موجود.
class TailCollision {
  const TailCollision({
    required this.variant,
    required this.otherAccountId,
    required this.otherAccountLabel,
  });

  /// الكتابة الجديدة (متوحّدة).
  final String variant;

  /// الحساب التاني اللي بيتخبط معاها.
  final int otherAccountId;

  /// اسم الحساب التاني زي ما بيتعرض في الخانة.
  final String otherAccountLabel;
}

/// هل الاسمين بيشاوروا على نفس البنك؟ نفس قاعدة `_resolveSmsAccount`: رقم
/// السجل لو الاتنين على السجل، وإلا المقارنة الحرفية بالاسم المتوحّد.
bool _sameBank(String a, String b) {
  final BankEntry? first = bankEntryFor(a);
  final BankEntry? second = bankEntryFor(b);
  if (first != null && second != null) return first.number == second.number;
  final String left = a.trim().toLowerCase();
  final String right = b.trim().toLowerCase();
  return left.isNotEmpty && left == right;
}

/// اسم الحساب التاني زي ما بيتقال للمستخدم: كود البنك لو معروف، وإلا اسمه.
String _accountLabel(Map<String, Object?> account) {
  final String name = '${account['bank_name'] ?? ''}';
  final String mark = bankEntryFor(name)?.code ?? name;
  return '${account['last4'] ?? ''} ($mark)';
}

/// بيدوّر الكتابات اللي بتخبط حسابات تانية مفتوحة من نفس البنك.
///
/// الحسابات بتوصل كصفوف `accounts` زي ما هي من القاعدة (`id`, `bank_name`,
/// `last4`, `closed_at`). [bankIdentity] بيتحسب بالاسم زي ما هو مكتوب في
/// الخانة، والفلترة على نفس الاسم — نفس اللي `_resolveSmsAccount` بيعمله.
List<TailCollision> tailCollisions({
  required String bankName,
  required List<String> variants,
  required List<Map<String, Object?>> accounts,
  int? ignoreAccountId,
}) {
  final List<TailCollision> found = <TailCollision>[];
  for (final String raw in variants) {
    final String value = normalizeAccountTail(raw);
    if (value.isEmpty || tailIssue(value) != null) continue;
    for (final Map<String, Object?> account in accounts) {
      if (account['closed_at'] != null) continue;
      final Object? id = account['id'];
      if (ignoreAccountId != null && id == ignoreAccountId) continue;
      if (!_sameBank('${account['bank_name'] ?? ''}', bankName)) continue;
      final String other = normalizeAccountTail('${account['last4'] ?? ''}');
      if (other.isEmpty) continue;
      if (tailsOverlap(value, other)) {
        found.add(
          TailCollision(
            variant: value,
            otherAccountId: id is int ? id : -1,
            otherAccountLabel: _accountLabel(account),
          ),
        );
        break;
      }
    }
  }
  return found;
}
