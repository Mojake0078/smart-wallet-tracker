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
/// علامة السالب المطبعية (U+2212)، مش الشَرطة العادية: الشَرطة بتتقري كنص
/// وبتاخد عرض مختلف، والقاعدة بتقول U+2212.
const String kMinusSign = '\u2212';

/// **قاعدة العلامة: مكان واحد في التطبيق — العلامة قبل الرقم، والرقم بيتقرأ
/// من الشمال لليمين.**
///
/// السطر العربي بيلف حوالين الأرقام: + و− من غير اتجاه بيتاخدوا اتجاه السطر،
/// فـ«−5,680.50» في سطر عربي بيطلع «5,680.50−» — شَرطة في آخر الرقم بتتقري
/// كنطاق أو كغلطة. عشان كده أي نص فيه علامة بيتعرض LTR: [MoneyText] بيحوّل
/// نفسه LTR لما النص يبدأ بعلامة، وكل مكان بيكتب علامة بإيده (بطاقة المعاملة،
/// صف اليوم، خانات الملخص) بيبعت `textDirection: TextDirection.ltr`.
///
/// والسطر اللي فيه كلمة بتقول الاتجاه («خصم»، «إضافة»، «دخل») مابياخدش علامة
/// خالص: الكلمة بتقولها، والعلامة جنبها بتتقري زيادة أو غلط. العلامة بتفضل
/// للمبلغ لوحده، اللي مفيش حاجة جنبه تقول هو داخل ولا خارج.

String formatMoney(
  num value, {
  bool withCurrency = true,
  bool decimals = true,
  bool showPlus = false,
}) {
  // الأعداد الصحيحة بتتقري من مرة واحدة: 25.495 لسه 25 من غير كسور.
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

/// نفس التنسيق لكن من القروش المخزّنة، من غير تحويل لـdouble.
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
  return _formatMoneyParts(whole, decimals ? '.$cents' : '', value < 0,
      withCurrency, showPlus);
}

/// القلب المشترك: تجميع الخانات، العلامة في مكانها، والعزل حوالين الرقم.
String _formatMoneyParts(String whole, String fraction, bool negative,
    bool withCurrency, bool showPlus) {
  final StringBuffer grouped = StringBuffer();
  for (int i = 0; i < whole.length; i++) {
    if (i > 0 && (whole.length - i) % 3 == 0) {
      grouped.write(',');
    }
    grouped.write(whole[i]);
  }
  final String number = '$grouped$fraction';
  // الصفر مابيتعلامش بعلامة: «+0 ج.م» و«-0 ج.م» بيقروا كأن فيه حركة وهي
  // مفيش.
  final bool zero = RegExp(r'^0(\.0+)?$').hasMatch(number);
  final String sign = negative ? kMinusSign : (showPlus && !zero ? '+' : '');
  // العزل (U+2066/U+2069) حوالين العلامة والرقم مش في 1.14.0: الشاشات لسه
  // بتحط العلامة بنفسها في نصها، فالعزل هنا كان هيتطبق على نص والمكان اللي
  // بيعرضه مش متعزل — نص الحل. العزل وترحيل مواضع النداء بيوصلوا مع بعض في
  // جولة الصقل، مش هنا.
  return withCurrency ? '$sign$number ج.م' : '$sign$number';
}

/// النسبة المئوية بنفس قواعد الأرقام: أرقام لاتينية، وعلامة ٪ مكتوبة،
/// ومفيش كسور عشرية على نسبة مقرّبة (النسبة مش مبلغ).
/// النسبة اللي تحتها بنكتب عشري واحد.
///
/// نسبة زي 0.4% لو اتقرّبت لعدد صحيح تبقى «0%»، وده بيقول لمحمد إن
/// الكلمة مش واخدة حاجة من مصروفه وهي واخدة. فوق 10% العشري بيبقى ضوضاء
/// في عمود ضيق، فبنرجع لعدد صحيح.
const num kPercentOneDecimalBelow = 10;

String formatPercent(num value) {
  final double v = value.toDouble();
  final double a = v.abs();
  final String sign = v < 0 ? kMinusSign : '';
  if (a == 0) return '0%';
  // تحت 0.05 العشري الواحد بيتقرّب لـ 0.0، فبنقول «أقل من 0.1%» بدل صفر كدب.
  if (a < 0.05) return '${sign}<0.1%';
  final String number = a < kPercentOneDecimalBelow
      ? a.toStringAsFixed(1).replaceFirst(RegExp(r'\.0$'), '')
      : a.round().toString();
  return '$sign$number%';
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
///
/// لو النص بيبدأ بعلامة (+ أو −) ومالقاش اتجاه صريح، بيتعرض LTR: العلامة
/// قبل الرقم، ومابتتقلبش لآخر السطر العربي. القاعدة كلها في تعليق
/// [formatMoney] فوق.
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
        textDirection: textDirection ?? _directionForLeadingSign(data),
        textAlign: textAlign,
        maxLines: maxLines,
        overflow: overflow,
      );

  /// المبلغ اللي بيبدأ بعلامة بيتقرأ من الشمال لليمين، عشان العلامة تفضل قبل
  /// الرقم. غيره بيسيب اتجاه السطر زي ما هو.
  static TextDirection? _directionForLeadingSign(String data) {
    if (data.isEmpty) return null;
    final String first = data[0];
    return first == '+' || first == '-' || first == kMinusSign
        ? TextDirection.ltr
        : null;
  }
}
