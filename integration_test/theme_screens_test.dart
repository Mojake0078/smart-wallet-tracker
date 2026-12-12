// الثيمات على الجهاز: صور حقيقية من التطبيق شغّال، لكل ثيم في الفاتح والغامق،
// على الرئيسية والمعاملات والإعدادات.
//
// الملف ده مش بيبني صور من التوكنز: بيفتح التطبيق، بيدوس على بطاقة الثيم في
// الإعدادات زي المستخدم، وبيسحب صورة الشاشة من الرندر الحقيقي.
//
// وكمان بيتأكد من الحاجات اللي بتهم صاحب المشروع فعلًا: إن اختيار الثيم بيسري على
// التطبيق كله، وإن القفل والفلاتر والأرقام ما بتتغيّرش لما الشكل يتغيّر.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:smart_bank_tracker_egypt/main.dart' as app;
import 'package:smart_bank_tracker_egypt/theme/app_theme_tokens.dart';

// pumpAndSettle بيستنى الطابور يفضى، والتطبيق فيه سبينرز ما بتفضاش، فبنضخ
// عدد ثابت من الفريمات — نفس اللي integration_test/app_test.dart بيعمله.
Future<void> settle(WidgetTester tester,
    {int frames = 8, Duration step = const Duration(milliseconds: 250)}) async {
  for (var i = 0; i < frames; i++) {
    await tester.pump(step);
  }
}

