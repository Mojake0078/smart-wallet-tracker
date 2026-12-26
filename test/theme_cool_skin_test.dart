// الثيم الفاتح البارد (2.1.0) وكبسولة التاب النشط.
//
// الثيم الرابع: خلفية #F5F7FA من ملف التصميم وسطح أبيض، وباقي الألوان
// والتوكنز زي الفاتح الدافئ. والكبسولة: في 2.0.1 كانت تينت ١٤٪ من لون الهوية،
// وتباينها مع خلفية الشريط 1.21:1 — يعني الحالة النشطة كانت بتتعرف من اللون
// بس. الاختبار ده بيقيس الاتنين بنفس معادلة WCAG (زي card_edge_contrast_test).
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/app_colors.dart';
import 'package:smart_bank_tracker_egypt/app_theme.dart';
import 'package:smart_bank_tracker_egypt/money_format.dart';

double _channel(double c) =>
    c <= 0.03928 ? c / 12.92 : math.pow((c + 0.055) / 1.055, 2.4).toDouble();

double _luminance(Color c) =>
    0.2126 * _channel(c.r) + 0.7152 * _channel(c.g) + 0.0722 * _channel(c.b);

double _contrast(Color a, Color b) {
  final double la = _luminance(a);
  final double lb = _luminance(b);
  return (math.max(la, lb) + 0.05) / (math.min(la, lb) + 0.05);
}

/// الكبسولة ولون الهوية زي ما الشريط بيرسمهم: الخلفية من ثيم الشريط.
Future<(ActivePill, Color)> _pillAndBrand(
  WidgetTester tester,
  ThemeData theme,
) async {
  late ActivePill pill;
  late Color brand;
  await tester.pumpWidget(
    MaterialApp(
      theme: theme,
      home: Builder(
        builder: (BuildContext context) {
          pill = AppColors.activePill(context);
          brand = AppColors.brand(context);
          return const SizedBox.shrink();
        },
      ),
    ),
  );
  return (pill, brand);
}

Color _barColor(ThemeData theme) =>
    theme.bottomNavigationBarTheme.backgroundColor ??
    theme.colorScheme.surfaceContainerLow;

