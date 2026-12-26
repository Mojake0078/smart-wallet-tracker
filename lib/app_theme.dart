// ثيم التطبيق في مكان واحد.
//
// قبل كده كان الثيم بيتبني في main.dart بأربع قيم بس (brightness،
// scaffoldBackgroundColor، cardColor، primaryColor)، وMaterial 3 بيقرا
// ألوانه من ColorScheme — فكان اللون الأخضر بتاع صاحب المشروع مش واصل لأغلب
// الودجتس، و`cardColor` (اللي اتشال من Flutter) هو اللي شايل لون الكروت.
//
// من 2.0.0: نظام تصميم واحد بأربعة ثيمات (فاتح دافئ، فاتح بارد، غامق
// تحليلي، كحلي ليلي) — نفس المكونات والمسافات والزوايا من design_tokens.dart،
// واللون بس اللي يتغير. درجات النص في الفاتح أغمق ومقاسة التباين.
import 'package:flutter/material.dart';

import 'design_tokens.dart';

/// أخضر الهوية اللي صاحب المشروع اختاره. البذرة اللي الثيمين بيتولّدوا منها.
const Color kBrandGreen = Color(0xFF10B981);

/// ارتفاع شريط التبويبات السفلي: ٥٦ للعنصر + ١٦ للتسمية تحته.
///
/// الشاشات اللي بتلف جوه الشريط بتستخدمه في مسافة الـscroll السفلية، عشان
/// آخر صف مايتقصوصش ورا الشريط على أي مقاس خط.
const double kNavBarHeight = 72;

/// الثيم الكحلي اللي صاحب المشروع عجبه في الصور المرجعية.
///
/// كل لون هنا مأخوذ بالبكسل من الصور الأربعة اللي بعتها (سجل المحادثة
/// 17 ديسمبر)، مش مقدّر بالعين: التعليق جنب كل لون بيقول اسمه واسم اللون
/// اللي في الصور المرجعية لو موجود. الألوان اللي مالهاش أصل فيها مكتوب عليها
/// «مخترع» — دي حاجة الصور مش بتوريها.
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

  /// على اللون: #121B2A — مخترع. الصور مابتوضّحش لون نص فوق الأصفر،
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

/// الثيم الفاتح البارد شغال ولا لأ (2.1.0). نفس فكرة الكحلي: قيمة بتتقرأ وقت
/// الرسم، والإعدادات بتكتبها في القاعدة. البارد فاتح، والكحلي غامق، فمينفعش
/// يشتغلوا مع بعض.
final ValueNotifier<bool> kCoolSkin = ValueNotifier<bool>(false);

/// مفتاح الثيم الفاتح البارد في app_meta.
const String kCoolSkinMetaKey = 'theme_cool';

/// ألوان الثيم: خلفية الصفحة، ولون الكروت، والهوية.
class AppTheme {
  AppTheme._();

  static const Color lightBackground = Color(0xFFF7F3EC);
  static const Color lightCard = Color(0xFFFFFDF8);
  static const Color darkBackground = Color(0xFF0B1315);
  static const Color darkCard = Color(0xFF101C1F);

  /// الثيم الفاتح البارد: خلفية #F5F7FA من ملف التصميم، وسطح أبيض.
  static const Color coolBackground = Color(0xFFF5F7FA);
  static const Color coolCard = Color(0xFFFFFFFF);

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

  /// الثيم الفاتح البارد (2.1.0): نفس الفاتح الدافئ بالتوكنز والمسافات
  /// والزوايا، والخلفية والسطح بس باردين — #F5F7FA من ملف التصميم، وسطح
  /// أبيض. سلّم الأسطح (الأقل/الأعلى) اتحوّل لدرجات رمادية باردة بنفس
  /// ترتيب الإضاءة، عشان الهيكل يفضل زي ما هو ومفيش بيج دافي جوه ثيم بارد.
  static ThemeData cool() {
    final ColorScheme base = scheme(
      brightness: Brightness.light,
      background: coolBackground,
      card: coolCard,
    );
    final ColorScheme colors = base.copyWith(
      surfaceContainer: const Color(0xFFEDF1F6),
      surfaceContainerHigh: const Color(0xFFE4EAF2),
      outlineVariant: const Color(0xFFDCE3EC),
    );
    final ThemeData theme = ThemeData(
      fontFamily: fontFamily,
      brightness: Brightness.light,
      colorScheme: colors,
      scaffoldBackgroundColor: coolBackground,
    );
    return _finish(theme, colors, DesignTokens.light);
  }

