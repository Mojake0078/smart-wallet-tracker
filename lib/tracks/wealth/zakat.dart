// الزكاة على أرقامه هو.
//
// القاعدة اللي الشاشة ماشية عليها: النصاب مربوط بسعر جرام **كتبه هو**، ومكتوب
// جنبه تاريخ كتابته. مفيش سعر افتراضي، ومفيش سعر بيتجاب من برّه — التطبيق
// محلي بالكامل. لو ما كتبش سعر، الزكاة بتقول «محتاجة سعر الجرام» بدل ما تحسب
// برقم من عندها.
//
// النصاب: 85 جرام من الذهب عيار 24 (اللي بيساويه 20 مثقال). النسبة 2.5٪.
library;

import 'wealth_models.dart';
import 'wealth_store.dart';

/// نصاب الذهب بالجرام (عيار 24).
const double kNisabGoldGrams = 85;

/// نسبة الزكاة.
const double kZakatPercent = 2.5;

/// سطر في وعاء الزكاة، بمفتاحه اللي بيتحفظ فيه اختيار المستخدم.
class ZakatLine {
  const ZakatLine({
    required this.key,
    required this.label,
    required this.amount,
    required this.included,
    required this.defaultIncluded,
    this.missingRate = false,
  });

  final String key;
  final String label;
  final double amount;
  final bool included;

  /// الافتراضي لنوع الأصل (بيتقال للمستخدم لو غيّره).
  final bool defaultIncluded;

  final bool missingRate;
}

class ZakatResult {
  const ZakatResult({
    required this.lines,
    required this.eligibleTotal,
    required this.nisab,
    required this.due,
    required this.rate,
    required this.missingRate,
  });

  final List<ZakatLine> lines;

  /// مجموع اللي اختاره يدخل الوعاء.
  final double eligibleTotal;

  /// النصاب بالجنيه = 85 جرام × سعر الجرام اللي كتبه. null لو مفيش سعر.
  final double? nisab;

  /// الزكاة المستحقة. صفر لو تحت النصاب أو مفيش سعر.
  final double due;

  final GoldRate? rate;

  /// فيه سعر جرام ناقص، فالحساب مش مكتمل.
  final bool missingRate;

  bool get aboveNisab => nisab != null && eligibleTotal >= nisab!;

  List<ZakatLine> get includedLines =>
      lines.where((ZakatLine line) => line.included).toList();

  List<ZakatLine> get excludedLines =>
      lines.where((ZakatLine line) => !line.included).toList();
}

/// بيحسب الوعاء والنصاب والمستحق.
///
/// [choices] اختيارات المستخدم المحفوظة: مفتاح السطر ← داخل ولا لأ. السطر
/// اللي مالوش اختيار محفوظ بياخد الافتراضي بتاع نوعه.
ZakatResult computeZakat({
  required WealthBreakdown breakdown,
  required Map<String, bool> choices,
  required GoldRate? rate,
  double nisabGrams = kNisabGoldGrams,
  double percent = kZakatPercent,
}) {
  final List<ZakatLine> lines = <ZakatLine>[];
  for (final WealthLine line in breakdown.assets) {
    final bool defaultIn = line.kind.zakatableByDefault;
    final bool included = choices[line.key] ?? defaultIn;
    lines.add(
      ZakatLine(
        key: line.key,
        label: line.label,
        amount: line.amount,
        included: included,
        defaultIncluded: defaultIn,
        missingRate: line.missingRate,
      ),
    );
  }

  final double eligible = lines
      .where((ZakatLine line) => line.included)
      .fold<double>(0, (double sum, ZakatLine line) => sum + line.amount);

  final double? nisab = rate == null ? null : rate.perGram24 * nisabGrams;
  final bool above = nisab != null && eligible >= nisab;
  final double due = above ? eligible * percent / 100 : 0;

  return ZakatResult(
    lines: lines,
    eligibleTotal: eligible,
    nisab: nisab,
    due: due,
    rate: rate,
    missingRate: rate == null,
  );
}
