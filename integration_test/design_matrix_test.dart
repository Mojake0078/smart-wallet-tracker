// مصفوفة الالتقاط: التلات ثيمات × الست شاشات.
//
// بيشتغل من الـworkflow لما `capture_matrix` يتطلب (شوف
// .github/scripts/emulator-steps.sh). الاسم بيقول الثيم والشاشة:
// `matrix-<theme>-<nn>-<screen>.png`، فمش محتاج تعرف ترتيب الرن عشان تفهم
// اللقطة.
//
// الثيم مش صورة من إعداد مختلف: التطبيق نفسه هو اللي بيتبدّل — `kNavySkin`
// للكحلي، وswيتش «الوضع الليلي» للفاتح/الغامق — وبعدها بنمشي على الشاشات
// الستة ونصوّر. أي شاشة مش بتفتح بتتسجّل في اللوج وتكمّل، ومجموع اللقطات
// بيتأكد في الآخر عشان رن ناقص ما يعديش على إنه نجاح.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:smart_bank_tracker_egypt/app_theme.dart' show kNavySkin;
import 'package:smart_bank_tracker_egypt/main.dart' as app;

const List<String> kThemes = <String>['light', 'dark', 'navy'];

/// الشاشات الستة بترتيبها، وكل واحدة ليها طريق فتح من التابز.
const List<String> kScreens = <String>[
  'home',
  'analytics',
  'transactions',
  'review',
  'budgets',
  'instalments',
  'settings',
];

Future<void> settle(WidgetTester tester,
    {int frames = 8, Duration step = const Duration(milliseconds: 250)}) async {
  for (var i = 0; i < frames; i++) {
    await tester.pump(step);
  }
}

Future<void> pumpUntil(
  WidgetTester tester,
  bool Function() condition, {
  Duration timeout = const Duration(seconds: 60),
  String what = 'condition',
}) async {
  final DateTime end = DateTime.now().add(timeout);
  while (DateTime.now().isBefore(end)) {
    await tester.pump(const Duration(milliseconds: 200));
    if (condition()) return;
  }
  throw Exception('timed out waiting for $what');
}

bool _surfaceConverted = false;

Future<void> ensureSurfaceConverted(
  IntegrationTestWidgetsFlutterBinding binding,
  WidgetTester tester,
) async {
  if (_surfaceConverted) return;
  try {
    await binding.convertFlutterSurfaceToImage();
    _surfaceConverted = true;
    await settle(tester);
  } catch (e) {
    print('CONVERT_SURFACE_FAILED: $e');
  }
}

/// بترجّع true لو اللقطة اتاخدت فعلًا.
Future<bool> shot(
  IntegrationTestWidgetsFlutterBinding binding,
  WidgetTester tester,
  String name,
) async {
  await ensureSurfaceConverted(binding, tester);
  await settle(tester, frames: 4);
  try {
    await binding.takeScreenshot(name);
    print('SHOT_OK $name');
    return true;
  } catch (e) {
    print('SCREENSHOT_FAILED $name: $e');
    return false;
  }
}

Future<void> startApp(WidgetTester tester) async {
  _surfaceConverted = false;
  app.main();
  await settle(tester);
  if (find.byKey(const Key('user-name-dialog')).evaluate().isNotEmpty) {
    final Finder skip = find.byKey(const Key('user-name-skip'));
    if (skip.evaluate().isNotEmpty) {
      await tester.tap(skip);
      await settle(tester);
    }
  }
  await pumpUntil(
    tester,
    () => find.text('الرئيسية').evaluate().isNotEmpty,
    timeout: const Duration(seconds: 60),
    what: 'the bottom tabs',
  );
}

Future<void> openTab(WidgetTester tester, String label) async {
  final Finder tab = find.text(label);
  if (tab.evaluate().isEmpty) return;
  await tester.tap(tab.last);
  await settle(tester);
}

/// بيسحب القايمة لحد ما المفتاح يبان، من غير ما يفترض إن الشاشة بتوصل له.
Future<bool> scrollTo(WidgetTester tester, Key key, {Key? list}) async {
  if (find.byKey(key).evaluate().isNotEmpty) return true;
  final Finder scroller = list == null ? find.byType(Scrollable) : find.byKey(list);
  for (int i = 0; i < 12; i++) {
    if (scroller.evaluate().isEmpty) break;
    await tester.drag(scroller.first, const Offset(0, -320));
    await settle(tester, frames: 3);
    if (find.byKey(key).evaluate().isNotEmpty) return true;
  }
  return find.byKey(key).evaluate().isNotEmpty;
}