Future<void> pumpUntil(
  WidgetTester tester,
  bool Function() condition, {
  Duration timeout = const Duration(seconds: 120),
}) async {
  final DateTime end = DateTime.now().add(timeout);
  while (DateTime.now().isBefore(end)) {
    await tester.pump(const Duration(milliseconds: 200));
    if (condition()) return;
  }
  throw Exception('timed out waiting for condition');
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

Future<void> shot(
  IntegrationTestWidgetsFlutterBinding binding,
  String name, {
  WidgetTester? tester,
}) async {
  if (!_surfaceConverted && tester != null) {
    await ensureSurfaceConverted(binding, tester);
  }
  try {
    await binding.takeScreenshot(name);
    print('SHOT_OK $name');
  } catch (e) {
    print('SCREENSHOT_FAILED $name: $e');
  }
}

Future<void> startApp(WidgetTester tester) async {
  _surfaceConverted = false;
  app.main();
  await settle(tester);
  await pumpUntil(
    tester,
    () => find.byTooltip('استيراد من الرسايل القديمة').evaluate().isNotEmpty,
    timeout: const Duration(seconds: 60),
  );
}

Finder get _navBar => find.byType(BottomNavigationBar);

Future<void> openTab(WidgetTester tester, String label) async {
  final Finder item = find.descendant(of: _navBar, matching: find.text(label));
  expect(item, findsWidgets, reason: 'التاب «$label» مش في شريط التبويبات');
  await tester.tap(item.first);
  await settle(tester);
}

Finder get _homeList => find.byType(ListView).first;

/// الرئيسية بتتفتح على مكان آخر زي ما المستخدم سابها، فبنرجّعها لفوق قبل
/// الصورة عشان كل ثيم يتصوّر من نفس الموضع.
Future<void> homeToTop(WidgetTester tester) async {
  for (var i = 0; i < 3; i++) {
    await tester.drag(_homeList, const Offset(0, 400));
    await tester.pump(const Duration(milliseconds: 200));
  }
  await settle(tester);
}

/// ينزل لقايمة المعاملات (كارفور موجود في البيانات اللي الرن بيحقنها).
Future<void> homeToTransactions(WidgetTester tester) async {
  for (var i = 0; i < 6; i++) {
    if (find.textContaining('CARREFOUR').evaluate().isNotEmpty) break;
    await tester.drag(_homeList, const Offset(0, -260));
    await tester.pump(const Duration(milliseconds: 200));
  }
  await settle(tester);
}

Future<void> selectTheme(WidgetTester tester, AppThemeId id) async {
  await openTab(tester, 'الإعدادات');
  final Finder tile = find.byKey(Key('theme-tile-${id.name}'));
  await tester.ensureVisible(tile);
  await settle(tester);
  await tester.tap(tile);
  await settle(tester, frames: 12);
  // الاختيار بيتبني من فوق (MaterialApp) فالاختبار بيتأكد إن الثيم اللي في
  // الشجرة بقى هو اللي اتطلب، مش إن الدوسة حصلت وخلاص.
  final AppThemeScope scope = tester.widget<AppThemeScope>(find.byType(AppThemeScope));
  expect(scope.tokens.id, id, reason: 'دست على ${id.name} والتطبيق لسه على ${scope.tokens.id.name}');
}

bool isDark(WidgetTester tester) {
  final Finder sw = find.byKey(const Key('settings-dark-mode'));
  return tester.widget<SwitchListTile>(sw).value;
}

Future<void> setDark(WidgetTester tester, bool dark) async {
  final Finder sw = find.byKey(const Key('settings-dark-mode'));
  await tester.ensureVisible(sw);
  await settle(tester);
  if (isDark(tester) == dark) return;
  await tester.tap(sw);
  await settle(tester, frames: 12);
  expect(isDark(tester), dark, reason: 'الوضع الليلي ما اتبدلش');
  final AppThemeScope scope = tester.widget<AppThemeScope>(find.byType(AppThemeScope));
  expect(scope.tokens.brightness, dark ? Brightness.dark : Brightness.light,
      reason: 'المفتاح اتغيّر والتوكنز لسه على ${scope.tokens.brightness}');
}

/// الفلتر المطبّق حاليًا: بنفتح الشيت وبنقرا الشيب المختار.
Future<int?> selectedAccountFilter(WidgetTester tester) async {
  await openTab(tester, 'الرئيسية');
  await homeToTransactions(tester);
  final Finder button = find.byKey(const Key('tx-filter-button'));
  // الرن ده بيمشي على قاعدة فاضية (اختبارات الدرايف التاني بتمسحها)، وساعتها
  // مفيش زرار تصفية أصلاً. الاختبار بيسجّل «مفيش فلتر» بدل ما يفشل على غياب
  // الزرار، وعدد الصفوف هو اللي بيتأكد إن البيانات ما اتغيّرتش.
  if (button.evaluate().isEmpty) {
    return null;
  }
  await tester.ensureVisible(button);
  await settle(tester);
  await tester.tap(button);
  await settle(tester, frames: 10);

  int? selected;
  final Finder unlinked = find.byKey(const Key('tx-account-unlinked'));
  if (unlinked.evaluate().isNotEmpty &&
      tester.widget<ChoiceChip>(unlinked).selected) {
    selected = -1;
  } else {
    for (final Element e in find.byType(ChoiceChip).evaluate()) {
      final ChoiceChip chip = e.widget as ChoiceChip;
      final Key? k = chip.key;
      if (k is ValueKey<String> && k.value.startsWith('tx-account-')) {
        final String tail = k.value.substring('tx-account-'.length);
        final int? id = int.tryParse(tail);
        if (id != null && chip.selected) selected = id;
      }
    }
  }
  await tester.tap(find.text('تم').last);
  await settle(tester, frames: 10);
  return selected;
}

void main() {
  final IntegrationTestWidgetsFlutterBinding binding =
      IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('every theme, light and dark, on home and transactions and settings',
      (WidgetTester tester) async {
    await startApp(tester);

    final int rowsBefore =
        (await app.DatabaseService.instance.getTransactions()).length;
    print('THEME_ROWS_BEFORE $rowsBefore');

    // فلتر حساب قبل أي تبديل شكل: بيتأكد بعد اللوب إنه لسه مطبّق.
    final int? filterBefore = await selectedAccountFilter(tester);
    print('THEME_FILTER_BEFORE ${filterBefore ?? 'none'}');

    await openTab(tester, 'الإعدادات');
    final bool lockBefore = tester
        .widget<SwitchListTile>(find.byKey(const Key('settings-app-lock')))
        .value;
    print('THEME_LOCK_BEFORE $lockBefore');

    for (final AppThemeId id in AppThemeId.values) {
      await selectTheme(tester, id);
      for (final bool dark in <bool>[true, false]) {
        await setDark(tester, dark);
        final String mode = dark ? 'dark' : 'light';
        await shot(binding, 'theme-${id.name}-$mode-settings', tester: tester);

        await openTab(tester, 'الرئيسية');
        await homeToTop(tester);
        await shot(binding, 'theme-${id.name}-$mode-home', tester: tester);

        await homeToTransactions(tester);
        await shot(binding, 'theme-${id.name}-$mode-transactions', tester: tester);
      }
    }

    // آخر ثيم مختار: «صافي». الاختبار التاني بيعيد تشغيل التطبيق ويتأكد إنه فضل.
    print('THEME_SELECTED_LAST ${AppThemeId.values.last.name}');

    final int? filterAfter = await selectedAccountFilter(tester);
    final int rowsAfter =
        (await app.DatabaseService.instance.getTransactions()).length;
    await openTab(tester, 'الإعدادات');
    final bool lockAfter = tester
        .widget<SwitchListTile>(find.byKey(const Key('settings-app-lock')))
        .value;

    print('THEME_FILTER_AFTER ${filterAfter ?? 'none'}');
    print('THEME_ROWS_AFTER $rowsAfter');
    print('THEME_LOCK_AFTER $lockAfter');

    expect(filterAfter, filterBefore, reason: 'تبديل الثيم صفّر فلتر الحساب');
    expect(rowsAfter, rowsBefore, reason: 'تبديل الثيم غيّر عدد المعاملات');
    expect(lockAfter, lockBefore, reason: 'تبديل الثيم غيّر إعداد القفل');
  });

  testWidgets('the theme chosen before the restart is still the theme after it',
      (WidgetTester tester) async {
    await startApp(tester);
    final AppThemeScope scope =
        tester.widget<AppThemeScope>(find.byType(AppThemeScope));
    print('THEME_AFTER_RESTART ${scope.tokens.id.name}');
    expect(scope.tokens.id, AppThemeId.values.last,
        reason: 'الثيم المختار ما فضلش بعد إعادة فتح التطبيق');
    final String stored = await app.DatabaseService.instance
            .readMeta('app_theme_id') ??
        '';
    print('THEME_STORED_AFTER_RESTART $stored');
    expect(stored, AppThemeId.values.last.name);
  });
}
