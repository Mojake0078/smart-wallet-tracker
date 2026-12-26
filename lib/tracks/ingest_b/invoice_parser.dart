/// قراءة نص فاتورة: المبلغ الإجمالي، المتجر، والتاريخ.
///
/// المدخل هنا نص اتقرا من صورة (OCR)، والقراءة نفسها بتحصل في محرّك على
/// الجهاز ورا `invoice_image.dart`. الملف ده بيشتغل على النص بس، عشان
/// يتجرّب ويتقاس من غير كاميرا ومن غير جهاز.
library;

import 'arabic_match.dart';
import 'draft.dart';

/// الكلمات اللي بتعلّم السطر إنه الإجمالي.
///
/// الفاتورة المصرية بتكتبه عربي أو إنجليزي، وأحياناً الاتنين في نفس السطر.
const List<String> _totalLabels = <String>[
  'الاجمالي',
  'اجمالي',
  'الاجمالي المستحق',
  'المجموع',
  'الصافي',
  'المطلوب',
  'اجمالي الفاتورة',
  'total',
  'grand total',
  'amount due',
  'amount',
  'net',
];

/// الفاتورة اللي فيها أكتر من إجمالي مكتوب: بناخد الأخير (الفواتير بتطبع
/// الإجمالي النهائي آخر حاجة)، والثقة بتنزل تحت الحد فيروح للمراجعة.
IngestDraft parseInvoiceText(String ocrText, {DateTime? now}) {
  final DateTime moment = now ?? DateTime.now();
  final List<String> lines = <String>[
    for (final String line in ocrText.split('\n'))
      if (line.trim().isNotEmpty) line.trim(),
  ];
  final List<String> problems = <String>[];

  final List<double> labelled = _labelledTotals(lines);
  final List<double> candidates = labelled.isNotEmpty
      ? labelled
      : <double>[for (final String line in lines) ...moneyNumbersIn(line)];

  double? amount;
  var ambiguous = false;
  var unlabelled = false;
  if (candidates.isEmpty) {
    problems.add('مفيش رقم يتقرا في الفاتورة');
  } else if (labelled.isNotEmpty) {
    amount = labelled.last;
    ambiguous = labelled.toSet().length > 1;
  } else {
    // مفيش سطر إجمالي: بناخد أكبر رقم، وده تخمين بيتعلّم في الثقة مش حقيقة.
    unlabelled = true;
    final List<double> sorted = <double>[...candidates]..sort();
    amount = sorted.last;
    if (sorted.toSet().length > 1) ambiguous = true;
  }

  final String? title = _merchantIn(lines);
  if (title == null) problems.add('مش عارف اسم المتجر من الفاتورة');

  final String? categoryId = categoryIdFromText(ocrText);
  final DateTime? date = dateFromText(ocrText, now: moment);

  var confidence = 0.0;
  if (amount != null) confidence += 0.55;
  if (title != null) confidence += 0.25;
  if (categoryId != null) confidence += 0.10;
  if (date != null) confidence += 0.10;
  if (unlabelled) confidence -= 0.15;
  if (ambiguous) confidence -= 0.25;
  if (confidence < 0) confidence = 0;

  return IngestDraft(
    source: IngestSource.invoice,
    rawText: ocrText,
    amount: amount,
    title: title,
    categoryId: categoryId,
    date: date ?? DateTime(moment.year, moment.month, moment.day),
    type: 'debit',
    confidence: confidence,
    problems: problems,
  );
}

/// الأرقام اللي على سطر فيه كلمة إجمالي، أو على السطر اللي بعده لو السطر
/// نفسه فيه الكلمة بس.
List<double> _labelledTotals(List<String> lines) {
  final List<double> found = <double>[];
  for (int i = 0; i < lines.length; i++) {
    final String line = lines[i];
    if (!_isTotalLine(line)) continue;
    final List<double> onLine = moneyNumbersIn(line);
    if (onLine.isNotEmpty) {
      found.addAll(onLine);
      continue;
    }
    if (i + 1 < lines.length) {
      final List<double> next = moneyNumbersIn(lines[i + 1]);
      if (next.isNotEmpty) found.addAll(next);
    }
  }
  return found;
}

bool _isTotalLine(String line) {
  for (final String label in _totalLabels) {
    if (containsPhrase(line, label)) return true;
  }
  return false;
}

/// اسم المتجر: أول سطر فيه حروف ومفيهوش كلمة إجمالي ولا تاريخ.
///
/// ده اللي الفاتورة بتحطه في أولها، وهو أقرب حاجة لاسم المحل من غير قاموس
/// أسماء محلات.
String? _merchantIn(List<String> lines) {
  for (final String line in lines) {
    if (_isTotalLine(line)) continue;
    if (RegExp(r'^\d').hasMatch(line)) continue;
    final List<String> words = tokensOf(line);
    if (words.isEmpty) continue;
    final bool hasLetters = words.any(
      (String word) => RegExp(r'[a-z\u0621-\u064a]').hasMatch(word),
    );
    if (!hasLetters) continue;
    final String title = line.replaceAll(RegExp(r'\s+'), ' ').trim();
    if (title.length > 60) return title.substring(0, 60);
    return title;
  }
  return null;
}
