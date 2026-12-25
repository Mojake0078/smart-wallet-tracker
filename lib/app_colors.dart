import 'package:flutter/material.dart';

import 'app_theme.dart';
import 'design_tokens.dart';

/// ألوان النصوص الدلالية حسب الثيم.
///
/// الهوية خضرا فاتحة (#10B981) وأحمر (#EF4444). نسبة تباينهم على الخلفية
/// الفاتحة 2.4:1 و3.8:1 — أقل من حد 4.5:1 للنص العادي، وعلى الخلفية الغامقة
/// بيعدّوا (8.7:1 و6.0:1). فالدرجات دي بتتغيّر في الثيم الفاتح بس.
/// نسبة التباين بين لونين بمعادلة WCAG: (الأفتح + ٠٫٠٥) ÷ (الأغمق + ٠٫٠٥).
double contrastRatio(Color a, Color b) {
  final double la = a.computeLuminance();
  final double lb = b.computeLuminance();
  final double hi = la > lb ? la : lb;
  final double lo = la > lb ? lb : la;
  return (hi + 0.05) / (lo + 0.05);
}

/// كبسولة التاب النشط: لون الخلفية اللي ورا الأيقونة، ولون الأيقونة فوقه.
class ActivePill {
  const ActivePill({required this.fill, required this.ink});

  final Color fill;
  final Color ink;
}

class AppColors {
  AppColors._();

  static bool _isDark(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark;

  /// لون الدخل والإضافة: #0B7C56 في الفاتح (4.71:1 على الخلفية، 5.12:1 على
  /// السطح)، و#34D399 في الغامق والكحلي.
  static Color credit(BuildContext context) =>
      _isDark(context) ? const Color(0xFF34D399) : const Color(0xFF0B7C56);

  /// لون المصروف والخصم: 6.5:1 على الفاتح، و6.0:1 على الغامق.
  static Color debit(BuildContext context) =>
      _isDark(context) ? const Color(0xFFF87171) : const Color(0xFFB91C1C);

  /// أخضر الهوية كـ*نص أو أيقونة*. الأخضر الفاتح (#10B981) على الفاتح
  /// تباينه 2.54:1، فمش صالح للنص ولا للأيقونة (الحد 3:1 لغير النص).
  /// في الفاتح بنستخدم درجة أغمق #0B7C56 (4.71:1 على الخلفية)، وفي الغامق الفاتح.
  static Color brand(BuildContext context) =>
      _isDark(context) ? const Color(0xFF34D399) : const Color(0xFF0B7C56);

  /// دهبي النص والأيقونة: #856927 في الفاتح (4.69:1)، و#ECC448 في الغامق والكحلي.
  static Color gold(BuildContext context) => DesignTokens.of(context).gold;

  /// خلفية العنصر المختار. في الثيمين التانيين تينت من primary؛ في الكحلي
  /// سطح أعلى درجة، لأن تينت الأصفر على الكحلي بيطلع زيتوني مش أصفر.
  static Color selectedFill(BuildContext context) => kNavySkin.value
      ? Theme.of(context).colorScheme.surfaceContainerHigh
      : Theme.of(context).colorScheme.primary.withValues(alpha: 0.16);

  /// لون نص العنصر المختار (سيجمنت/شريحة) فوق خلفية primary@16%.
  ///
  /// في الثيم الكحلي النص بيبقى الأصفر نفسه: الأخضر فوق الأصفر الغامق
  /// بيطلع طيني ومش مقروء. في الثيمين التانيين الأخضر زي ما هو.
  static Color selectedLabel(BuildContext context) => kNavySkin.value
      ? Theme.of(context).colorScheme.primary
      : credit(context);

  /// أقل تباين مقبول بين كبسولة التاب النشط وخلفية الشريط.
  static const double activePillMinContrast = 3.0;

  /// التباين اللي بنستهدفه فعليًا: فوق الحد بهامش، عشان الكبسولة تبان في
  /// الفاتح الدافئ والبارد الاتنين من غير ما نعتمد على اللون لوحده.
  static const double activePillTargetContrast = 4.0;

  /// كبسولة التاب النشط.
  ///
  /// في 2.0.1 كانت تينت ١٤٪ من لون الهوية، وده تباينه مع خلفية الشريط 1.21:1
  /// في الفاتح — يعني الحالة النشطة كانت بتتعرف من اللون بس. هنا بنزوّد
  /// شفافية نفس لون الهوية لحد ما الكبسولة توصل ٤:١ مع الخلفية (والحد
  /// المطلوب ٣:١)، وبعدها لون الأيقونة بيتختار من اللي يقرا فوق الكبسولة:
  /// الأبيض في الفاتح.
  ///
  /// الغامق والكحلي زي ما هما في 2.0.1 (تينت ١٤٪ وأيقونة بلون الهوية).
  static ActivePill activePill(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final Color brand = AppColors.brand(context);
    final Color bar = theme.bottomNavigationBarTheme.backgroundColor ??
        theme.colorScheme.surfaceContainerLow;
    if (theme.brightness == Brightness.dark) {
      return ActivePill(fill: brand.withValues(alpha: 0.14), ink: brand);
    }
    Color fill = brand.withValues(alpha: 0.14);
    for (int step = 7; step <= 50; step++) {
      final double alpha = step / 50;
      fill = Color.alphaBlend(brand.withValues(alpha: alpha), bar);
      if (contrastRatio(fill, bar) >= activePillTargetContrast &&
          contrastRatio(Colors.white, fill) >= activePillTargetContrast) {
        break;
      }
    }
    final Color ink = contrastRatio(Colors.white, fill) >=
            contrastRatio(brand, fill)
        ? Colors.white
        : brand;
    return ActivePill(fill: fill, ink: ink);
  }

  /// النص الثانوي. كان `Colors.grey` ورمادي ماتيريال تباينه 2.6:1 على الفاتح.
  ///
  /// الثيم الكحلي بياخد رمادي الصور المرجعية (#99B1D7) بدل الرمادي العادي، عشان
  /// يفضل نفس اللون اللي اتاخد من صورهم ومش لون تالت مخترع.
  static Color secondaryText(BuildContext context) {
    if (_isDark(context) && kNavySkin.value) return NavyPalette.muted;
    return _isDark(context)
        ? const Color(0xFF9AB3AC)
        : const Color(0xFF5F6F67);
  }
}
