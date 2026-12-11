/// تنسيق موحّد لكل مبلغ في التطبيق.
///
/// أرقام لاتينية، فاصلة كل ثلاث خانات، وخانتين عشريتين. كل شاشة بتعرض فلوس
/// (الرصيد، شرائح الإضافة والخصم، كارت البطاقة، بطاقة المعاملة، المقارنة
/// الشهرية، تقرير الاختبار) لازم تعدي من هنا، عشان الشكل ما يختلفش من مكان
/// لمكان لو حد عدّل واحد منهم بس.
library;

/// بترجّع المبلغ منسّق: `44209` → `44,209.00`، و`2000000` → `2,000,000.00`.
///
/// [withCurrency] بيضيف «ج.م» في الآخر، و[decimals] لو false بيقرّب لعدد صحيح
/// (زي شرائح الإضافة والخصم والمقارنة الشهرية)، و[showPlus] بيحط + قدام
/// الأرقام الموجبة.
String formatMoney(
  num value, {
  bool withCurrency = true,
  bool decimals = true,
  bool showPlus = false,
}) {
  final double v = value.toDouble();
  final String fixed = v.abs().toStringAsFixed(decimals ? 2 : 0);
  final List<String> parts = fixed.split('.');
  final String whole = parts[0];
  final StringBuffer grouped = StringBuffer();
  for (int i = 0; i < whole.length; i++) {
    if (i > 0 && (whole.length - i) % 3 == 0) {
      grouped.write(',');
    }
    grouped.write(whole[i]);
  }
  final String sign = v < 0 ? '-' : (showPlus ? '+' : '');
  final String number =
      parts.length > 1 ? '$grouped.${parts[1]}' : grouped.toString();
  return withCurrency ? '$sign$number ج.م' : '$sign$number';
}
