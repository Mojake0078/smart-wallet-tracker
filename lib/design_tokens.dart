// توكنز نظام التصميم الشامل 2.0.0: مصدر واحد للمسافات والزوايا والألوان
// الدلالية في الثيمات الثلاثة. الشاشات تقرا من هنا أو من ColorScheme،
// ومفيش لون جديد يتكتب جوه شاشة.
import 'package:flutter/material.dart';

/// مسافات النظام: 4/8/12/16/20/24/32.
class AppSpace {
  AppSpace._();
  static const double xs = 4;
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 20;
  static const double xxl = 24;
  static const double xxxl = 32;

  /// حشوة الشاشة الأفقية على الموبايل.
  static const double screen = 20;
}

/// زوايا النظام: بطل 28، كارت 24، صف 20، أيقونة 14، شريحة كبسولة.
class AppRadius {
  AppRadius._();
  static const double hero = 28;
  static const double card = 24;
  static const double row = 20;
  static const double iconTile = 14;
  static const double pill = 999;
}

/// ألوان دلالية لكل ثيم، فوق ColorScheme: البطل والمراجعة والدهبي والرسم.
@immutable
class DesignTokens extends ThemeExtension<DesignTokens> {
  const DesignTokens({
    required this.hero,
    required this.heroEnd,
    required this.onHero,
    required this.onHeroMuted,
    required this.onHeroGold,
    required this.onHeroIncome,
    required this.onHeroExpense,
    required this.gold,
    required this.goldDecorative,
    required this.reviewSurface,
    required this.reviewBorder,
    required this.chartIncome,
    required this.chartExpense,
    required this.chartGrid,
    required this.warning,
  });

  final Color hero;
  final Color heroEnd;
  final Color onHero;
  final Color onHeroMuted;

  /// درجات فاتحة فوق البطل بس: الدهبي الغامق #856927 فوق التدرج الأخضر
  /// تباينه 1.05–2.25:1، فالنص والأيقونة فوق البطل بياخدوا الدرجات دي
  /// المقاسة فوق طرفي التدرج في الثيمات الثلاثة (≥4.5:1، اختبار التوكنز).
  final Color onHeroGold;
  final Color onHeroIncome;
  final Color onHeroExpense;

  /// دهبي النص والأيقونة: مقاس التباين في كل ثيم.
  final Color gold;

  /// دهبي المساحات الزخرفية الكبيرة بس، مش نص.
  final Color goldDecorative;
  final Color reviewSurface;
  final Color reviewBorder;
  final Color chartIncome;
  final Color chartExpense;
  final Color chartGrid;
  final Color warning;

  /// فاتح دافئ: عاجي #F7F3EC، بطل أخضر عميق #173F35،
  /// دهبي نص #856927 (4.69:1 على الخلفية، 5.10:1 على السطح).
  static const DesignTokens light = DesignTokens(
    hero: Color(0xFF173F35),
    heroEnd: Color(0xFF0C5F57),
    onHero: Color(0xFFF7F3EC),
    onHeroMuted: Color(0xFFD7E8DE),
    onHeroGold: Color(0xFFFDE68A),
    onHeroIncome: Color(0xFFA7F3D0),
    onHeroExpense: Color(0xFFFECACA),
    gold: Color(0xFF856927),
    goldDecorative: Color(0xFFC49A3A),
    reviewSurface: Color(0xFFFFF6E0),
    reviewBorder: Color(0xFF856927),
    chartIncome: Color(0xFF0B7C56),
    chartExpense: Color(0xFFB91C1C),
    chartGrid: Color(0xFFE3DAC8),
    warning: Color(0xFF856927),
  );

  /// غامق تحليلي: خلفية #0B1315، أسطح #101C1F/#132024، أخضر بيانات #34D399.
  static const DesignTokens dark = DesignTokens(
    hero: Color(0xFF132024),
    heroEnd: Color(0xFF173F35),
    onHero: Color(0xFFE8F1EE),
    onHeroMuted: Color(0xFFD7E8DE),
    onHeroGold: Color(0xFFFDE68A),
    onHeroIncome: Color(0xFFA7F3D0),
    onHeroExpense: Color(0xFFFECACA),
    gold: Color(0xFFECC448),
    goldDecorative: Color(0xFFC49A3A),
    reviewSurface: Color(0xFF2A2413),
    reviewBorder: Color(0xFFECC448),
    chartIncome: Color(0xFF34D399),
    chartExpense: Color(0xFFF87171),
    chartGrid: Color(0xFF21413B),
    warning: Color(0xFFECC448),
  );

