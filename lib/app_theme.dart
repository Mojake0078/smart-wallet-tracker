// ثيم التطبيق في مكان واحد.
//
// قبل كده كان الثيم بيتبني في main.dart بأربع قيم بس (brightness،
// scaffoldBackgroundColor، cardColor، primaryColor)، وMaterial 3 بيقرا
// ألوانه من ColorScheme — فكان اللون الأخضر بتاع صاحب المشروع مش واصل لأغلب
// الودجتس، و`cardColor` (اللي اتشال من Flutter) هو اللي شايل لون الكروت.
//
// دلوقتي: ColorScheme واحد لكل وضع، متولّد من أخضر الهوية، وبعدين
// مثبّت على نفس القيم اللي التطبيق كان شغال بيها بالظبط (الهوية #10B981،
// سطح الصفحة والكارت زي ما هما) — يعني الشكل ما بيتغيّرش، بس بقى فيه
// مصدر واحد للحقيقة وMaterial بيقراه.
import 'package:flutter/material.dart';

/// أخضر الهوية اللي صاحب المشروع اختاره. البذرة اللي الثيمين بيتولّدوا منها.
const Color kBrandGreen = Color(0xFF10B981);

/// ألوان الثيم: خلفية الصفحة، ولون الكروت، والهوية.
class AppTheme {
  AppTheme._();

  static const Color lightBackground = Color(0xFFF8FAFC);
  static const Color lightCard = Color(0xFFFFFFFF);
  static const Color darkBackground = Color(0xFF0B1315);
  static const Color darkCard = Color(0xFF132024);

  /// خط التطبيق: IBM Plex Sans Arabic. عربي ولاتيني من نفس العيلة، وRoboto
  /// بيفيد كخط احتياطي لأي نص جاي من بره (اسم تاجر فيه إيموجي أو رمز مش فيه).
  static const String fontFamily = 'IBMPlexSansArabic';

  static const List<String> fontFallback = <String>['Roboto'];

  static ThemeData light() => _theme(
        brightness: Brightness.light,
        background: lightBackground,
        card: lightCard,
      );

  static ThemeData dark() => _theme(
        brightness: Brightness.dark,
        background: darkBackground,
        card: darkCard,
      );

  /// سكيم كامل لكل وضع، والبذرة أخضر الهوية.
  static ColorScheme scheme({
    required Brightness brightness,
    required Color background,
    required Color card,
  }) {
    final ColorScheme seeded =
        ColorScheme.fromSeed(seedColor: kBrandGreen, brightness: brightness);
    return seeded.copyWith(
      // الهوية زي ما هي بالظبط، مش درجة متولّدة من البذرة: ده اللون اللي
      // صاحب المشروع شايفه في التطبيق، وتغييره تغيير تصميم مش إصلاح ثيم.
      primary: kBrandGreen,
      onPrimary: Colors.white,
      // سطح الصفحة ولون الكارت: نفس القيم القديمة، بس بقوا أدوار في
      // السكيم بدل `cardColor` اللي اتشال.
      surface: background,
      surfaceContainerLow: card,
    );
  }

  static ThemeData _theme({
    required Brightness brightness,
    required Color background,
    required Color card,
  }) {
    final ColorScheme colors = scheme(
      brightness: brightness,
      background: background,
      card: card,
    );
    final ThemeData base = ThemeData(
      fontFamily: fontFamily,
      brightness: brightness,
      colorScheme: colors,
      scaffoldBackgroundColor: background,
    );
    return base.copyWith(
      // TextTheme جاي من مقياس Material 3 بتاع Flutter نفسه (titleMedium
      // 16، bodyMedium 14، labelSmall 11 ...) — مش مقاسات مكتوبة بالإيد.
      textTheme: base.textTheme.apply(fontFamilyFallback: fontFallback),
      primaryTextTheme:
          base.primaryTextTheme.apply(fontFamilyFallback: fontFallback),
    );
  }
}
