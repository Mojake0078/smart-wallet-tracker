// لقطة شاشة «سجل التغييرات» في الإعدادات عند عرض ٣٦٠dp، في الوضعين.
//
// دي الشاشة اللي المستخدم بيفتحها من الإعدادات (AlertDialog)، مش ورقة
// «الجديد». بنفتحها بالضغط على صفها الحقيقي في صفحة الإعدادات، والسجل بيتحمّل
// من CHANGELOG.md الحقيقي، فاللي بيتراجع هو اللي هيشوفه بالحرف.
//
// لقطة تالتة بتبين آخر الإصدارات بعد ما نلفّ لآخر الديالوج.
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/app_info.dart';
import 'package:smart_bank_tracker_egypt/settings_page.dart';

import 'shot_helper.dart';

Future<void> _font(String path, String family) async {
  final Uint8List bytes = File(path).readAsBytesSync();
  final FontLoader loader = FontLoader(family)
    ..addFont(Future<ByteData>.value(ByteData.view(bytes.buffer)));
  await loader.load();
}

/// نسخة مطابقة لـ _appTheme في main.dart (الدالة خاصة مش متصدّرة).
ThemeData _appTheme({
  required Brightness brightness,
  required Color background,
  required Color card,
  required Color primary,
}) {
  const List<String> fallback = <String>['Roboto'];
  final ThemeData base = ThemeData(
    fontFamily: 'Alexandria',
    brightness: brightness,
    scaffoldBackgroundColor: background,
    cardColor: card,
    primaryColor: primary,
  );
  return base.copyWith(
    textTheme: base.textTheme.apply(fontFamilyFallback: fallback),
    primaryTextTheme: base.primaryTextTheme.apply(fontFamilyFallback: fallback),
  );
}

Widget _settings({required bool light}) {
  return MaterialApp(
    debugShowCheckedModeBanner: false,
    locale: const Locale('ar'),
    supportedLocales: const <Locale>[Locale('ar'), Locale('en')],
    localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
      GlobalMaterialLocalizations.delegate,
      GlobalWidgetsLocalizations.delegate,
      GlobalCupertinoLocalizations.delegate,
    ],
    themeMode: light ? ThemeMode.light : ThemeMode.dark,
    theme: _appTheme(
      brightness: Brightness.light,
      background: const Color(0xFFF8FAFC),
      card: Colors.white,
      primary: const Color(0xFF065F46),
    ),
    darkTheme: _appTheme(
      brightness: Brightness.dark,
      background: const Color(0xFF0B1315),
      card: const Color(0xFF132024),
      primary: const Color(0xFF10B981),
    ),
    home: Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        body: SettingsPage(
          isDarkMode: !light,
          onToggleTheme: () {},
          onBackupRestore: () {},
          onImportOldSms: () {},
          onSyncAccounts: () {},
          onContact: () {},
          onCrashLog: () {},
        ),
      ),
    ),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    await loadAlexandria();
    await _font('/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf', 'Roboto');
    await _font('/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf', 'Roboto');
    await _font(
        '${Platform.environment['FLUTTER_ROOT'] ?? '/tmp/flutter'}/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
        'MaterialIcons');
    // نفس الملف اللي التطبيق بيقراه وقت الفتح.
    setAppChangelogForTesting(
        parseChangelog(File('CHANGELOG.md').readAsStringSync()));
  });

  Future<void> shot(WidgetTester tester, String name) async {
    final bool previous = autoUpdateGoldenFiles;
    autoUpdateGoldenFiles = true;
    try {
      await expectLater(
          find.byType(MaterialApp), matchesGoldenFile('failures/$name.png'));
    } finally {
      autoUpdateGoldenFiles = previous;
    }
  }

  Future<void> openChangelog(WidgetTester tester, {required bool light}) async {
    tester.view.physicalSize = const Size(1080, 2340); // 360 x 780 @3x
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(_settings(light: light));
    await tester.pumpAndSettle();

    final Finder tile = find.byKey(const Key('settings-changelog'));
    await tester.scrollUntilVisible(tile, 250,
        scrollable: find.descendant(
            of: find.byKey(const Key('settings-list')),
            matching: find.byType(Scrollable)));
    await tester.pumpAndSettle();
    await tester.tap(tile);
    await tester.pumpAndSettle();
  }

  testWidgets('settings changelog at 360dp, dark', (WidgetTester tester) async {
    await openChangelog(tester, light: false);
    await shot(tester, 'settings-changelog-360-dark');

    // المفتاح موجود في النسخة الجديدة بس؛ في القديمة بنمسك الـScrollView نفسه
    // عشان نفس الاختبار يشتغل على الشجرة القديمة والجديدة.
    final Finder scroll = find.byKey(const Key('changelog-scroll')).evaluate().isNotEmpty
        ? find.byKey(const Key('changelog-scroll'))
        : find.byType(SingleChildScrollView).first;

    // الأقسام اللي تحت في نفس الإصدار.
    await tester.drag(scroll, const Offset(0, -760));
    await tester.pumpAndSettle();
    await shot(tester, 'settings-changelog-360-dark-mid');

    // آخر الديالوج: بنلفّ لحد ما آخر إصدار يبان.
    for (var i = 0; i < 12; i++) {
      await tester.drag(scroll, const Offset(0, -600));
      await tester.pumpAndSettle();
    }
    await shot(tester, 'settings-changelog-360-dark-end');
  });

  testWidgets('settings changelog at 360dp, light', (WidgetTester tester) async {
    await openChangelog(tester, light: true);
    await shot(tester, 'settings-changelog-360-light');
  });
}