  /// كحلي ليلي: قيم NavyPalette الحالية كما هي، دهبي #ECC448 للمختار والمفتاحي.
  static const DesignTokens navy = DesignTokens(
    hero: Color(0xFF1C2E44),
    heroEnd: Color(0xFF121B2A),
    onHero: Color(0xFFEEF3F9),
    onHeroMuted: Color(0xFFB9CBE8),
    onHeroGold: Color(0xFFFDE68A),
    onHeroIncome: Color(0xFFA7F3D0),
    onHeroExpense: Color(0xFFFECACA),
    gold: Color(0xFFECC448),
    goldDecorative: Color(0xFFC49A3A),
    reviewSurface: Color(0xFF263240),
    reviewBorder: Color(0xFFECC448),
    chartIncome: Color(0xFF73D094),
    chartExpense: Color(0xFFF87171),
    chartGrid: Color(0xFF334962),
    warning: Color(0xFFECC448),
  );

  static DesignTokens of(BuildContext context) =>
      Theme.of(context).extension<DesignTokens>() ??
      (Theme.of(context).brightness == Brightness.dark ? dark : light);

  @override
  DesignTokens copyWith({
    Color? hero,
    Color? heroEnd,
    Color? onHero,
    Color? onHeroMuted,
    Color? onHeroGold,
    Color? onHeroIncome,
    Color? onHeroExpense,
    Color? gold,
    Color? goldDecorative,
    Color? reviewSurface,
    Color? reviewBorder,
    Color? chartIncome,
    Color? chartExpense,
    Color? chartGrid,
    Color? warning,
  }) {
    return DesignTokens(
      hero: hero ?? this.hero,
      heroEnd: heroEnd ?? this.heroEnd,
      onHero: onHero ?? this.onHero,
      onHeroMuted: onHeroMuted ?? this.onHeroMuted,
      onHeroGold: onHeroGold ?? this.onHeroGold,
      onHeroIncome: onHeroIncome ?? this.onHeroIncome,
      onHeroExpense: onHeroExpense ?? this.onHeroExpense,
      gold: gold ?? this.gold,
      goldDecorative: goldDecorative ?? this.goldDecorative,
      reviewSurface: reviewSurface ?? this.reviewSurface,
      reviewBorder: reviewBorder ?? this.reviewBorder,
      chartIncome: chartIncome ?? this.chartIncome,
      chartExpense: chartExpense ?? this.chartExpense,
      chartGrid: chartGrid ?? this.chartGrid,
      warning: warning ?? this.warning,
    );
  }

  @override
  DesignTokens lerp(ThemeExtension<DesignTokens>? other, double t) {
    if (other is! DesignTokens) return this;
    Color c(Color a, Color b) => Color.lerp(a, b, t) ?? a;
    return DesignTokens(
      hero: c(hero, other.hero),
      heroEnd: c(heroEnd, other.heroEnd),
      onHero: c(onHero, other.onHero),
      onHeroMuted: c(onHeroMuted, other.onHeroMuted),
      onHeroGold: c(onHeroGold, other.onHeroGold),
      onHeroIncome: c(onHeroIncome, other.onHeroIncome),
      onHeroExpense: c(onHeroExpense, other.onHeroExpense),
      gold: c(gold, other.gold),
      goldDecorative: c(goldDecorative, other.goldDecorative),
      reviewSurface: c(reviewSurface, other.reviewSurface),
      reviewBorder: c(reviewBorder, other.reviewBorder),
      chartIncome: c(chartIncome, other.chartIncome),
      chartExpense: c(chartExpense, other.chartExpense),
      chartGrid: c(chartGrid, other.chartGrid),
      warning: c(warning, other.warning),
    );
  }
}

/// عنوان قسم موحد: 18 SemiBold، وإجراء اختياري «عرض الكل» بهدف لمس 48.
class SectionHeader extends StatelessWidget {
  const SectionHeader({
    super.key,
    required this.title,
    this.actionLabel,
    this.onAction,
  });

  final String title;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: <Widget>[
        Expanded(
          child: Text(
            title,
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
          ),
        ),
        if (actionLabel != null && onAction != null)
          TextButton(
            onPressed: onAction,
            style: TextButton.styleFrom(
              minimumSize: const Size(48, 48),
              foregroundColor: DesignTokens.of(context).gold,
            ),
            child: Text(actionLabel!),
          ),
      ],
    );
  }
}
