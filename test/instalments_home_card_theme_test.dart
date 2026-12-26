import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/app_theme.dart';
import 'package:smart_bank_tracker_egypt/instalments.dart';
import 'package:smart_bank_tracker_egypt/instalments_page.dart';

/// كارت «الاشتراكات والأقساط» في الرئيسية بيقرا ألوانه من `InstTokens`، وهي
/// قيم ثابتة بتتكتب من `InstTokens.apply(context)`. الكارت مكانش بينادي
/// apply، فكان بيورث بالتة آخر شاشة نادت عليها — يعني لونه كان بيعتمد على
/// ترتيب الزيارة مش على الثيم:
///   رن 51767147296: الفاتح طلع شريط غامق (البالتة الافتراضية)، البارد طلع
///   كارت دافي #FFFDF8 من تمريرة الفاتح اللي قبله، والغامق طلع كارت أبيض.
/// الاختبار بيلف على الأربع ثيمات وبيتأكد إن الكارت بياخد ألوان ثيمه هو.
void main() {
  final Map<String, ThemeData> themes = <String, ThemeData>{
    'light': AppTheme.light(),
    'cool': AppTheme.cool(),
    'dark': AppTheme.dark(),
    'navy': AppTheme.navy(),
  };

  // الترتيب مقصود: كل تمريرة بعد تمريرة تانية، عشان نمسك البالتة الوراثية.
  const List<String> order = <String>['dark', 'light', 'navy', 'cool'];

  for (final String name in order) {
    testWidgets('كارت الأقساط في الرئيسية بياخد ألوان ثيم $name', (
      WidgetTester tester,
    ) async {
      final ThemeData theme = themes[name]!;
      await tester.pumpWidget(
        MaterialApp(
          theme: theme,
          home: Scaffold(
            body: InstalmentsHomeCard(
              plans: const <InstalmentPlan>[],
              onTap: () {},
            ),
          ),
        ),
      );

      final Container box = tester.widget<Container>(
        find.descendant(
          of: find.byKey(const Key('inst-home-empty')),
          matching: find.byType(Container),
        ),
      );
      final BoxDecoration decoration = box.decoration! as BoxDecoration;
      expect(
        decoration.color,
        theme.colorScheme.surfaceContainerLow,
        reason: '$name: الكارت مش بلون سطح الثيم',
      );
      expect(
        (decoration.border! as Border).top.color,
        theme.colorScheme.outlineVariant,
      );

      final Text label = tester.widget<Text>(
        find.text('الاشتراكات والأقساط · ابدأ أول خطة'),
      );
      expect(
        label.style!.color,
        theme.colorScheme.onSurface,
        reason: '$name: نص الكارت مش بلون نص الثيم',
      );
    });
  }
}
