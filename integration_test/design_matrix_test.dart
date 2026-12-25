// مصفوفة الالتقاط: الأربع ثيمات × السبع شاشات (٢٨ لقطة).
//
// بيشتغل من الـworkflow لما `capture_matrix` يتطلب (شوف
// .github/scripts/emulator-steps.sh). الاسم بيقول الثيم والشاشة:
// `matrix-<theme>-<nn>-<screen>.png`، فمش محتاج تعرف ترتيب الرن عشان تفهم
// اللقطة.
//
// الثيم مش صورة من إعداد مختلف: التطبيق نفسه هو اللي بيتبدّل — `kNavySkin`
// للكحلي، `kCoolSkin` للفاتح البارد، وسويتش «الوضع الليلي» للفاتح/الغامق —
// وبعدها بنمشي على الشاشات
// السبعة ونصوّر. التنقّل بيتأكد من `currentIndex` بتاع الشريط السفلي، مش من
// نص على الشاشة، عشان عنوان التطبيق بيحمل نفس كلمة التبويب. أي شاشة مش بتفتح
// بتتسجّل في اللوج وتكمّل، ومجموع اللقطات بيتأكد في الآخر (28 = 4×7) عشان
// رن ناقص ما يعديش على إنه نجاح.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:smart_bank_tracker_egypt/app_theme.dart'
    show AppTheme, NavyPalette, kCoolSkin, kNavySkin;
import 'package:smart_bank_tracker_egypt/main.dart' as app;

const List<String> kThemes = <String>['light', 'cool', 'dark', 'navy'];

/// الشاشات السبعة بترتيبها.
const List<String> kScreens = <String>[
  '01-home',
  '02-analytics',
  '03-transactions',
  '04-review',
  '05-budgets',
  '06-instalments',
  '07-settings',
];

const List<String> kTabLabels = <String>['الرئيسية', 'التحليلات', 'الإعدادات'];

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

/// بصمة سريعة على البايتات: الاختبار نفسه بيقارن بيها اللقطات، مش عين اللي
/// بيفتح الصور.
String digestOf(List<int> bytes) {
  int hash = 0x811c9dc5;
  for (final int b in bytes) {
    hash ^= b;
    hash = (hash * 0x01000193) & 0xFFFFFFFF;
  }
  return '${hash.toRadixString(16).padLeft(8, "0")}-${bytes.length}';
}

/// بترجّع بايتات اللقطة، أو null لو ماخدتش.
///
/// التحويل بيتكرر قبل كل لقطة: على أندرويد `takeScreenshot` بعد تحويل واحد
/// بيرجّع الصورة اللي قبلها، فالرن الأول طلع فيه ٥ لقطات مكرّرة بالبايت.
Future<List<int>?> shot(
  IntegrationTestWidgetsFlutterBinding binding,
  WidgetTester tester,
  String name,
) async {
  await settle(tester, frames: 4);
  try {
    await binding.convertFlutterSurfaceToImage();
  } catch (e) {
    print('CONVERT_SURFACE_FAILED $name: $e');
  }
  await settle(tester, frames: 4);
  try {
    final List<int> bytes = await binding.takeScreenshot(name);
    print('SHOT_OK $name ${digestOf(bytes)}');
    return bytes;
  } catch (e) {
    print('SCREENSHOT_FAILED $name: $e');
    return null;
  }
}

Future<void> startApp(WidgetTester tester) async {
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
    () => find.byType(BottomNavigationBar).evaluate().isNotEmpty,
    timeout: const Duration(seconds: 60),
    what: 'the bottom tabs',
  );
  await dismissDialogs(tester);
}

