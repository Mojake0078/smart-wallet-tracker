// تباين توكنز 2.0.0 بالأرقام: نص عادي 4.5:1 على الأقل في الثيمات الثلاثة.
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/app_theme.dart';
import 'package:smart_bank_tracker_egypt/design_tokens.dart';

double _lum(Color c) {
  double f(double v) =>
      v <= 0.03928 ? v / 12.92 : math.pow((v + 0.055) / 1.055, 2.4).toDouble();
  return 0.2126 * f(c.r) + 0.7152 * f(c.g) + 0.0722 * f(c.b);
}

double contrast(Color a, Color b) {
  final double la = _lum(a);
  final double lb = _lum(b);
  final double hi = math.max(la, lb);
  final double lo = math.min(la, lb);
  return (hi + 0.05) / (lo + 0.05);
}

void main() {
  test('درجتا النص الأغمق في الفاتح فوق 4.5:1', () {
    for (final Color bg in <Color>[
      AppTheme.lightBackground,
      AppTheme.lightCard,
    ]) {
      expect(contrast(const Color(0xFF0B7C56), bg), greaterThan(4.5));
      expect(contrast(DesignTokens.light.gold, bg), greaterThan(4.5));
      expect(contrast(DesignTokens.light.chartIncome, bg), greaterThan(4.5));
    }
  });

  test('كل نص فوق البطل مقروء على طرفي التدرج في الثيمات الثلاثة', () {
    for (final DesignTokens t in <DesignTokens>[
      DesignTokens.light,
      DesignTokens.dark,
      DesignTokens.navy,
    ]) {
      for (final Color fg in <Color>[
        t.onHero,
        t.onHeroMuted,
        t.onHeroGold,
        t.onHeroIncome,
        t.onHeroExpense,
      ]) {
        expect(contrast(fg, t.hero), greaterThan(4.5));
        expect(contrast(fg, t.heroEnd), greaterThan(4.5));
      }
    }
  });

  test('أزواج primary وsecondary والمراجعة فوق 4.5:1', () {
    for (final ThemeData theme in <ThemeData>[
      AppTheme.light(),
      AppTheme.dark(),
      AppTheme.navy(),
    ]) {
      final ColorScheme s = theme.colorScheme;
      expect(contrast(s.onPrimary, s.primary), greaterThan(4.5));
      expect(contrast(s.onSecondary, s.secondary), greaterThan(4.5));
      final DesignTokens t = theme.extension<DesignTokens>()!;
      expect(contrast(t.gold, t.reviewSurface), greaterThan(4.5));
      expect(contrast(s.onSurface, t.reviewSurface), greaterThan(4.5));
    }
  });

  test('الثيمات الثلاثة شايلة التوكنز وزوايا الكارت 24', () {
    for (final ThemeData theme in <ThemeData>[
      AppTheme.light(),
      AppTheme.dark(),
      AppTheme.navy(),
    ]) {
      expect(theme.extension<DesignTokens>(), isNotNull);
      final RoundedRectangleBorder shape =
          theme.cardTheme.shape! as RoundedRectangleBorder;
      expect(shape.borderRadius, BorderRadius.circular(AppRadius.card));
    }
    expect(AppTheme.light().scaffoldBackgroundColor,
        const Color(0xFFF7F3EC));
    expect(AppTheme.dark().scaffoldBackgroundColor,
        const Color(0xFF0B1315));
    expect(AppTheme.navy().scaffoldBackgroundColor, NavyPalette.page);
  });
}
