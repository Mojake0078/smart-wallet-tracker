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

/// اللاحقة اللي بيتكتب بيها الجنيه في كل شاشة.
const String kMoneyUnitSuffix = ' ج.م';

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
    return _formatMoneyParts(
      whole,
      '',
      value < 0,
      withCurrency,
      showPlus,
      isZero: value == 0,
    );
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
  final String whole =
      '${absolute ~/ 100 + (!decimals && absolute % 100 >= 50 ? 1 : 0)}';
  final String cents = (absolute % 100).toString().padLeft(2, '0');
  return _formatMoneyParts(
    whole,
    decimals ? '.$cents' : '',
    value < 0,
    withCurrency,
    showPlus,
    isZero: value == 0,
  );
}

String _formatMoneyParts(
  String whole,
  String fraction,
  bool negative,
  bool withCurrency,
  bool showPlus, {
  required bool isZero,
}) {
  final StringBuffer grouped = StringBuffer();
  for (int i = 0; i < whole.length; i++) {
    if (i > 0 && (whole.length - i) % 3 == 0) {
      grouped.write(',');
    }
    grouped.write(whole[i]);
  }
  final String number = '$grouped$fraction';
  // الصفر مالوش إشارة: «+0.00» و«−0.00» مالهمش معنى في كشف حساب.
  if (isZero) return withCurrency ? '$number ج.م' : number;
  // U+2212 (minus sign) مش hyphen: أوضح، وبيصطف مع + في نفس العمود.
  final String sign = negative ? '\u2212' : (showPlus ? '+' : '');
  if (sign.isEmpty) return withCurrency ? '$number ج.م' : number;
  // عزل LTR (LRI…PDI) حوالين المبلغ: الإشارة حرف محايد، فجوه فقرة RTL بتنزل
  // يمين الرقم وتتقري «4,851-» بدل «−4,851». العزل بيخلّي الرقم هو اللي
  // بيحدد مكان الإشارة.
  final String body = '\u2066$sign$number\u2069';
  return withCurrency ? '$body ج.م' : body;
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
    this.smallUnit = false,
  });

  final String data;
  final TextStyle? style;
  final TextDirection? textDirection;
  final TextAlign? textAlign;
  final int? maxLines;
  final TextOverflow? overflow;

  /// «ج.م» بحجم أصغر وشفافية، زي الأقساط: ٥٥٪ من حجم الرقم و٠٫٧٥ شفافية.
  /// الأرقام نفسها ما بتتغيّرش — الوحدة بس هي اللي بتتصغّر.
  final bool smallUnit;

  @override
  Widget build(BuildContext context) {
    final TextStyle base = moneyStyle(style);
    final int cut = smallUnit ? data.lastIndexOf(kMoneyUnitSuffix) : -1;
    if (cut < 0) {
      return Text(
        data,
        style: base,
        textDirection: textDirection,
        textAlign: textAlign,
        maxLines: maxLines,
        overflow: overflow,
      );
    }
    final double size = base.fontSize ?? 14;
    return Text.rich(
      TextSpan(
        children: <InlineSpan>[
          TextSpan(text: data.substring(0, cut)),
          TextSpan(
            text: data.substring(cut),
            style: TextStyle(
              fontSize: size * 0.55,
              fontWeight: FontWeight.w600,
              color: (base.color ?? const Color(0xFF000000)).withValues(
                alpha: 0.75,
              ),
            ),
          ),
        ],
      ),
      style: base,
      textDirection: textDirection,
      textAlign: textAlign,
      maxLines: maxLines,
      overflow: overflow,
    );
  }
}
