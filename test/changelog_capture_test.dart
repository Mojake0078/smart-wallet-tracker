// لقطة شاشة ورقة «الجديد» عند عرض ٣٦٠dp، في الوضعين.
//
// الثيم هنا هو نفسه اللي التطبيق بيبنيه بالحرف (نفس الألوان والخط والاحتياطي)،
// بس من غير ما نشغّل الداشبورد: الداشبورد بيفتح استعلامات قاعدة وبيسب تايمرات
// شغالة فالاختبار بيفشل. اللي بنراجعه هو الورقة نفسها: العناوين والبنود.
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/app_info.dart';
import 'package:smart_bank_tracker_egypt/whats_new.dart';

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

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    await loadAlexandria();
    // نفس اللي التطبيق بيعمله وقت الفتح: السجل من الملف، وبعده بنسأل عن
    // نسخة التطبيق نفسها.
    setAppChangelogForTesting(
        parseChangelog(File('CHANGELOG.md').readAsStringSync()));
    await _font('/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf', 'Roboto');
    await _font('/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf', 'Roboto');
    await _font(
        '${Platform.environment['FLUTTER_ROOT'] ?? '/tmp/flutter'}/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
        'MaterialIcons');
  });

  Future<void> render(WidgetTester tester, String name,
      {bool light = false}) async {
    tester.view.physicalSize = const Size(1080, 2340); // 360 x 780 @3x
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);

    // النسخة من التطبيق نفسه مش من نص ثابت: لقطة بتقول رقم قديم مش مرجع.
    final List<AppChange> notes = changelogForVersion(kAppVersion);
    expect(notes, isNotEmpty);

    final ThemeData lightTheme = _appTheme(
      brightness: Brightness.light,
      background: const Color(0xFFF8FAFC),
      card: Colors.white,
      primary: const Color(0xFF065F46),
    );
    final ThemeData darkTheme = _appTheme(
      brightness: Brightness.dark,
      background: const Color(0xFF0B1315),
      card: const Color(0xFF132024),
      primary: const Color(0xFF10B981),
    );

    await tester.pumpWidget(MaterialApp(
      debugShowCheckedModeBanner: false,
      locale: const Locale('ar'),
      supportedLocales: const <Locale>[Locale('ar'), Locale('en')],
      localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      themeMode: light ? ThemeMode.light : ThemeMode.dark,
      theme: lightTheme,
      darkTheme: darkTheme,
      home: Directionality(
        textDirection: TextDirection.rtl,
        child: Scaffold(
          body: Builder(
            builder: (BuildContext context) => Center(
              child: TextButton(
                onPressed: () =>
                    showWhatsNewSheet(context, version: kAppVersion, changes: notes),
                child: const Text('سجل التغييرات'),
              ),
            ),
          ),
        ),
      ),
    ));
    await tester.pump();

    await tester.tap(find.byType(TextButton));
    await tester.pumpAndSettle();

    final bool previous = autoUpdateGoldenFiles;
    autoUpdateGoldenFiles = true;
    try {
      await expectLater(
          find.byType(MaterialApp), matchesGoldenFile('failures/$name.png'));
    } finally {
      autoUpdateGoldenFiles = previous;
    }
  }

  testWidgets('changelog sheet at 360dp, dark', (WidgetTester tester) async {
    await render(tester, 'changelog-360-dark');
  });

  testWidgets('changelog sheet at 360dp, light', (WidgetTester tester) async {
    await render(tester, 'changelog-360-light', light: true);
  });
}