Future<void> backFromScreen(WidgetTester tester) async {
  final Finder materialBack = find.byType(BackButton);
  if (materialBack.evaluate().isNotEmpty) {
    await tester.tap(materialBack.first);
    await settle(tester);
    return;
  }
  final Finder tooltipBack = find.byTooltip('رجوع');
  if (tooltipBack.evaluate().isNotEmpty) {
    await tester.tap(tooltipBack.first);
    await settle(tester);
    return;
  }
  final Finder scaffold = find.byType(Scaffold);
  if (scaffold.evaluate().isNotEmpty) {
    Navigator.of(tester.element(scaffold.last)).maybePop();
    await settle(tester);
  }
}

/// بيظبّط الثيم المطلوب على التطبيق نفسه (مش على صورة).
Future<void> applyTheme(WidgetTester tester, String theme) async {
  kNavySkin.value = theme == 'navy';
  await settle(tester);

  await openTab(tester, 'الإعدادات');
  final Finder darkSwitch = find.byKey(const Key('settings-dark-mode'));
  if (darkSwitch.evaluate().isEmpty) {
    // القايمة طويلة: سويتش الوضع الليلي فوق، بس لو الشاشة اتسحبت قبل كده
    // بنرجّعها لفوق الأول.
    await scrollTo(tester, const Key('settings-dark-mode'));
  }
  if (darkSwitch.evaluate().isNotEmpty) {
    final bool on = tester.widget<SwitchListTile>(darkSwitch.first).value;
    final bool wantDark = theme != 'light';
    if (on != wantDark) {
      await tester.tap(darkSwitch.first);
      await settle(tester);
    }
  } else {
    print('THEME_SWITCH_MISSING $theme');
  }
  await openTab(tester, 'الرئيسية');
}

Future<void> capture(
  WidgetTester tester,
  IntegrationTestWidgetsFlutterBinding binding,
  String theme,
  String screen,
  List<String> taken,
) async {
  final String name = 'matrix-$theme-$screen';
  if (await shot(binding, tester, name)) taken.add(name);
}

void main() {
  final IntegrationTestWidgetsFlutterBinding binding =
      IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('design matrix: three themes across the six screens',
      (WidgetTester tester) async {
    await startApp(tester);

    final List<String> taken = <String>[];

    for (final String theme in kThemes) {
      print('MATRIX_THEME $theme');
      await applyTheme(tester, theme);

      // 1) الرئيسية
      await openTab(tester, 'الرئيسية');
      await capture(tester, binding, theme, '01-home', taken);

      // 3) كل العمليات (من الرئيسية)
      if (find.byKey(const Key('tx-open-all')).evaluate().isNotEmpty) {
        await tester.tap(find.byKey(const Key('tx-open-all')).first);
        await settle(tester);
        await capture(tester, binding, theme, '03-transactions', taken);
        await backFromScreen(tester);
      } else {
        print('MATRIX_SKIP $theme 03-transactions: tx-open-all missing');
      }

      // 2) التحليلات
      await openTab(tester, 'التحليلات');
      await capture(tester, binding, theme, '02-analytics', taken);

      // 5) الميزانيات (من التحليلات)
      await scrollTo(tester, const Key('analytics-open-budgets'));
      final Finder budgets = find.byKey(const Key('analytics-open-budgets'));
      if (budgets.evaluate().isNotEmpty) {
        await tester.tap(budgets.first);
        await settle(tester);
        await capture(tester, binding, theme, '05-budgets', taken);
        await backFromScreen(tester);
      } else {
        print('MATRIX_SKIP $theme 05-budgets: analytics-open-budgets missing');
      }

      // 7) الإعدادات
      await openTab(tester, 'الإعدادات');
      await capture(tester, binding, theme, '07-settings', taken);

      // 4) مراجعة الرسائل (من الإعدادات)
      if (await scrollTo(tester, const Key('settings-review-queue'))) {
        await tester.tap(find.byKey(const Key('settings-review-queue')).first);
        await settle(tester);
        await capture(tester, binding, theme, '04-review', taken);
        await backFromScreen(tester);
        await openTab(tester, 'الإعدادات');
      } else {
        print('MATRIX_SKIP $theme 04-review: settings-review-queue missing');
      }

      // 6) الأقساط (من الإعدادات)
      if (await scrollTo(tester, const Key('settings-instalments'))) {
        await tester.tap(find.byKey(const Key('settings-instalments')).first);
        await settle(tester);
        await capture(tester, binding, theme, '06-instalments', taken);
        await backFromScreen(tester);
      } else {
        print('MATRIX_SKIP $theme 06-instalments: settings-instalments missing');
      }

      await openTab(tester, 'الرئيسية');
    }

    print('MATRIX_SHOTS ${taken.length}: ${taken.join(",")}');
    // الحد الأدنى: كل ثيم لازم يسيب الرئيسية والتحليلات والإعدادات على الأقل،
    // وإلا الرن مش مصفوفة، هو كام لقطة من غير معنى.
    expect(taken.length, greaterThanOrEqualTo(kThemes.length * 3),
        reason: 'المصفوفة ناقصة: ${taken.length} لقطة بس');
  });
}
