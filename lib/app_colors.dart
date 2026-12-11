import 'package:flutter/material.dart';

/// ألوان النصوص الدلالية حسب الثيم.
///
/// الهوية خضرا فاتحة (#10B981) وأحمر (#EF4444). نسبة تباينهم على الخلفية
/// الفاتحة 2.4:1 و3.8:1 — أقل من حد 4.5:1 للنص العادي، وعلى الخلفية الغامقة
/// بيعدّوا (8.7:1 و6.0:1). فالدرجات دي بتتغيّر في الثيم الفاتح بس.
class AppColors {
  AppColors._();

  static bool _isDark(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark;

  /// لون الدخل والإضافة: 5.2:1 على الخلفية الفاتحة، و8.7:1 على الغامقة.
  static Color credit(BuildContext context) =>
      _isDark(context) ? const Color(0xFF34D399) : const Color(0xFF047857);

  /// لون المصروف والخصم: 6.5:1 على الفاتح، و6.0:1 على الغامق.
  static Color debit(BuildContext context) =>
      _isDark(context) ? const Color(0xFFF87171) : const Color(0xFFB91C1C);

  /// النص الثانوي. كان `Colors.grey` ورمادي ماتيريال تباينه 2.6:1 على الفاتح.
  static Color secondaryText(BuildContext context) =>
      _isDark(context) ? const Color(0xFF9CA3AF) : const Color(0xFF52606D);
}
