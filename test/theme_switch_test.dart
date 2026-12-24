// البند 35 — الفاتح والغامق: إثبات سلوكي، مش صورة.
//
// اللي بيتثبت هنا تلات حاجات:
// 1. الضغط على سويتش «الوضع الليلي» بيغيّر `ThemeMode` فعلًا وبيغيّر
//    `Theme.of(context).brightness` اللي الشاشة بتقراه.
// 2. ألوان الشاشة بتيجي من `ColorScheme` بتاع الثيم الحالي، مش من ثابت في
//    الودجت: لون كارت الإعدادات = `colorScheme.surfaceContainerLow` في الوضعين.
// 3. شاشتين مختلفتين بيتغيّروا مع السويتش، مش شاشة واحدة.
//
// مفيش لقطة ومفيش مقارنة بصرية: كل تأكيد على قيمة لون مقروءة من الشجرة.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/app_theme.dart';
import 'package:smart_bank_tracker_egypt/settings_page.dart';
import 'package:smart_bank_tracker_egypt/statement_page.dart';

/// مضيف بيعمل نفس اللي `main.dart:5105` بيعمله: `ThemeMode` من حالة،
/// والثيمين من `AppTheme`. الشاشة اللي جوه هي `SettingsPage` الحقيقية.
class _Host extends StatefulWidget {
  const _Host();

  @override
  State<_Host> createState() => _HostState();
}

class _HostState extends State<_Host> {
  bool dark = false;

  void toggle() => setState(() => dark = !dark);

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      themeMode: dark ? ThemeMode.dark : ThemeMode.light,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      home: Builder(
        builder: (BuildContext context) => SettingsPage(
          isDarkMode: dark,
          onToggleTheme: toggle,
          onBackupRestore: () {},
          onImportOldSms: () {},
          onSyncAccounts: () {},
          onContact: () {},
          onCrashLog: () {},
        ),
      ),
    );
  }
}

MaterialApp _app(WidgetTester tester) =>
    tester.widget<MaterialApp>(find.byType(MaterialApp));

ThemeData _themeAt(WidgetTester tester, Finder f) =>
    Theme.of(tester.element(f));

/// ألوان كل الـMaterial اللي فوق السويتش. الكارت واحد منهم، وفيه
/// Material تانية جوه الصفوف، فبندوّر على اللون في المجموعة بدل ما نفترض
/// إن أول واحد هو الكارت.
List<Color?> _ancestorColors(WidgetTester tester) => tester
    .widgetList<Material>(find.ancestor(
      of: find.byKey(const Key('settings-dark-mode')),
      matching: find.byType(Material),
    ))
    .map((Material m) => m.color)
    .toList();


/// السحب الحقيقي في القائمة لحد ما مركز العنصر يدخل الشاشة ويبقى قابلًا
/// للمس. `ensureVisible` ما بيحرّكش القائمة هنا لأن العنصر مبني أصلًا
/// في منطقة الـcacheExtent تحت الطية.
Future<void> _reveal(WidgetTester tester, Finder target, String listKey) async {
  // تمرير محسوب لموضع العنصر نفسه: السحب اليدوي بزخمه كان بيعدّي العنصر
  // وبيكمّل حركة بعد الفحص، فاللمسة بتقع بره الشاشة.
  for (int i = 0; i < 10; i++) {
    final Finder scrollable = find.descendant(
      of: find.byKey(Key(listKey)),
      matching: find.byType(Scrollable),
    );
    if (scrollable.evaluate().isEmpty) return;
    final ScrollPosition position =
        tester.state<ScrollableState>(scrollable.first).position;
    if (target.evaluate().isEmpty) {
      position.jumpTo((position.pixels + 500)
          .clamp(position.minScrollExtent, position.maxScrollExtent));
      await tester.pumpAndSettle();
      continue;
    }
    final Size view = tester.view.physicalSize / tester.view.devicePixelRatio;
    final Offset center = tester.getCenter(target.first);
    if (center.dy > 60 && center.dy < view.height - 60 &&
        target.hitTestable().evaluate().isNotEmpty) {
      return;
    }
    final double next = (position.pixels + center.dy - view.height / 2)
        .clamp(position.minScrollExtent, position.maxScrollExtent);
    if ((next - position.pixels).abs() < 1) return;
    position.jumpTo(next);
    await tester.pumpAndSettle();
  }
}

