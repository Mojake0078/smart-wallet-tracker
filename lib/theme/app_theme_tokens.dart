// GENERATED from tokens.json by gen_dart.py — edit tokens.json, not this file.
import 'package:flutter/material.dart';

import 'themes/original_theme.dart';

/// Which theme the app is drawing with. `original` is today's look and must
/// stay pixel-faithful to lib/main.dart; the other three come from the design
/// directions the project owner approved.
enum AppThemeId { original, raseen, nabd, safi }

enum AppIconStyle { outlined, filled, materialFilled }

enum AppNavStyle { material, tabIndicator, pillHighlight, underline }

enum AppRowStyle { cards, elevated, divided }

enum AppCardFace { heroGradient, matte, gradientGloss, graphite }

enum AppCardPattern { none, guilloche, verticalLines, perBank }

enum AppPlateStyle { tinted, frosted, outline, gold, logoSquare }

enum BankColourUsage { plateOnly, fullFace, edgeBar }

enum AppShadow { none, soft, hero }

/// One colour role set. Nothing in the widget tree should read a raw Color
/// literal once a theme is wired in: it reads one of these roles instead.
@immutable
class AppColourRoles {
  const AppColourRoles({
    required this.bg,
    required this.surface,
    required this.surfaceAlt,
    required this.text,
    required this.muted,
    required this.primary,
    required this.onPrimary,
    required this.positive,
    required this.negative,
    required this.debit,
    required this.border,
    required this.accent,
    required this.cardFace,
    required this.cardFaceAlt,
    required this.onCard,
    required this.cardMuted,
    required this.cardTrack,
    required this.cardBar,
    required this.overlay,
  });

  /// Page background (scaffoldBackgroundColor).
  final Color bg;

  /// Cards, sheets, rows (cardColor).
  final Color surface;

  /// Second-level fills: segmented controls, toggles off, chips idle.
  final Color surfaceAlt;

  /// Body and headline text.
  final Color text;

  /// Meta text, labels, unselected nav.
  final Color muted;

  /// Brand / action colour (primaryColor).
  final Color primary;

  /// Text or icon drawn on top of `primary`.
  final Color onPrimary;

  /// Income / credit.
  final Color positive;

  /// Expense / error / alert colour.
  final Color negative;

  /// What a debit amount is actually drawn in. Same as [negative] everywhere
  /// except Safi, where debits stay in ink and red is reserved for alerts.
  final Color debit;

  /// Hairline borders and dividers.
  final Color border;

  /// Secondary accent (links, active tab mark, brand plate on the card).
  final Color accent;

  /// Bank card face start colour.
  final Color cardFace;

  /// Bank card face end colour (== cardFace when the face is flat).
  final Color cardFaceAlt;

  /// Text on the card face.
  final Color onCard;

  /// Secondary text on the card face.
  final Color cardMuted;

  /// Card usage bar track.
  final Color cardTrack;

  /// Card usage bar fill.
  final Color cardBar;

  /// Scrim used inside the hero card for the income/expense pills.
  final Color overlay;

  AppColourRoles copyWith({Color? bg, Color? surface, Color? primary}) => AppColourRoles(
        bg: bg ?? this.bg,
        surface: surface ?? this.surface,
        surfaceAlt: surfaceAlt,
        text: text,
        muted: muted,
        primary: primary ?? this.primary,
        onPrimary: onPrimary,
        positive: positive,
        negative: negative,
        debit: debit,
        border: border,
        accent: accent,
        cardFace: cardFace,
        cardFaceAlt: cardFaceAlt,
        onCard: onCard,
        cardMuted: cardMuted,
        cardTrack: cardTrack,
        cardBar: cardBar,
        overlay: overlay,
      );
}

/// One step of the type scale. Alexandria for the three new themes; the
/// original theme keeps the platform font because the app ships no font asset.
@immutable
class AppTextRole {
  const AppTextRole({required this.size, required this.weight, this.letterSpacing = 0});
  final double size;
  final int weight;
  final double letterSpacing;

  TextStyle style(Color colour, {String? family, double? height}) => TextStyle(
        fontFamily: family,
        fontSize: size,
        fontWeight: FontWeight.values[(weight ~/ 100) - 1],
        letterSpacing: letterSpacing == 0 ? null : letterSpacing,
        color: colour,
        height: height,
      );
}