void main() {
  group('الثيم الفاتح البارد', () {
    test('خلفيته #F5F7FA وسطوحه بيضاء ووضعه فاتح', () {
      final ThemeData cool = AppTheme.cool();
      expect(cool.brightness, Brightness.light);
      expect(cool.scaffoldBackgroundColor, const Color(0xFFF5F7FA));
      expect(cool.colorScheme.surface, const Color(0xFFF5F7FA));
      expect(cool.colorScheme.surfaceContainerLow, const Color(0xFFFFFFFF));
      expect(cool.colorScheme.brightness, Brightness.light);
    });

    test('باقي التوكنز زي الفاتح الدافئ: الهوية والنص والخط', () {
      final ThemeData cool = AppTheme.cool();
      final ThemeData warm = AppTheme.light();
      expect(cool.colorScheme.primary, warm.colorScheme.primary);
      expect(cool.colorScheme.onSurface, warm.colorScheme.onSurface);
      expect(
        cool.colorScheme.onSurfaceVariant,
        warm.colorScheme.onSurfaceVariant,
      );
      expect(cool.colorScheme.error, warm.colorScheme.error);
      expect(cool.textTheme.bodyMedium?.fontFamily, AppTheme.fontFamily);
      expect(
        cool.textTheme.bodyMedium?.fontSize,
        warm.textTheme.bodyMedium?.fontSize,
      );
    });

    test('سطوحه باردة مش بيج دافي', () {
      final ThemeData cool = AppTheme.cool();
      final Color high = cool.colorScheme.surfaceContainerHigh;
      // في الدافئ السطح ده بيج (#EBE2D0): أحمره أعلى من أزرق. في البارد
      // اللون بارد: أزرق أعلى من أحمر.
      expect(high.b, greaterThan(high.r));
      expect(
        cool.colorScheme.surfaceContainerHigh,
        isNot(AppTheme.light().colorScheme.surfaceContainerHigh),
      );
    });
  });

  group('كبسولة التاب النشط', () {
    testWidgets('في الفاتح الدافئ تباينها مع الشريط ٣:١ على الأقل', (
      WidgetTester tester,
    ) async {
      final ThemeData theme = AppTheme.light();
      final (ActivePill pill, Color _) = await _pillAndBrand(tester, theme);
      final Color bar = _barColor(theme);
      final double ratio = _contrast(pill.fill, bar);
      expect(
        ratio,
        greaterThanOrEqualTo(3.0),
        reason:
            'الكبسولة ${pill.fill.toString()} على الشريط '
            '${bar.toString()} = ${ratio.toStringAsFixed(2)}:1',
      );
      // والأيقونة فوقها لازم تقرا كمان (الحد 3:1 لغير النص).
      expect(_contrast(pill.ink, pill.fill), greaterThanOrEqualTo(3.0));
      expect(pill.ink, Colors.white);
    });

    testWidgets('في الفاتح البارد كمان ٣:١ مع الشريط', (
      WidgetTester tester,
    ) async {
      final ThemeData theme = AppTheme.cool();
      final (ActivePill pill, Color _) = await _pillAndBrand(tester, theme);
      final double ratio = _contrast(pill.fill, _barColor(theme));
      expect(
        ratio,
        greaterThanOrEqualTo(3.0),
        reason: 'البارد: ${ratio.toStringAsFixed(2)}:1',
      );
      expect(_contrast(pill.ink, pill.fill), greaterThanOrEqualTo(3.0));
    });

    testWidgets('تينت 2.0.1 (١٤٪) كان أقل من ٣:١ — ده اللي اتصلّح', (
      WidgetTester tester,
    ) async {
      final ThemeData theme = AppTheme.light();
      final Color bar = _barColor(theme);
      final (ActivePill _, Color brand) = await _pillAndBrand(tester, theme);
      final Color old = Color.alphaBlend(brand.withValues(alpha: 0.14), bar);
      expect(_contrast(old, bar), lessThan(3.0));
    });

    for (final String name in <String>['dark', 'navy']) {
      testWidgets(
        'الغامق والكحلي زي 2.0.1: تينت ١٤٪ وأيقونة بلون الهوية ($name)',
        (WidgetTester tester) async {
          final ThemeData theme = name == 'navy'
              ? AppTheme.navy()
              : AppTheme.dark();
          final (ActivePill pill, Color brand) = await _pillAndBrand(
            tester,
            theme,
          );
          expect(pill.ink, brand);
          expect(pill.fill.a, closeTo(0.14, 0.001));
          expect(pill.fill.r, closeTo(brand.r, 0.001));
        },
      );
    }
  });

  group('MoneyText.smallUnit', () {
    testWidgets('الوحدة بتتصغّر ٥٥٪ والرقم ما بيتغيّرش', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: MoneyText(
              '1,234.00 ج.م',
              smallUnit: true,
              style: TextStyle(fontSize: 20),
            ),
          ),
        ),
      );
      final Text text = tester.widget<Text>(find.byType(Text));
      final TextSpan span = text.textSpan! as TextSpan;
      final List<InlineSpan> parts = span.children!;
      expect(parts.length, 2);
      expect((parts[0] as TextSpan).text, '1,234.00');
      expect((parts[1] as TextSpan).text, ' ج.م');
      expect((parts[1] as TextSpan).style!.fontSize, closeTo(11, 0.001));
      expect((parts[1] as TextSpan).style!.color!.a, closeTo(0.75, 0.01));
      // الخط والأرقام الثابتة زي ما هما على النص كله.
      expect(text.style!.fontFamily, kMoneyFontFamily);
    });

    testWidgets('من غير smallUnit النص زي ما هو', (WidgetTester tester) async {
      await tester.pumpWidget(
        const MaterialApp(home: Scaffold(body: MoneyText('1,234.00 ج.م'))),
      );
      final Text text = tester.widget<Text>(find.byType(Text));
      expect(text.data, '1,234.00 ج.م');
      expect(text.textSpan, isNull);
    });

    test('شاشة التحليلات هي اللي بتستعمله، والرئيسية لأ', () {
      // الحصر مقصود: التحليلات بس (ملخص الفترة + التفصيل + الكارت). لو حد
      // رجّعها نص واحد في أي مكان منهم، الاختبار ده بيمسكه.
      final String analytics = File('lib/analytics_breakdown.dart')
          .readAsStringSync();
      expect('smallUnit: true'.allMatches(analytics).length, 3);
      // كارت ملخّص الفترة اتقال من main.dart في بند ٥٦ مرحلة ٧، فالحصر
      // بقى على ملف الكارت نفسه بدل main.dart.
      final String card = File('lib/period_summary_card.dart')
          .readAsStringSync();
      expect(card.contains('smallUnit: true'), isTrue);
    });

    testWidgets('نص من غير وحدة ما بيتقسمش', (WidgetTester tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(body: MoneyText('1,234.00', smallUnit: true)),
        ),
      );
      final Text text = tester.widget<Text>(find.byType(Text));
      expect(text.data, '1,234.00');
    });
  });
}
