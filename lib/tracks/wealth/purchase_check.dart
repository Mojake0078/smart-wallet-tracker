// فحص فاتورة الصاغة اللي المستخدم كتبها بإيده.
//
// التطبيق مابيقراش الفاتورة: الصورة بتتحفظ مع العملية، والأرقام هو اللي
// بيكتبها. اللي بيعمله البرنامج هنا إنه يفحص الأرقام على سعر الجرام اللي هو
// كتبه، ولو الحساب مش مطابق يقول بالظبط إيه اللي مش مطابق — ويسيبه هو اللي
// يقرر. مفيش تصحيح صامت، ومفيش رقم بيتغيّر من غير ما هو يشوفه.
library;

import 'dart:math' as math;

import 'wealth_store.dart';

/// العيارات اللي السوق المصري بيبيعها.
const List<int> kPurchaseKarats = <int>[24, 22, 21, 18, 14];

/// نتيجة الفحص: قايمة مشاكل بالعربي (فاضية يعني الحساب مطابق)، والأرقام
/// اللي الفحص بنى عليها كلامه عشان الشاشة تعرضها.
class PurchaseCheck {
  const PurchaseCheck({
    required this.issues,
    required this.goldValue,
    required this.expectedTotal,
    required this.rateUsed,
  });

  final List<String> issues;

  /// قيمة الذهب بسعر المستخدم (وزن × سعر جرام العيار).
  final double? goldValue;

  /// قيمة الذهب + المصنعية = اللي المفروض يكون في الفاتورة.
  final double? expectedTotal;

  /// السعر اللي الفحص اتحسب بيه، أو null لو مفيش سعر مكتوب.
  final GoldRate? rateUsed;

  bool get ok => issues.isEmpty;
}

String _money(double value) {
  final String fixed = value.abs().toStringAsFixed(2);
  final List<String> parts = fixed.split('.');
  final String whole = parts[0];
  final StringBuffer grouped = StringBuffer();
  for (int i = 0; i < whole.length; i++) {
    if (i > 0 && (whole.length - i) % 3 == 0) grouped.write(',');
    grouped.write(whole[i]);
  }
  return '${value < 0 ? '-' : ''}$grouped.${parts[1]}';
}

/// بيفحص أرقام الفاتورة.
///
/// [amount] المبلغ اللي على الفاتورة، و[grams] الوزن، و[karat] العيار،
/// و[makingCharge] المصنعية لو كتبها، و[rate] سعر الجرام اللي المستخدم كتبه.
PurchaseCheck checkPurchase({
  required double amount,
  required double grams,
  required int karat,
  double? makingCharge,
  required GoldRate? rate,
}) {
  final List<String> issues = <String>[];
  if (grams <= 0) {
    issues.add('الوزن لازم يكون أكبر من صفر.');
  }
  if (amount <= 0) {
    issues.add('المبلغ لازم يكون أكبر من صفر.');
  }
  if (!kPurchaseKarats.contains(karat)) {
    issues.add('العيار لازم يكون واحد من 24 أو 22 أو 21 أو 18 أو 14.');
  }
  if (rate == null || grams <= 0 || amount <= 0) {
    return PurchaseCheck(
      issues: issues,
      goldValue: null,
      expectedTotal: null,
      rateUsed: rate,
    );
  }

  final double perGram = rate.perGram(karat);
  final double goldValue = grams * perGram;
  final double expected = goldValue + (makingCharge ?? 0);
  final double difference = amount - expected;
  final double tolerance = math.max(1, amount * 0.01);

  if (difference.abs() > tolerance) {
    if (makingCharge == null && difference > 0) {
      issues.add(
        'المبلغ أعلى من قيمة الذهب بسعرك بـ ${_money(difference)} ج.م. '
        'غالبًا فيه مصنعية مش مكتوبة — اكتبها في خانة المصنعية لو تحب '
        'الحساب يطابق.',
      );
    } else {
      final String breakdown = makingCharge == null
          ? '${_money(grams)} جرام × ${_money(perGram)} = ${_money(goldValue)}'
          : '${_money(grams)} جرام × ${_money(perGram)} = ${_money(goldValue)}'
                ' + مصنعية ${_money(makingCharge)} = ${_money(expected)}';
      issues.add(
        'الحساب مش مطابق: $breakdown، '
        'واللي مكتوب ${_money(amount)} ج.م. '
        'راجع الوزن أو العيار أو المبلغ.',
      );
    }
  }

  return PurchaseCheck(
    issues: issues,
    goldValue: goldValue,
    expectedTotal: expected,
    rateUsed: rate,
  );
}