@immutable
class AppTypeScale {
  const AppTypeScale({
    required this.family,
    required this.appBar,
    required this.balance,
    required this.section,
    required this.row,
    required this.meta,
    required this.chip,
    required this.nav,
    required this.cardLabel,
    required this.cardAmount,
    required this.badge,
  });
  final String? family;
  final AppTextRole appBar, balance, section, row, meta, chip, nav, cardLabel, cardAmount, badge;
}

@immutable
class AppShape {
  const AppShape({
    required this.cardRadius,
    required this.rowRadius,
    required this.chipRadius,
    required this.plateRadius,
    required this.buttonRadius,
    required this.sheetRadius,
    required this.groupRadius,
    required this.borderWidth,
    required this.shadow,
    required this.rowStyle,
    required this.rowBankBorder,
  });
  final double cardRadius, rowRadius, chipRadius, plateRadius, buttonRadius, sheetRadius, groupRadius, borderWidth;

  /// Radius of a settings group (one card holding several rows).
  final AppShadow shadow;
  final AppRowStyle rowStyle;

  /// Width of the coloured bank strip on an account row (original theme: 4).
  final double rowBankBorder;
}

@immutable
class AppIconSpec {
  const AppIconSpec({required this.style, required this.strokeWidth});
  final AppIconStyle style;

  /// Stroke weight in logical px. 0 for Material icons, which have no weight.
  final double strokeWidth;
}

@immutable
class AppNavSpec {
  const AppNavSpec({
    required this.style,
    required this.height,
    required this.background,
    required this.borderTop,
    required this.itemRadius,
    required this.items,
  });
  final AppNavStyle style;
  final double height;

  /// 'surface' or 'transparent'.
  final String background;
  final bool borderTop;
  final double itemRadius;

  /// How many destinations the bar draws today.
  final int items;
}

/// How the bank's own colour is allowed onto the card. The colour itself comes
/// from BankCardTheme (lib/bank_card_theme.dart), never from the app theme.
@immutable
class BankCardSpec {
  const BankCardSpec({
    required this.face,
    required this.pattern,
    required this.gloss,
    required this.plate,
    required this.platePlacement,
    required this.usage,
    required this.rowAccent,
  });
  final AppCardFace face;
  final AppCardPattern pattern;

  /// 0..1 highlight strength across the top of the card.
  final double gloss;
  final AppPlateStyle plate;

  /// 'start' (RTL: right edge) or 'end'.
  final String platePlacement;
  final BankColourUsage usage;

  /// 'rightBorder' draws the bank colour as the account row's leading strip.
  final String rowAccent;
}

@immutable
class AppSpacing {
  const AppSpacing({
    required this.page,
    required this.rowGap,
    required this.sectionGap,
    required this.rowPadX,
    required this.rowPadY,
  });
  final double page, rowGap, sectionGap, rowPadX, rowPadY;
}

/// Everything one theme needs. Read it with `context.tokens`.
@immutable
class AppThemeTokens {
  const AppThemeTokens({
    required this.id,
    required this.nameAr,
    required this.nameEn,
    required this.suitsAr,
    required this.brightness,
    required this.colours,
    required this.chart,
    required this.type,
    required this.shape,
    required this.icon,
    required this.nav,
    required this.bankCard,
    required this.spacing,
    required this.fontFallback,
    required this.tabularFigures,
  });

  final AppThemeId id;
  final String nameAr;
  final String nameEn;
  final String suitsAr;
  final Brightness brightness;
  final AppColourRoles colours;

  /// Categorical colours for the monthly ring / legend, in ring order.
  final List<Color> chart;
  final AppTypeScale type;
  final AppShape shape;
  final AppIconSpec icon;
  final AppNavSpec nav;
  final BankCardSpec bankCard;
  final AppSpacing spacing;

  /// Alexandria does not carry every glyph (U+25CF «●» is missing), so the
  /// app already declares Roboto as the fallback. Tokens carry it too.
  final List<String> fontFallback;

  /// Money uses tabular figures app-wide (lib/money_format.dart, MoneyText).
  final bool tabularFigures;

  bool get isDark => brightness == Brightness.dark;

  TextStyle text(AppTextRole role, Color colour) => role.style(colour, family: type.family);

