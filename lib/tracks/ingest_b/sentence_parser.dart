/// قراءة جملة عربية واحدة زي «صرفت ٥٠ على القهوة».
///
/// المحلّل ده مش نموذج لغوي ومش بيحتاج إنترنت: قواعد ثابتة على الكلام المصري
/// اللي المستخدم بيقوله فعلاً. اللي مش مفهوم بيرجع ناقص (مبلغ فاضي، متجر
/// فاضي) وبيتبعت للمراجعة، مش بيتخمّن.
library;

import '../../categories.dart';
import 'arabic_match.dart';
import 'draft.dart';

/// أفعال المصروف. مكتوبة بعد التوحيد (أ→ا، ة→ه).
const List<String> _spendVerbs = <String>[
  'صرفت',
  'صرفنا',
  'صرف',
  'دفعت',
  'دفعنا',
  'دفع',
  'اشتريت',
  'اشتري',
  'شريت',
  'سددت',
  'حولت',
  'حولنا',
  'كلفني',
  'خدت',
  'اخدت',
  'طلعت',
];

/// أفعال الدخل.
const List<String> _incomeVerbs = <String>[
  'قبضت',
  'استلمت',
  'وصلني',
  'جالي',
  'جاتلي',
  'دخل',
  'اودعت',
  'ايدعت',
  'حولولي',
  'رجعولي',
  'استرددت',
  'كسبت',
  'ربحت',
  'اخدت راتب',
  'نزل',
];

/// كلمات بتوقف اسم المتجر: اللي بعدها مش جزء من الاسم.
const List<String> _stopWords = <String>[
  'امبارح',
  'النهارده',
  'دلوقتي',
  'اليوم',
  'يوم',
  'تاريخ',
  'بكذا',
  'كمان',
  'و',
  'ثم',
  'عشان',
  'علشان',
  'من',
  'في',
  'علي',
  'على',
  'بس',
];

/// رقم في نص: آلاف وعشرية، زي `1,240.50` و`٥٠`.
const String _number = r'\d+(?:[.,]\d{3})*(?:[.,]\d{1,2})?';

/// كلمات العملة اللي بتخلّي الرقم مبلغ من غير شك.
const String _currency = r'(?:جنيهات|جنيه|جم|ج\.م|egp|le|pounds?)';

/// بيقرا جملة واحدة ويرجّع مسودة، وكل حقل ما قالتهوش الجملة بيفضل فاضي.
///
/// [source] هو مصدر الكلام: مكتوب ولا متسمّع. النص بيتحلل بنفس القواعد في
/// الحالتين، والمصدر بيتحفظ عشان قايمة المراجعة تقول المدخل جه منين.
IngestDraft parseExpenseSentence(
  String raw, {
  DateTime? now,
  IngestSource source = IngestSource.sentence,
}) {
  final DateTime moment = now ?? DateTime.now();
  final String text = normalizeForMatch(raw);
  final List<String> problems = <String>[];

  final bool income = _hasAny(text, _incomeVerbs);
  final String type = income ? 'credit' : 'debit';
  final List<String> verbs = income ? _incomeVerbs : _spendVerbs;

  final double? amount = _amountIn(text, verbs);
  if (amount == null) {
    problems.add('المبلغ مش واضح في الجملة');
  }

  final String? title = _titleIn(displayText(raw));
  if (title == null) {
    problems.add('مش عارف المتجر من الجملة');
  }

  final String? categoryId = categoryIdFromText(text);
  final DateTime? date = dateFromText(text, now: moment);

  var confidence = 0.0;
  if (amount != null) confidence += 0.55;
  if (title != null) confidence += 0.25;
  if (categoryId != null) confidence += 0.10;
  if (date != null) confidence += 0.10;

  return IngestDraft(
    source: source,
    rawText: raw,
    amount: amount,
    title: title,
    categoryId: categoryId,
    date: date ?? DateTime(moment.year, moment.month, moment.day),
    type: type,
    confidence: confidence,
    problems: problems,
  );
}

bool _hasAny(String text, List<String> words) {
  for (final String word in words) {
    if (containsPhrase(text, word)) return true;
  }
  return false;
}

/// المبلغ: الرقم اللي ملزوق بعملة أو بفعل صرف، مش أي رقم في الجملة.
double? _amountIn(String text, List<String> verbs) {
  final List<RegExp> patterns = <RegExp>[
    // «50 جنيه»، «1,240.50 ج.م»
    RegExp('($_number)\\s*$_currency'),
    // «جنيه 50»
    RegExp('$_currency\\s*($_number)'),
    // «صرفت 50»، «دفعت مبلغ 200»
    RegExp('(?:${verbs.join('|')})\\s*(?:مبلغ|بمبلغ|بقيمة)?\\s*($_number)'),
    // «بمبلغ 75»
    RegExp('(?:بمبلغ|مبلغ|بقيمة)\\s*($_number)'),
  ];
  for (final RegExp pattern in patterns) {
    final RegExpMatch? match = pattern.firstMatch(text);
    if (match == null) continue;
    final double? value = parseMoneyToken(match.group(1)!);
    if (value != null) return value;
  }
  // رقم لوحده في جملة فيها فعل صرف: «صرفت 50 قهوة». شرط الفعل مقصود — من
  // غيره أي رقم في الجملة (عدد، رقم أتوبيس) كان هيبقى مبلغ.
  if (_hasAny(text, verbs)) {
    final List<double> numbers = moneyNumbersIn(text);
    if (numbers.length == 1) return numbers.first;
  }
  return null;
}

/// اسم المتجر: اللي بعد حرف جر، أو اسم التصنيف لو الجملة ما قالتش مكان.
///
/// الاسم بيتاخد من النص اللي زي ما المستخدم كتبه (أو اللي التعرف سمعه) مش من
/// النسخة الموحّدة، عشان «القهوة» تتحفظ «القهوة».
String? _titleIn(String display) {
  final RegExpMatch? match = RegExp(r'(?:^|\s)(?:على|علي|فى|في|عند)\s+(.+)$')
      .firstMatch(display);
  if (match != null) {
    final List<String> kept = <String>[];
    for (final String rawWord in match.group(1)!.split(RegExp(r'\s+'))) {
      final String word = rawWord
          .replaceAll(RegExp(r'[.،,؛!?؟:]+$'), '')
          .trim();
      if (word.isEmpty) continue;
      final String normalized = normalizeForMatch(word);
      if (normalized.isEmpty) continue;
      final String bare = normalized.startsWith('ال') && normalized.length > 3
          ? normalized.substring(2)
          : normalized;
      if (_stopWords.contains(normalized) || _stopWords.contains(bare)) break;
      if (RegExp(r'^\d').hasMatch(normalized)) break;
      kept.add(word);
      if (kept.length == 5) break;
    }
    if (kept.isNotEmpty) return kept.join(' ');
  }
  final String? categoryId = categoryIdFromText(display);
  if (categoryId != null) {
    for (final AppCategory category in kAllCategories) {
      if (category.id == categoryId) return category.nameAr;
    }
  }
  return null;
}