/// حوار إذن قراءة الرسايل بيقف على أول فتح وبيغطي الشاشة كلها: أي دوسة أو
/// سحب بعده بيروح عليه، والصور بتطلع عليه هو. بنقوله «مش دلوقتي» وبنكمّل —
/// الصف في الرئيسية بيفضل يقول الحقيقة، فالحالة اللي بتتصوّر هي حالة التطبيق.
Future<void> dismissDialogs(WidgetTester tester) async {
  // الحوارين مش بيظهروا مع بعض: سؤال الإذن الأول، وبعده سؤال الاسم. فمش
  // كفاية إننا نشوف مفيش حوار دلوقتي — بنستنى فترة هادية (٤ فحوص متتالية
  // مفيهاش حوار) قبل ما نكمّل، وإلا التاني بيظهر بعد ما نسيب.
  // كيبورد الحوارات (حوار الاسم فيه خانة كتابة) بيفضل مفتوح بعد ما الحوار
  // يتقفل وبيغطّي شريط التابات، فدوسة التاب بتروح عليه — ده اللي كان بيخلّي
  // التمريرة الفاتحة تفشل بـTHEME_TAB_MISSING مع إن الشاشة سليمة.
  FocusManager.instance.primaryFocus?.unfocus();
  int quiet = 0;
  for (int i = 0; i < 40 && quiet < 4; i++) {
    final Finder notNow = find.byKey(const Key('sms-access-not-now'));
    if (notNow.evaluate().isNotEmpty) {
      await tester.tap(notNow.first, warnIfMissed: false);
      await settle(tester);
      quiet = 0;
      continue;
    }
    // شاشة «الجديد في هذا الإصدار» بتظهر أول فتح بعد تحديث النسخة، وبتقفل
    // الثيم على اللي في التخزين لما تتقفل — فلو ظهرت في نص المصفوفة بتبوّظ
    // تمريرة الغامق كلها (اللقطات تطلع فاتحة). بنقفلها بدري.
    final Finder whatsNew = find.byKey(const Key('whats-new-dismiss'));
    if (whatsNew.evaluate().isNotEmpty) {
      await tester.tap(whatsNew.first, warnIfMissed: false);
      await settle(tester);
      quiet = 0;
      continue;
    }
    final Finder skipName = find.byKey(const Key('user-name-skip'));
    if (skipName.evaluate().isNotEmpty) {
      await tester.tap(skipName.first, warnIfMissed: false);
      await settle(tester);
      quiet = 0;
      continue;
    }
    quiet++;
    await tester.pump(const Duration(milliseconds: 250));
  }
}

/// بيرجّع التطبيق لأول route: أي شاشة فرعية أو شيت أو dialog بيتقفل.
Future<void> popToRoot(WidgetTester tester) async {
  final Finder navigator = find.byType(Navigator);
  if (navigator.evaluate().isEmpty) return;
  final NavigatorState state = tester.state<NavigatorState>(navigator.first);
  state.popUntil((Route<dynamic> route) => route.isFirst);
  await settle(tester);
}

int currentTab(WidgetTester tester) {
  final Finder bar = find.byType(BottomNavigationBar);
  if (bar.evaluate().isEmpty) return -1;
  return tester.widget<BottomNavigationBar>(bar.first).currentIndex;
}

Finder navItem(String label) => find.descendant(
      of: find.byType(BottomNavigationBar),
      matching: find.text(label),
    );

/// بيفتح التبويب ويتأكد إنه اتفتح فعلًا من `currentIndex`.
Future<bool> goTab(WidgetTester tester, int index) async {
  for (int attempt = 0; attempt < 3; attempt++) {
    if (currentTab(tester) == index) return true;
    await dismissDialogs(tester);
    if (find.byType(BottomNavigationBar).evaluate().isEmpty) {
      await popToRoot(tester);
    }
    // بننادي onTap بتاع الشريط مباشرة بدل ما ندوس على العنصر: مع داتا
    // مزروعة بيظهر كيبورد/شيت فوق الشريط، والدوسة بتروح عليه والتاب مش
    // بيتغيّر (THEME_TAB_MISSING). النداء المباشر بيغيّر التاب فعلًا،
    // والتحقق بعد كده لسه من currentIndex بتاع الشريط نفسه.
    final Finder barFinder = find.byType(BottomNavigationBar);
    if (barFinder.evaluate().isEmpty) return false;
    final BottomNavigationBar bar =
        tester.widget<BottomNavigationBar>(barFinder.first);
    final void Function(int)? onTap = bar.onTap;
    if (onTap == null) return false;
    onTap(index);
    await settle(tester);
  }
  return currentTab(tester) == index;
}

