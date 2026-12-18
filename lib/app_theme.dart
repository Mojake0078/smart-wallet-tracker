// ثيم التطبيق في مكان واحد.
//
// قبل كده كان الثيم بيتبني في main.dart بأربع قيم بس (brightness،
// scaffoldBackgroundColor، cardColor، primaryColor)، وMaterial 3 بيقرا
// ألوانه من ColorScheme — فكان اللون الأخضر بتاع محمد مش واصل لأغلب
// الودجتس، و`cardColor` (اللي اتشال من Flutter) هو اللي شايل لون الكروت.
//
// دلوقتي: ColorScheme واحد لكل وضع، متولّد من أخضر الهوية، وبعدين
// مثبّت على نفس القيم اللي التطبيق كان شغال بيها بالظبط (الهوية #10B981،
// سطح الصفحة والكارت زي ما هما) — يعني الشكل ما بيتغيّرش، بس بقى فيه
// مصدر واحد للحقيقة وMaterial بيقراه.
import 'package:flutter/material.dart';

/// أخضر الهوية اللي محمد اختاره. البذرة اللي الثيمين بيتولّدوا منها.
const Color kBrandGreen = Color(0xFF10B981);

/// الثيم الكحلي اللي محمد عجبه في صور أورا.
///
/// كل لون هنا مأخوذ بالبكسل من الصور الأربعة اللي بعتها (سجل المحادثة
/// 17 ديسمبر)، مش مقدّر بالعين: التعليق جنب كل لون بيقول اسمه واسم اللون
/// اللي في أورا لو موجود. الألوان اللي مالهاش أصل في الصور مكتوب عليها
/// «مخترع» — دي حاجة أورا مش بتوريها.
class NavyPalette {
  NavyPalette._();

  /// خلفية الصفحة: #121B2A — لون المساحة اللي بين الكروت في شاشة
  /// «آخر المعاملات».
  static const Color page = Color(0xFF121B2A);

  /// سطح الكارت/الشيت: #1A293C — لون كارت «آخر المعاملات» نفسه.
  static const Color surface = Color(0xFF1A293C);

  /// سطح أعلى درجة: #1C2E44 — كروت شاشة الخطة.
  static const Color surfaceHigh = Color(0xFF1C2E44);

  /// شريط محايد: #263240 — شريط «وضع تجريبي» فوق الشاشات.
  static const Color banner = Color(0xFF263240);

  /// الخطوط والفواصل: #334962 — الخط الواصل بين نقط التايم لاين.
  static const Color line = Color(0xFF334962);

  /// النص الأساسي: #EEF3F9 — عناوين الصفوف والمبالغ.
  static const Color onSurface = Color(0xFFEEF3F9);

  /// النص الثانوي: #99B1D7 — سطر «بقالة» تحت اسم المتجر.
  static const Color muted = Color(0xFF99B1D7);

  /// لون الحركة: #ECC448 — زرار الإضافة الدايري في شاشة الخطة، ونقطة
  /// «أنت هنا» على شريط الأيام.
  static const Color accent = Color(0xFFECC448);

  /// لون نقطة المرتب في التايم لاين: #73D094 — حلقة النقطة الخضرا جنب
  /// «الراتب» في صورة آخر المعاملات.
  static const Color incomeDot = Color(0xFF73D094);

  /// على اللون: #121B2A — مخترع. أورا مابتوضّحش لون نص فوق الأصفر،
  /// وأغمق لون عندها هو خلفية الصفحة، فده اللي بيقرا.
  static const Color onAccent = Color(0xFF121B2A);

  /// خطأ: #F87171 — مخترع. مفيش حالة خطأ في الصور، فاللون ده هو الأحمر
  /// اللي التطبيق بيستخدمه أصلاً في الوضع الغامق.
  static const Color error = Color(0xFFF87171);
}

/// الثيم الكحلي شغال ولا لأ. التطبيق بيقرا القيمة دي وقت الرسم،
/// والإعدادات بتكتبها في قاعدة البيانات.
final ValueNotifier<bool> kNavySkin = ValueNotifier<bool>(false);