void main() {
  testWidgets('السويتش بيغيّر ThemeMode وbrightness فعلًا',
      (WidgetTester tester) async {
    await tester.pumpWidget(const _Host());
    await tester.pumpAndSettle();

    expect(_app(tester).themeMode, ThemeMode.light);
    expect(_themeAt(tester, find.byType(SettingsPage)).brightness,
        Brightness.light);

    await _reveal(tester, find.byKey(const Key('settings-dark-mode')), 'settings-list');
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('settings-dark-mode')));
    await tester.pumpAndSettle();

    expect(_app(tester).themeMode, ThemeMode.dark,
        reason: 'الضغط على السويتش لازم يغيّر الوضع نفسه');
    expect(_themeAt(tester, find.byType(SettingsPage)).brightness,
        Brightness.dark);
  });

  testWidgets('والرجوع: الضغط تاني بيرجّع الفاتح',
      (WidgetTester tester) async {
    await tester.pumpWidget(const _Host());
    await tester.pumpAndSettle();

    await _reveal(tester, find.byKey(const Key('settings-dark-mode')), 'settings-list');
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('settings-dark-mode')));
    await tester.pumpAndSettle();
    await _reveal(tester, find.byKey(const Key('settings-dark-mode')), 'settings-list');
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('settings-dark-mode')));
    await tester.pumpAndSettle();

    expect(_app(tester).themeMode, ThemeMode.light);
  });

  testWidgets('ألوان الكارت من ColorScheme مش من ثابت',
      (WidgetTester tester) async {
    await tester.pumpWidget(const _Host());
    await tester.pumpAndSettle();

    await _reveal(tester, find.byKey(const Key('settings-dark-mode')), 'settings-list');
    await tester.pumpAndSettle();
    final Color lightScheme = _themeAt(tester, find.byType(SettingsPage))
        .colorScheme
        .surfaceContainerLow;
    expect(_ancestorColors(tester), contains(lightScheme),
        reason: 'كارت الإعدادات بياخد لونه من الثيم، مش رقم مكتوب');

    await _reveal(tester, find.byKey(const Key('settings-dark-mode')), 'settings-list');
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('settings-dark-mode')));
    await tester.pumpAndSettle();

    final Color darkScheme = _themeAt(tester, find.byType(SettingsPage))
        .colorScheme
        .surfaceContainerLow;
    expect(_ancestorColors(tester), contains(darkScheme));
    expect(darkScheme, isNot(lightScheme),
        reason: 'نفس الكارت لازم ياخد لون مختلف في الوضع التاني');
  });

  testWidgets('شاشتين بيتغيّروا مع السويتش، مش شاشة واحدة',
      (WidgetTester tester) async {
    await tester.pumpWidget(const _Host());
    await tester.pumpAndSettle();

    // الشاشة التانية: كشف حساب حقيقي بمحمّل مزيّف.
    final NavigatorState navigator = tester.state<NavigatorState>(
        find.byType(Navigator).first);
    navigator.push(MaterialPageRoute<void>(
      builder: (BuildContext _) => StatementPage(
        accountId: 1,
        accountName: 'CIB',
        bankName: 'CIB',
        loader: (int id, DateTime from, DateTime to) async =>
            const StatementSlice(rows: <Map<String, dynamic>>[], total: 0),
      ),
    ));
    await tester.pumpAndSettle();

    final Color statementLight =
        _themeAt(tester, find.byType(StatementPage)).colorScheme.surface;
    expect(statementLight, AppTheme.light().colorScheme.surface);

    await tester.pageBack();
    await tester.pumpAndSettle();
    await _reveal(tester, find.byKey(const Key('settings-dark-mode')), 'settings-list');
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('settings-dark-mode')));
    await tester.pumpAndSettle();

    navigator.push(MaterialPageRoute<void>(
      builder: (BuildContext _) => StatementPage(
        accountId: 1,
        accountName: 'CIB',
        bankName: 'CIB',
        loader: (int id, DateTime from, DateTime to) async =>
            const StatementSlice(rows: <Map<String, dynamic>>[], total: 0),
      ),
    ));
    await tester.pumpAndSettle();

    final Color statementDark =
        _themeAt(tester, find.byType(StatementPage)).colorScheme.surface;
    expect(statementDark, AppTheme.dark().colorScheme.surface);
    expect(statementDark, isNot(statementLight),
        reason: 'الشاشة التانية كمان لازم تتغيّر مع السويتش');
  });
}