/// بيسحب القايمة المعيّنة لحد ما المفتاح يبان، وبيرجّع هل ظهر.
Future<bool> scrollList(
  WidgetTester tester,
  Key listKey,
  Key target, {
  int steps = 16,
}) async {
  if (find.byKey(target).evaluate().isNotEmpty) {
    await tester.ensureVisible(find.byKey(target).first);
    await settle(tester);
    return true;
  }
  final Finder list = find.byKey(listKey);
  if (list.evaluate().isEmpty) return false;
  final Finder scrollable =
      find.descendant(of: list, matching: find.byType(Scrollable));
  for (int i = 0; i < steps; i++) {
    if (scrollable.evaluate().isEmpty) break;
    await tester.drag(scrollable.first, const Offset(0, -320),
        warnIfMissed: false);
    await settle(tester, frames: 3);
    if (find.byKey(target).evaluate().isNotEmpty) {
      await tester.ensureVisible(find.byKey(target).first);
      await settle(tester);
      return true;
    }
  }
  return find.byKey(target).evaluate().isNotEmpty;
}

/// بيدوس على مفتاح ويرجّع true لو الصفحة فتحت فعلًا: القايمة اللي كان فيها
/// الصف اختفت، يعني بقى في route فوقها.
Future<bool> openFrom(WidgetTester tester, Key target, Key listKey) async {
  final Finder finder = find.byKey(target);
  if (finder.evaluate().isEmpty) return false;
  await tester.tap(finder.first, warnIfMissed: false);
  await settle(tester);
  return find.byKey(listKey).evaluate().isEmpty;
}