/// مفتاح الثيم الكحلي في app_meta.
const String kNavySkinMetaKey = 'theme_navy';
// ---- قاعدة اللون ----
//
// أحمر معناه تلات حاجات بس: اتجاه مبلغ على رقم، وخطر على زرار بيمسح،
// وخطأ في رسالة تحقّق. ومش زينة ولا تأكيد على حاجة.
// أخضر معناه اتنين بس: اتجاه مبلغ على رقم، وهوية على إجراء أساسي.
// ومش «نجاح» ولا «تمام».
// اللي بيقول «قد إيه» أو «إزاي» — شريط نسبة، ملاحظة، عدّاد — بياخد لون
// محايد، لأن اللونين دول بيقولوا حاجة عن الفلوس نفسها.
//
// ---- ألوان الفلوس ----
//
// أحمر وأخضر هنا معناهم حاجة واحدة بس: اتجاه المبلغ. ما يتستعملوش
// لمعنى «تمام» أو «نجاح» أو «مختار» أو «الشهر الحالي» — الحاجات دي
// ليها ألوان الواجهة (primary / onSurface / hintColor).
//
// وأحمر الفلوس مش أحمر الخطر: kMoneyExpense معناه «فلوس خارجة»،
// و dangerActionColor معناه «الزرار ده بيمسح». الاتنين أحمر، ومعناهم
// مختلف، فكل واحد ليه اسم.
// لون الدخل على الفاتح. مش أخضر الهوية: الهوية أخضر إجراء (kBrandGreen)،
// والدخل لون فلوس، فالاتنين مايصحّش يبقوا نفس القيمة — رقم أخضر جنب زرار
// أخضر بنفس الدرجة بيقول «الزرار ده دخل». الرقم بيتعرض بـAppColors.credit
// (ده على الفاتح، و#34D399 على الغامق)، والهوية فضلت #10B981.
const Color kMoneyIncome = Color(0xFF047857);
// ألوان المبالغ على الغامق. الدخل الغامق هو نفسه اللي AppColors.credit
// بيرجّعه على الغامق — الاسمين لنفس القيمة عن قصد: التوكِن للشاشات اللي
// بترسم لوحدها من غير `context`، وAppColors.credit للشاشات اللي بتتبع الثيم.
// لو الرقم اتغيّر، الاتنين بيتغيّروا مع بعض.
const Color kMoneyIncomeDark = Color(0xFF34D399);
// أحمر المصروف على الفاتح #EF4444، والغامق #FB7185: نفس المعنى، ودرجتين
// عشان التباين على السطح الغامق. ده اتجاه مبلغ، مش لون خطر.
const Color kMoneyExpense = Color(0xFFEF4444);
const Color kMoneyExpenseDark = Color(0xFFFB7185);
const Color kMoneyTransfer = Color(0xFF3B82F6);

// نسخة كارت المعاملة: نفس المعنى على كارت غامق ثابت، درجات أغمق
// عشان تبان على #1D282C.
const Color kCardMoneyIncome = Color(0xFF2E9E6B);
const Color kCardMoneyExpense = Color(0xFFB3453F);

/// أحمر الخطر: أزرار الحذف والمسح. مش لون مبلغ.
Color dangerActionColor(BuildContext context) =>
    Theme.of(context).colorScheme.error;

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

  /// الثيم الكحلي: غامق زي الغامق الحالي، بس بألوان أورا اللي في
  /// [NavyPalette]. ثيم تالت، ومش بديل للاتنين اللي فوق.
  static ThemeData navy() {
    final ColorScheme seeded = ColorScheme.fromSeed(
        seedColor: NavyPalette.accent, brightness: Brightness.dark);
    final ColorScheme colors = seeded.copyWith(
      primary: NavyPalette.accent,
      onPrimary: NavyPalette.onAccent,
      surface: NavyPalette.page,
      surfaceContainerLow: NavyPalette.surface,
      surfaceContainerHigh: NavyPalette.surfaceHigh,
      surfaceContainerHighest: NavyPalette.banner,
      onSurface: NavyPalette.onSurface,
      onSurfaceVariant: NavyPalette.muted,
      outlineVariant: NavyPalette.line,
      error: NavyPalette.error,
    );
    final ThemeData base = ThemeData(
      fontFamily: fontFamily,
      brightness: Brightness.dark,
      colorScheme: colors,
      scaffoldBackgroundColor: NavyPalette.page,
    );
    return base.copyWith(
      textTheme: base.textTheme.apply(fontFamilyFallback: fontFallback),
      primaryTextTheme:
          base.primaryTextTheme.apply(fontFamilyFallback: fontFallback),
    );
  }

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
      // محمد شايفه في التطبيق، وتغييره تغيير تصميم مش إصلاح ثيم.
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
