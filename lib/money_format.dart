/// تنسيق موحّد لكل مبلغ في التطبيق.
///
/// أرقام لاتينية، فاصلة كل ثلاث خانات، وخانتين عشريتين. كل شاشة بتعرض فلوس
/// (الرصيد، شرائح الإضافة والخصم، كارت البطاقة، بطاقة المعاملة، المقارنة
/// الشهرية، تقرير الاختبار) لازم تعدي من هنا، عشان الشكل ما يختلفش من مكان
/// لمكان لو حد عدّل واحد منهم بس.
library;

import 'package:flutter/widgets.dart';

import 'app_theme.dart';
import 'piastres.dart';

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
  // Keep whole-pound formatting single-round for forecasts which can carry
  // fractions of a piastre (e.g. 25.495 is still 25 when displaying no cents).
  if (!decimals) {
    final String whole = value.toDouble().abs().toStringAsFixed(0);
    return _formatMoneyParts(whole, '', value < 0, withCurrency, showPlus);
  }
  return formatPiastres(
    piastresFromPounds(value),
    withCurrency: withCurrency,
    decimals: decimals,
    showPlus: showPlus,
  );
}

/// Formats the stored integer directly, without converting to a double.
String formatPiastres(
  int value, {
  bool withCurrency = true,
  bool decimals = true,
  bool showPlus = false,
}) {
  final int absolute = value.abs();
  final String whole = '${absolute ~/ 100 + (!decimals && absolute % 100 >= 50 ? 1 : 0)}';
  final String cents = (absolute % 100).toString().padLeft(2, '0');
  return _formatMoneyParts(whole, decimals ? '.$cents' : '',
      value < 0, withCurrency, showPlus);
}

String _formatMoneyParts(String whole, String fraction, bool negative,
    bool withCurrency, bool showPlus) {
  final StringBuffer grouped = StringBuffer();
  for (int i = 0; i < whole.length; i++) {
    if (i > 0 && (whole.length - i) % 3 == 0) {
      grouped.write(',');
    }
    grouped.write(whole[i]);
  }
  final String sign = negative ? '-' : (showPlus ? '+' : '');
  final String number = '$grouped$fraction';
  return withCurrency ? '$sign$number ج.م' : '$sign$number';
}

/// خط المبالغ: خط التطبيق (IBM Plex Sans Arabic)، بنفس الوزن اللي الطلب بيحدده.
const String kMoneyFontFamily = AppTheme.fontFamily;

/// كل رقم بياخد نفس العرض، فالمبلغ ما بيتزحلقش لما رقم يتغيّر.
///
/// من غيرها `1,111.00` أضيق من `9,999.00`، فالعمود بيرقص مع كل تحديث.
const List<FontFeature> kMoneyFontFeatures = <FontFeature>[
  FontFeature.tabularFigures(),
];

/// النمط اللي بيتحط على أي مبلغ: بياخد [base] زي ما هو، وبيضيف عليه الخط
/// والأرقام الثابتة. مفيش مكان بيكتب الاتنين بإيده، فمفيش مكان هينسى واحد منهم.
TextStyle moneyStyle([TextStyle? base]) => (base ?? const TextStyle()).copyWith(
      fontFamily: kMoneyFontFamily,
      fontFeatures: kMoneyFontFeatures,
    );

/// زي `Text` بالظبط، بس بيعدّي النمط على [moneyStyle] الأول.
class MoneyText extends StatelessWidget {
  const MoneyText(
    this.data, {
    super.key,
    this.style,
    this.textDirection,
    this.textAlign,
    this.maxLines,
    this.overflow,
  });

  final String data;
  final TextStyle? style;
  final TextDirection? textDirection;
  final TextAlign? textAlign;
  final int? maxLines;
  final TextOverflow? overflow;

  @override
  Widget build(BuildContext context) => Text(
        data,
        style: moneyStyle(style),
        textDirection: textDirection,
        textAlign: textAlign,
        maxLines: maxLines,
        overflow: overflow,
      );
}