/// بيظبّط الثيم المطلوب على التطبيق نفسه (مش على صورة).
Future<void> applyTheme(WidgetTester tester, String theme) async {
  kNavySkin.value = theme == 'navy';
  kCoolSkin.value = theme == 'cool';
  await settle(tester);

  // الحوارات بتقف على الشاشة أول فتح (شاشة «الجديد في الإصدار» مثلًا)، ودوسة
  // التاب بتروح عليها. بنقفل أي حوار قبل التنقّل، وبنحاول تاني لو التاب مش
  // فتح — قبل كده التمريرة الفاتحة كانت بتفشل هنا والتطبيق يفضل على ثيم
  // النظام الغامق، فاللقطات كلها تطلع غامقة والفحص يقول «مكرّرة».
  bool tabOpen = false;
  for (int attempt = 0; attempt < 3 && !tabOpen; attempt++) {
    await dismissDialogs(tester);
    tabOpen = await goTab(tester, 2);
    if (!tabOpen) await settle(tester, frames: 12);
  }
  if (!tabOpen) {
    print('THEME_TAB_MISSING $theme');
    return;
  }
  final Finder darkSwitch = find.byKey(const Key('settings-dark-mode'));
  if (darkSwitch.evaluate().isEmpty) {
    await scrollList(tester, const Key('settings-list'),
        const Key('settings-dark-mode'));
  }
  if (darkSwitch.evaluate().isNotEmpty) {
    final bool wantDark = theme == 'dark' || theme == 'navy';
    // السويتش بيتقرا بعد الدوس: الرن الأول طلع «فاتح» وهو غامق لأن الدوس
    // راح على حوار فوق الشاشة، والصور كانت بتتصوّر على الثيم الغلط.
    for (int attempt = 0; attempt < 4; attempt++) {
      await dismissDialogs(tester);
      final SwitchListTile tile =
          tester.widget<SwitchListTile>(darkSwitch.first);
      if (tile.value == wantDark) break;
      // بننادي onChanged مباشرة: مع داتا مزروعة الكيبورد/الشيت بيغطّي
      // السويتش والدوسة بتروح عليه، فالتبديل ما بيحصلش والتمريرة كلها تطلع
      // على ثيم غلط.
      final void Function(bool)? onChanged = tile.onChanged;
      if (onChanged == null) break;
      onChanged(wantDark);
      await settle(tester);
    }
    final bool applied =
        tester.widget<SwitchListTile>(darkSwitch.first).value == wantDark;
    print('MATRIX_THEME_APPLIED $theme dark=$applied');
    if (!applied) print('THEME_NOT_APPLIED $theme');
  } else {
    print('THEME_SWITCH_MISSING $theme');
  }
  // الخلفية هي الدليل، مش السويتش: رن 51755271703 طلع «matbout» والثيم البارد
  // ما اتطبّقش خالص، فالتمريرة طلعت ٦ لقطات مكرّرة من الفاتح. بنقيس اللون
  // اللي التطبيق بيرسمه فعلاً ونوقّف المصفوفة لو مش بتاع الثيم المطلوب.
  final MaterialApp materialApp =
      tester.widget<MaterialApp>(find.byType(MaterialApp));
  final ThemeData active = (materialApp.themeMode == ThemeMode.dark
      ? materialApp.darkTheme!
      : materialApp.theme!);
  final Color want = switch (theme) {
    'light' => AppTheme.lightBackground,
    'cool' => AppTheme.coolBackground,
    'dark' => AppTheme.darkBackground,
    _ => NavyPalette.page,
  };
  final Color got = active.scaffoldBackgroundColor;
  print('MATRIX_THEME_BG $theme ${got.toARGB32().toRadixString(16)}');
  expect(got, want,
      reason: 'الثيم $theme ما اتطبّقش: الخلفية اللي بترسم '
          '${got.toARGB32().toRadixString(16)} والمطلوب '
          '${want.toARGB32().toRadixString(16)}');
  await goTab(tester, 0);
}

/// بصمات اللقطات: مفتاحها `<الثيم>-<الشاشة>`، والقيمة بصمة البايتات.
final Map<String, String> kDigests = <String, String>{};

Future<void> capture(
  WidgetTester tester,
  IntegrationTestWidgetsFlutterBinding binding,
  String theme,
  String screen,
  List<String> taken,
) async {
  // مفيش حوار فوق الشاشة في أي لقطة: الحوار بيغطي الصورة، وبيبلع أي دوس.
  await dismissDialogs(tester);
  final String name = 'matrix-$theme-$screen';
  final List<int>? bytes = await shot(binding, tester, name);
  if (bytes == null) return;
  taken.add(name);
  kDigests['$theme-$screen'] = digestOf(bytes);
}

