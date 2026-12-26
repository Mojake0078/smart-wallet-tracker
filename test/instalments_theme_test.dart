// شاشة الأقساط بتاخد ألوانها من الثيم (بند ١) والسويتش باين في التلات ثيمات
// (بند ٣). قبل 2.0.1 الشاشة كانت شايلة بالتة غامقة ثابتة، فكانت بتفضل غامقة
// في الثيم الفاتح — الاختبار ده بيمنع الرجوع.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/app_theme.dart';
import 'package:smart_bank_tracker_egypt/instalments.dart';
import 'package:smart_bank_tracker_egypt/instalments_page.dart';

/// نسبة التباين (WCAG): من 1 (متطابقين) لـ21 (أسود على أبيض).
double _contrast(Color a, Color b) {
  final double la = a.computeLuminance();
  final double lb = b.computeLuminance();
  final double hi = la > lb ? la : lb;
  final double lo = la > lb ? lb : la;
  return (hi + 0.05) / (lo + 0.05);
}

InstalmentPlan _plan() => InstalmentPlan(
  id: 1,
  providerName: 'فاليو — أجهزة منزلية',
  providerMark: 'V',
  monthlyAmount: 1250,
  instalmentCount: 18,
  paidCount: 7,
  startDate: DateTime(2026, 6, 10),
  purchasePrice: 22500,
  downPayment: 2500,
  colorIndex: 0,
);

Widget _page(ThemeData theme) => MaterialApp(
  theme: theme,
  home: InstalmentsPage(
    plans: <InstalmentPlan>[_plan()],
    subscriptions: const <InstSubscription>[],
    onReload: () async => <InstalmentPlan>[_plan()],
    onRecordPayment: (int id) async => true,
    onSetPlanReminder: (int id, bool enabled) async {},
    onSetSubscriptionEnabled: (int id, bool enabled) async {},
    onAddPlan: (NewPlanRequest request) async {},
    loadPayments: (int id) async => <Map<String, dynamic>>[],
    now: DateTime(2026, 12, 20),
  ),
);

void main() {
  final Map<String, ThemeData> themes = <String, ThemeData>{
    'الفاتح': AppTheme.light(),
    'الغامق': AppTheme.dark(),
    'الكحلي': AppTheme.navy(),
  };

  themes.forEach((String name, ThemeData theme) {
    testWidgets('شاشة الأقساط في الثيم $name: الخلفية والنص من الثيم', (
      WidgetTester tester,
    ) async {
      tester.view.physicalSize = const Size(1600, 2400);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(_page(theme));
      await tester.pumpAndSettle();

      // البالتة اتملت من الثيم مش من قيم ثابتة.
      expect(InstTokens.bg, theme.colorScheme.surface, reason: name);
      expect(
        InstTokens.surface,
        theme.colorScheme.surfaceContainerLow,
        reason: name,
      );
      expect(InstTokens.text, theme.colorScheme.onSurface, reason: name);
      expect(InstTokens.green, theme.colorScheme.primary, reason: name);

      // والشاشة نفسها بترسم بالخلفية دي (كانت غامقة في التلاتة).
      final Scaffold scaffold = tester.widget<Scaffold>(
        find.byType(Scaffold).first,
      );
      expect(scaffold.backgroundColor, theme.colorScheme.surface, reason: name);

      // النص فوق الخلفية مقروء في التلاتة.
      expect(
        _contrast(InstTokens.text, InstTokens.bg),
        greaterThan(4.5),
        reason: 'النص الأساسي $name',
      );
      expect(
        _contrast(InstTokens.muted, InstTokens.bg),
        greaterThan(4.5),
        reason: 'النص الثانوي $name',
      );
      expect(
        _contrast(InstTokens.onPrimary, InstTokens.green),
        greaterThan(4.5),
        reason: 'النص فوق لون الحركة $name',
      );
    });

    test('السويتش في الثيم $name: النوب باين في الحالتين', () {
      final SwitchThemeData sw = theme.switchTheme;
      final Color thumbOn = sw.thumbColor!.resolve(<WidgetState>{
        WidgetState.selected,
      })!;
      final Color trackOn = sw.trackColor!.resolve(<WidgetState>{
        WidgetState.selected,
      })!;
      final Color thumbOff = sw.thumbColor!.resolve(<WidgetState>{})!;
      final Color trackOff = sw.trackColor!.resolve(<WidgetState>{})!;
      expect(
        _contrast(thumbOn, trackOn),
        greaterThan(3.0),
        reason: 'النوب شغال $name',
      );
      expect(
        _contrast(thumbOff, trackOff),
        greaterThan(1.5),
        reason: 'النوب مطفي $name',
      );
      // نفس الشكل: نفس ألوان الثيم في التلاتة، مفيش لون مكتوب في الشاشة.
      expect(trackOn, theme.colorScheme.primary, reason: name);
      expect(thumbOn, theme.colorScheme.onPrimary, reason: name);
    });
  });
}