  /// Same as [text] but with tabular figures, for anything that is money.
  TextStyle money(AppTextRole role, Color colour) => role
      .style(colour, family: type.family)
      .copyWith(fontFeatures: tabularFigures ? const [FontFeature.tabularFigures()] : null);

  /// The bank card face gradient. Flat faces return null and use colours.cardFace.
  LinearGradient? get cardGradient => bankCard.face == AppCardFace.heroGradient ||
          bankCard.face == AppCardFace.gradientGloss
      ? LinearGradient(
          colors: [colours.cardFace, colours.cardFaceAlt],
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
        )
      : null;

  List<BoxShadow> get cardShadow {
    switch (shape.shadow) {
      case AppShadow.none:
        return const [];
      case AppShadow.soft:
        return [
          BoxShadow(
            color: Colors.black.withOpacity(isDark ? 0.45 : 0.10),
            blurRadius: 22,
            offset: const Offset(0, 8),
          ),
        ];
      case AppShadow.hero:
        return [
          BoxShadow(
            color: colours.cardFace.withOpacity(0.35),
            blurRadius: 16,
            offset: const Offset(0, 8),
          ),
        ];
    }
  }

  /// Rows: hairline border (cards), shadow (elevated) or nothing (divided).
  Border? get rowBorder => shape.rowStyle == AppRowStyle.elevated || shape.borderWidth == 0
      ? null
      : Border.all(color: colours.border, width: shape.borderWidth);

  List<BoxShadow> get rowShadow => shape.rowStyle == AppRowStyle.elevated ? cardShadow : const [];

  /// ThemeData so unstyled Material widgets (AppBar, BottomNavigationBar,
  /// Divider, Chip) inherit the same tokens as the hand-built widgets.
  ThemeData toThemeData() {
    final ThemeData base =
        ThemeData(brightness: brightness, useMaterial3: false, fontFamily: type.family);
    final Color navBg = nav.background == 'surface' ? colours.surface : colours.bg;
    return base.copyWith(
      scaffoldBackgroundColor: colours.bg,
      cardColor: colours.surface,
      primaryColor: colours.primary,
      canvasColor: colours.bg,
      dividerColor: colours.border,
      appBarTheme: AppBarTheme(
        backgroundColor: Colors.transparent,
        elevation: 0,
        toolbarHeight: 56,
        iconTheme: IconThemeData(color: colours.primary, size: 22),
        titleTextStyle: text(type.appBar, colours.text),
      ),
      bottomNavigationBarTheme: BottomNavigationBarThemeData(
        backgroundColor: navBg,
        selectedItemColor: colours.primary,
        unselectedItemColor: colours.muted,
        elevation: 0,
        type: BottomNavigationBarType.fixed,
        selectedLabelStyle: text(type.nav, colours.primary),
        unselectedLabelStyle: text(type.nav, colours.muted),
        selectedIconTheme: IconThemeData(color: colours.primary),
        unselectedIconTheme: IconThemeData(color: colours.muted),
      ),
      dividerTheme: DividerThemeData(color: colours.border, thickness: shape.borderWidth, space: shape.borderWidth),
      textTheme: base.textTheme.apply(
        fontFamily: type.family,
        fontFamilyFallback: fontFallback,
        bodyColor: colours.text,
        displayColor: colours.text,
      ),
    );
  }
}

/// Puts the active tokens above the widget tree so any widget can read them.
class AppThemeScope extends InheritedWidget {
  const AppThemeScope({super.key, required this.tokens, required super.child});

  final AppThemeTokens tokens;

  static AppThemeTokens of(BuildContext context) {
    final AppThemeScope? scope = context.dependOnInheritedWidgetOfExactType<AppThemeScope>();
    if (scope != null) return scope.tokens;
    // خارج النطاق (اختبار بيفتح صفحة لوحدها، أو غلاف فوق MaterialApp):
    // نرجع «الأصلي» بدل ما نرمي.
    final Brightness brightness = Theme.of(context).brightness;
    return OriginalTheme.all[brightness]!;
  }

  @override
  bool updateShouldNotify(AppThemeScope oldWidget) => oldWidget.tokens != tokens;
}

extension AppThemeContext on BuildContext {
  AppThemeTokens get tokens => AppThemeScope.of(this);
}
