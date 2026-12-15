// لقطات شاشة «قايمة الكلمات» في الثيمين.
//
// الشاشة طويلة بالقصد: كل الكلمات اللي بتقرر لازم تبان في صورة واحدة، عشان
// اللي بيوافق على القايمة يشوفها كلها مرة واحدة بدل ما يلفّ في الشاشة.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/keywords.dart';
import 'package:smart_bank_tracker_egypt/keywords_page.dart';

import 'shot_helper.dart';

Future<void> _loadFont(String path, String family) async {
  final bytes = File(path).readAsBytesSync();
  final loader = FontLoader(family)
    ..addFont(
        Future<ByteData>.value(ByteData.view(Uint8List.fromList(bytes).buffer)));
  await loader.load();
}

ThemeData _theme(Brightness brightness) => ThemeData(
      fontFamily: 'Alexandria',
      brightness: brightness,
      scaffoldBackgroundColor:
          brightness == Brightness.dark ? const Color(0xFF0B1315) : const Color(0xFFF8FAFC),
      cardColor: brightness == Brightness.dark ? const Color(0xFF132024) : Colors.white,
      primaryColor:
          brightness == Brightness.dark ? const Color(0xFF10B981) : const Color(0xFF065F46),
    ).copyWith(
      textTheme: ThemeData(brightness: brightness)
          .textTheme
          .apply(fontFamily: 'Alexandria', fontFamilyFallback: <String>['Roboto']),
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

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

  for (final (String name, Brightness brightness) in <(String, Brightness)>[
    ('dark', Brightness.dark),
    ('light', Brightness.light),
  ]) {
    testWidgets('قايمة الكلمات — $name', (WidgetTester tester) async {
      // 411 عرض منطقي (نفس جهازه)، وطول يكفي كل الكلمات في صورة واحدة.
      tester.view.physicalSize = const Size(1080, 4200);
      tester.view.devicePixelRatio = 2.625;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(MaterialApp(
        debugShowCheckedModeBanner: false,
        locale: const Locale('ar'),
        theme: _theme(brightness),
        home: KeywordsPage(load: () async => seedKeywordEntries()),
      ));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      await captureShot(tester, 'shots/keywords-$name.png');
    });
  }
}
