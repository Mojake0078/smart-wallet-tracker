// لقطات شاشة المساعد: الشات بشرائح الأسئلة، وجواب بالرقم، وجواب رفض.
//
// الملف ده في جذر test/ زي كل لقطات المشروع، مش في test/ora/ زي باقي اختبارات
// المسار: `captureShot` بيدوّر على المرجع في `test/$path` وبيكتب الـgolden
// نسبةً لمكان ملف الاختبار، فلو الملف في مجلد فرعي الاتنين بيتفرقوا، والنسخة
// اللي بتروح لـ test/failures (اللي مسار الدمج بياخد منها المرجع) ما بتتحفظش
// أصلًا. المكان هنا بيخلي الاتنين على test/shots.
//
// الصور المرجعية بتتولّد من CI وتتكومّت من مسار الدمج (زي باقي لقطات
// المشروع). الصورة الغايبة بتتحفظ في test/failures باسم <الاسم>_newBaseline.png
// والاختبار بيفشل بيها، عشان مفيش لقطة بتعدّي من غير مرجع.
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/money_format.dart';
import 'package:smart_bank_tracker_egypt/ora/ora-assistant/assistant_engine.dart';
import 'package:smart_bank_tracker_egypt/ora/ora-assistant/assistant_page.dart';

import 'shot_helper.dart';
import 'ora/assistant_fixture.dart';

Future<void> _loadFont(String path, String family) async {
  final List<int> bytes = File(path).readAsBytesSync();
  final FontLoader loader = FontLoader(family)
    ..addFont(Future<ByteData>.value(
      ByteData.view(Uint8List.fromList(bytes).buffer),
    ));
  await loader.load();
}

Widget _harness(Brightness brightness, AssistantData data) {
  return MaterialApp(
    debugShowCheckedModeBanner: false,
    locale: const Locale('ar'),
    supportedLocales: const <Locale>[Locale('ar'), Locale('en')],
    localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
      GlobalMaterialLocalizations.delegate,
      GlobalWidgetsLocalizations.delegate,
      GlobalCupertinoLocalizations.delegate,
    ],
    theme: harnessTheme(brightness),
    home: AssistantPage(loadData: () async => data, now: kNow),
  );
}

Future<void> _pump(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 150));
  await tester.pump(const Duration(milliseconds: 350));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    await loadAlexandria();
    await _loadFont('assets/fonts/phosphor/Phosphor-Regular.ttf', 'Phosphor');
    await _loadFont('assets/fonts/phosphor/Phosphor-Fill.ttf', 'PhosphorFill');
    final String flutterRoot = Platform.environment['FLUTTER_ROOT'] ??
        '${Platform.environment['HOME']}/flutter';
    await _loadFont(
      '$flutterRoot/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
      'MaterialIcons',
    );
  });

  void sizePhone(WidgetTester tester) {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.reset);
  }

  testWidgets('شات المساعد بشرائح الأسئلة', (WidgetTester tester) async {
    sizePhone(tester);
    await tester.pumpWidget(_harness(Brightness.dark, fixture()));
    await _pump(tester);

    expect(find.text('الأسئلة اللي بفهمها'), findsOneWidget);
    await captureShot(tester, 'shots/ora-assistant-chat-dark.png');
  });

  testWidgets('جواب بالرقم: مصروف الشهر ده', (WidgetTester tester) async {
    sizePhone(tester);
    await tester.pumpWidget(_harness(Brightness.dark, fixture()));
    await _pump(tester);

    await tester.tap(find.byKey(const Key('ora-assistant-chip-spentThisMonth')));
    await _pump(tester);

    expect(find.text(formatMoney(1180.5)), findsOneWidget);
    await captureShot(tester, 'shots/ora-assistant-answer-dark.png');
  });

  testWidgets('جواب المستحق قبل الراتب', (WidgetTester tester) async {
    sizePhone(tester);
    await tester.pumpWidget(_harness(Brightness.light, fixture()));
    await _pump(tester);

    await tester.tap(find.byKey(const Key('ora-assistant-chip-dueBeforePayday')));
    await _pump(tester);

    expect(find.text(formatMoney(1450)), findsOneWidget);
    await captureShot(tester, 'shots/ora-assistant-payday-light.png');
  });

  testWidgets('سؤال بره القايمة: رفض مع اقتراحين', (WidgetTester tester) async {
    sizePhone(tester);
    await tester.pumpWidget(_harness(Brightness.light, fixture()));
    await _pump(tester);

    await tester.enterText(
      find.byKey(const Key('ora-assistant-input')),
      'مين رئيس مصر',
    );
    await tester.tap(find.byKey(const Key('ora-assistant-send')));
    await _pump(tester);

    expect(find.text('مش بفهم السؤال ده'), findsOneWidget);
    expect(find.byType(MoneyText), findsNothing);
    await captureShot(tester, 'shots/ora-assistant-refusal-light.png');
  });

  testWidgets('فراغ صريح: مفيش ميزانيات، فمفيش رقم', (WidgetTester tester) async {
    sizePhone(tester);
    await tester.pumpWidget(_harness(Brightness.light, emptyFixture()));
    await _pump(tester);

    await tester.tap(find.byKey(const Key('ora-assistant-chip-leftToSpend')));
    await _pump(tester);

    expect(find.textContaining('مفيش ميزانيات'), findsOneWidget);
    expect(find.byType(MoneyText), findsNothing);
    await captureShot(tester, 'shots/ora-assistant-gap-light.png');
  });
}
