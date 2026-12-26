// حد الكارت لازم يبان: لون الكارت نفسه ولون الصفحة وراه قريبين جدًا في
// التلات ثيمات (1.08 في الغامق، 1.17 في الفاتح، 1.17 في الكحلي)، فالكارت
// من غير حد بيبان ملزوق في الصفحة. الاختبار ده بيقيس الفرق بنفس معادلة
// التباين (WCAG relative luminance) وبيتأكد إنه 1.2 على الأقل في التلاتة.
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/app_theme.dart';

double _channel(double c) =>
    c <= 0.03928 ? c / 12.92 : math.pow((c + 0.055) / 1.055, 2.4).toDouble();

double _luminance(Color c) =>
    0.2126 * _channel(c.r) + 0.7152 * _channel(c.g) + 0.0722 * _channel(c.b);

/// نسبة التباين بين لونين، من 1 (متطابقين) لـ21 (أسود على أبيض).
double contrastRatio(Color a, Color b) {
  final double la = _luminance(a);
  final double lb = _luminance(b);
  final double hi = math.max(la, lb);
  final double lo = math.min(la, lb);
  return (hi + 0.05) / (lo + 0.05);
}

void main() {
  final Map<String, ThemeData> themes = <String, ThemeData>{
    'light': AppTheme.light(),
    'cool': AppTheme.cool(),
    'dark': AppTheme.dark(),
    'navy': AppTheme.navy(),
  };

  for (final MapEntry<String, ThemeData> entry in themes.entries) {
    test(
      'card edge reaches 1.2:1 against the page in the ${entry.key} theme',
      () {
        final ThemeData theme = entry.value;
        final Color page = theme.scaffoldBackgroundColor;
        final Color edge = theme.colorScheme.outlineVariant;
        final double ratio = contrastRatio(page, edge);
        expect(
          ratio,
          greaterThanOrEqualTo(1.2),
          reason:
              '${entry.key}: outlineVariant ${edge.toString()} على '
              'الصفحة ${page.toString()} = ${ratio.toStringAsFixed(3)}:1',
        );
      },
    );
  }

  test(
    'the card fill alone stays under 1.2:1 — that is why the edge exists',
    () {
      // لو الفيل نفسه بقى كفاية يوم من الأيام، الحد يبقى مش لازم؛ الاختبار ده
      // بيسجّل الحالة الحالية بدل ما يسيبها حاجة مخفية.
      for (final MapEntry<String, ThemeData> entry in themes.entries) {
        final ThemeData theme = entry.value;
        final double ratio = contrastRatio(
          theme.scaffoldBackgroundColor,
          theme.colorScheme.surfaceContainerLow,
        );
        expect(
          ratio,
          lessThan(1.2),
          reason: '${entry.key}: الفيل وصل ${ratio.toStringAsFixed(3)}:1',
        );
      }
    },
  );
}