  /// الثيم الكحلي: غامق زي الغامق الحالي، بس بالألوان اللي في
  /// [NavyPalette]. ثيم تالت، ومش بديل للاتنين اللي فوق.
  static ThemeData navy() {
    final ColorScheme seeded = ColorScheme.fromSeed(
      seedColor: NavyPalette.accent,
      brightness: Brightness.dark,
    );
    final ColorScheme colors = seeded.copyWith(
      primary: NavyPalette.accent,
      onPrimary: NavyPalette.onAccent,
      secondary: NavyPalette.accent,
      onSecondary: NavyPalette.onAccent,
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
    return _finish(base, colors, DesignTokens.navy);
  }

  /// سكيم كامل لكل وضع، والبذرة أخضر الهوية.
  static ColorScheme scheme({
    required Brightness brightness,
    required Color background,
    required Color card,
  }) {
    final ColorScheme seeded = ColorScheme.fromSeed(
      seedColor: kBrandGreen,
      brightness: brightness,
    );
    final bool dark = brightness == Brightness.dark;
    return seeded.copyWith(
      // أخضر الهوية الفاتح للمساحات الزخرفية؛ النص والأيقونة في الفاتح
      // بالدرجة الأغمق #0B7C56 (4.71:1) المعتمدة في 2.0.0.
      primary: dark ? const Color(0xFF34D399) : const Color(0xFF0B7C56),
      onPrimary: dark ? const Color(0xFF0B1315) : Colors.white,
      secondary: dark ? const Color(0xFFECC448) : const Color(0xFF856927),
      onSecondary: dark ? const Color(0xFF121B2A) : Colors.white,
      surface: background,
      surfaceContainerLow: card,
      surfaceContainer: dark
          ? const Color(0xFF132024)
          : const Color(0xFFF3EDE2),
      surfaceContainerHigh: dark
          ? const Color(0xFF1A2B2F)
          : const Color(0xFFEBE2D0),
      onSurface: dark ? const Color(0xFFE8F1EE) : const Color(0xFF20312A),
      onSurfaceVariant: dark
          ? const Color(0xFF9AB3AC)
          : const Color(0xFF5F6F67),
      outlineVariant: dark ? const Color(0xFF21413B) : const Color(0xFFE3DAC8),
      error: dark ? const Color(0xFFF87171) : const Color(0xFFB91C1C),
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
    return _finish(
      base,
      colors,
      brightness == Brightness.dark ? DesignTokens.dark : DesignTokens.light,
    );
  }

  /// مكونات موحدة للثيمات الثلاثة: نفس الزوايا والمسافات وأهداف اللمس،
  /// واللون بس اللي يتغير.
  static ThemeData _finish(
    ThemeData base,
    ColorScheme colors,
    DesignTokens tokens,
  ) {
    final RoundedRectangleBorder cardShape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(AppRadius.card),
      side: BorderSide(color: colors.outlineVariant),
    );
    final RoundedRectangleBorder rowShape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(AppRadius.row),
    );
    return base.copyWith(
      extensions: <ThemeExtension<dynamic>>[tokens],
      textTheme: base.textTheme.apply(fontFamilyFallback: fontFallback),
      primaryTextTheme: base.primaryTextTheme.apply(
        fontFamilyFallback: fontFallback,
      ),
      cardTheme: CardThemeData(
        color: colors.surfaceContainerLow,
        elevation: 0,
        shape: cardShape,
        margin: EdgeInsets.zero,
      ),
      chipTheme: ChipThemeData(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.pill),
          side: BorderSide(color: colors.outlineVariant),
        ),
        side: BorderSide(color: colors.outlineVariant),
        selectedColor: colors.primary.withValues(alpha: 0.16),
        backgroundColor: colors.surfaceContainerLow,
        labelStyle: TextStyle(color: colors.onSurface, fontSize: 13),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(48, 48),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.row),
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(48, 48),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.row),
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(minimumSize: const Size(48, 48)),
      ),
      listTileTheme: ListTileThemeData(
        minTileHeight: 56,
        shape: rowShape,
        iconColor: colors.onSurfaceVariant,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: colors.surfaceContainerLow,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.row),
          borderSide: BorderSide(color: colors.outlineVariant),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.row),
          borderSide: BorderSide(color: colors.outlineVariant),
        ),
      ),
      bottomNavigationBarTheme: BottomNavigationBarThemeData(
        backgroundColor: colors.surfaceContainerLow,
        selectedItemColor: colors.primary,
        unselectedItemColor: colors.onSurfaceVariant,
        elevation: 0,
        type: BottomNavigationBarType.fixed,
      ),
      appBarTheme: AppBarThemeData(
        backgroundColor: colors.surface,
        foregroundColor: colors.onSurface,
        elevation: 0,
        scrolledUnderElevation: 0,
      ),
      dividerTheme: DividerThemeData(color: colors.outlineVariant, space: 1),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: colors.primary,
        linearTrackColor: colors.primary.withValues(alpha: 0.16),
      ),
      // السويتش: شكل واحد في الأربع ثيمات، واللون بس هو اللي بيتغيّر.
      // النوب (الدائرة) ليه لون صريح في الحالتين: قبل كده كان بيسيب
      // الافتراضي، والشاشات اللي كانت بتحطّ `activeColor` كانت بتلوّنه
      // بنفس لون التراك — في الغامق والكحلي كان النوب بيختفي خالص.
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith<Color?>(
          (Set<WidgetState> states) => states.contains(WidgetState.selected)
              ? colors.onPrimary
              : colors.onSurfaceVariant,
        ),
        trackColor: WidgetStateProperty.resolveWith<Color?>(
          (Set<WidgetState> states) => states.contains(WidgetState.selected)
              ? colors.primary
              : colors.surfaceContainerHigh,
        ),
        trackOutlineColor: WidgetStateProperty.resolveWith<Color?>(
          (Set<WidgetState> states) => states.contains(WidgetState.selected)
              ? colors.primary
              : colors.outlineVariant,
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: colors.surfaceContainerLow,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(AppRadius.hero),
          ),
        ),
        showDragHandle: true,
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: colors.surfaceContainerLow,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.card),
        ),
      ),
    );
  }
}