void main() {
  final IntegrationTestWidgetsFlutterBinding binding =
      IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('design matrix: four themes across the seven screens',
      (WidgetTester tester) async {
    await startApp(tester);

    final List<String> taken = <String>[];

    for (final String theme in kThemes) {
      print('MATRIX_THEME $theme');
      await applyTheme(tester, theme);

      // 1) الرئيسية
      if (await goTab(tester, 0)) {
        await capture(tester, binding, theme, '01-home', taken);
      } else {
        print('MATRIX_SKIP $theme 01-home: tab did not open');
      }

      // 3) كل العمليات (من الرئيسية، زرار «الكل» تحت)
      await popToRoot(tester);
      if (await goTab(tester, 0)) {
        final bool ready = await scrollList(tester, const Key('home-list'),
            const Key('tx-open-all'));
        if (ready &&
            await openFrom(tester, const Key('tx-open-all'),
                const Key('home-list'))) {
          await capture(tester, binding, theme, '03-transactions', taken);
        } else {
          print('MATRIX_SKIP $theme 03-transactions: tx-open-all missing');
        }
      } else {
        print('MATRIX_SKIP $theme 03-transactions: home tab did not open');
      }
      await popToRoot(tester);

      // 2) التحليلات
      if (await goTab(tester, 1)) {
        await capture(tester, binding, theme, '02-analytics', taken);
      } else {
        print('MATRIX_SKIP $theme 02-analytics: tab did not open');
      }

      // 5) الميزانيات (من التحليلات)
      await popToRoot(tester);
      if (await goTab(tester, 1)) {
        final bool there = await scrollList(tester,
            const Key('analytics-list'), const Key('analytics-open-budgets'));
        if (there &&
            await openFrom(tester, const Key('analytics-open-budgets'),
                const Key('analytics-list'))) {
          await capture(tester, binding, theme, '05-budgets', taken);
        } else {
          print('MATRIX_SKIP $theme 05-budgets: analytics-open-budgets missing');
        }
      } else {
        print('MATRIX_SKIP $theme 05-budgets: analytics tab did not open');
      }
      await popToRoot(tester);

      // 7) الإعدادات
      if (await goTab(tester, 2)) {
        await capture(tester, binding, theme, '07-settings', taken);
      } else {
        print('MATRIX_SKIP $theme 07-settings: tab did not open');
      }

      // 4) مراجعة الرسائل (من الإعدادات)
      await popToRoot(tester);
      if (await goTab(tester, 2)) {
        final bool there = await scrollList(tester,
            const Key('settings-list'), const Key('settings-review-queue'));
        if (there &&
            await openFrom(tester, const Key('settings-review-queue'),
                const Key('settings-list'))) {
          await capture(tester, binding, theme, '04-review', taken);
        } else {
          print('MATRIX_SKIP $theme 04-review: settings-review-queue missing');
        }
      } else {
        print('MATRIX_SKIP $theme 04-review: settings tab did not open');
      }
      await popToRoot(tester);

      // 6) الأقساط (من الإعدادات)
      if (await goTab(tester, 2)) {
        final bool there = await scrollList(tester,
            const Key('settings-list'), const Key('settings-instalments'));
        if (there &&
            await openFrom(tester, const Key('settings-instalments'),
                const Key('settings-list'))) {
          await capture(tester, binding, theme, '06-instalments', taken);
        } else {
          print('MATRIX_SKIP $theme 06-instalments: settings-instalments missing');
        }
      } else {
        print('MATRIX_SKIP $theme 06-instalments: settings tab did not open');
      }
      await popToRoot(tester);
      await goTab(tester, 0);
    }

    print('MATRIX_SHOTS ${taken.length}: ${taken.join(",")}');
    // المصفوفة كاملة: كل ثيم لازم يسيب السبع شاشات.
    expect(taken.length, kThemes.length * kScreens.length,
        reason: 'المصفوفة ناقصة: ${taken.length} لقطة من '
            '${kThemes.length * kScreens.length}');

    // ونفس الشاشة في تلت ثيمات مالهاش تتطابق بالبايت: الصورة المكرّرة معناها
    // إن السطح رجّع فريم قديم، يعني الثيم ماطبّقش واللقطة مش دليل.
    final List<String> repeated = <String>[];
    for (final String screen in kScreens) {
      final Map<String, String> seen = <String, String>{};
      for (final String theme in kThemes) {
        final String? digest = kDigests['$theme-$screen'];
        if (digest == null) continue;
        final String? other = seen[digest];
        if (other != null) repeated.add('$screen: $other == $theme');
        seen[digest] = theme;
      }
    }
    print('MATRIX_DUPLICATES ${repeated.length}: ${repeated.join(" | ")}');
    expect(repeated, isEmpty,
        reason: 'لقطات متطابقة بالبايت: ${repeated.join(", ")}');
  });
}
