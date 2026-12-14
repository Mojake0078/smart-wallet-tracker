// لقطة منتقي البنوك: كل الـ37 بنك في صورة واحدة، في الوضعين الغامق والفاتح،
// عشان اللوجوهات الجديدة تتراجع بالعين مش بالكود.
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/bank_directory.dart';
import 'package:smart_bank_tracker_egypt/bank_logo.dart';
import 'package:smart_bank_tracker_egypt/bank_picker.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'db_isolation.dart';
import 'shot_helper.dart';

Future<void> _loadFont(String path, String family) async {
  final Uint8List bytes = File(path).readAsBytesSync();
  final FontLoader loader = FontLoader(family)
    ..addFont(Future<ByteData>.value(ByteData.view(bytes.buffer)));
  await loader.load();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  // قاعدة بيانات الملف ده لوحده: الاختبارات بتشتغل مع بعض في نفس
  // العملية، وأي ملف تاني بيمسح بياناته كان بيمسح اللي هنا كمان.
  setUpAll(isolateTestDatabases);

  setUpAll(() async {
    await loadAlexandria();
    final String flutterRoot = Platform.environment['FLUTTER_ROOT'] ??
        '${Platform.environment['HOME']}/flutter';
    await _loadFont('/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf', 'Roboto');
    await _loadFont(
        '/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf', 'Roboto');
    await _loadFont(
        '$flutterRoot/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
        'MaterialIcons');
  });

  for (final bool dark in <bool>[true, false]) {
    testWidgets('bank picker ${dark ? 'dark' : 'light'}',
        (WidgetTester tester) async {
      tester.view.physicalSize = const Size(520, 2980);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(MaterialApp(
        debugShowCheckedModeBanner: false,
        locale: const Locale('ar'),
        supportedLocales: const <Locale>[Locale('ar'), Locale('en')],
        localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        themeMode: dark ? ThemeMode.dark : ThemeMode.light,
        theme: ThemeData(
          brightness: Brightness.light,
          scaffoldBackgroundColor: const Color(0xFFF8FAFC),
          cardColor: Colors.white,
          primaryColor: const Color(0xFF065F46),
        ),
        darkTheme: ThemeData(
          brightness: Brightness.dark,
          scaffoldBackgroundColor: const Color(0xFF0B1315),
          cardColor: const Color(0xFF132024),
          primaryColor: const Color(0xFF10B981),
        ),
        home: const Directionality(
          textDirection: TextDirection.rtl,
          child: Scaffold(body: BankPickerSheet()),
        ),
      ));
      await tester.pump(const Duration(milliseconds: 200));

      // الصور في الاختبارات بتتحمّل بشكل غير متزامن، فبنسخّنها الأول عشان
      // اللقطة تطلع بلوجوهات مش مونوجرامات.
      final Element ctx = tester.element(find.byType(BankPickerSheet));
      await tester.runAsync(() async {
        for (final int n in kBankLogos.keys) {
          await precacheImage(AssetImage(kBankLogos[n]!.assetFor(dark: dark)), ctx);
        }
      });
      await tester.pump(const Duration(milliseconds: 200));
      await tester.pump(const Duration(milliseconds: 200));

      await expectLater(find.byType(MaterialApp),
          matchesGoldenFile('shots/picker-${dark ? 'dark' : 'light'}.png'));
    });
  }

  // تقريب على الـ13 بنك الجداد بس، بدقة 2x عشان الملفات الصغيرة (04/12/17)
  // تتراجع زي ما هتظهر على الجهاز.
  const Set<int> fresh = <int>{2, 4, 6, 10, 12, 15, 16, 17, 18, 27, 28, 33, 37};
  for (final bool dark in <bool>[true, false]) {
    testWidgets('fresh thirteen ${dark ? 'dark' : 'light'}',
        (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1040, 2320);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(MaterialApp(
        debugShowCheckedModeBanner: false,
        locale: const Locale('ar'),
        supportedLocales: const <Locale>[Locale('ar'), Locale('en')],
        localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        themeMode: dark ? ThemeMode.dark : ThemeMode.light,
        theme: ThemeData(
          brightness: Brightness.light,
          scaffoldBackgroundColor: const Color(0xFFF8FAFC),
          cardColor: Colors.white,
          primaryColor: const Color(0xFF065F46),
        ),
        darkTheme: ThemeData(
          brightness: Brightness.dark,
          scaffoldBackgroundColor: const Color(0xFF0B1315),
          cardColor: const Color(0xFF132024),
          primaryColor: const Color(0xFF10B981),
        ),
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: Scaffold(
            body: BankPickerSheet(
              banks: kEgyptBanks
                  .where((BankEntry b) => fresh.contains(b.number))
                  .toList(),
            ),
          ),
        ),
      ));
      await tester.pump(const Duration(milliseconds: 200));
      final Element ctx = tester.element(find.byType(BankPickerSheet));
      await tester.runAsync(() async {
        for (final int n in fresh) {
          await precacheImage(AssetImage(kBankLogos[n]!.assetFor(dark: dark)), ctx);
        }
      });
      await tester.pump(const Duration(milliseconds: 200));
      await tester.pump(const Duration(milliseconds: 200));

      await expectLater(find.byType(MaterialApp),
          matchesGoldenFile('shots/picker13-${dark ? 'dark' : 'light'}.png'));
    });
  }
}
