// قياسات ورقة «الجديد» اللي على الجهاز: قد إيه ارتفاعها، وهل آخر بند بيتقص،
// وهل زرار «تمام» بيفضل ظاهر لما المحتوى يطول.
//
// الاختبار بيطبع الأرقام (مش بيتحقق منها بس) عشان تتبعت كقياس مش كرأي،
// وبياخد لقطة للورقة بالمحتوى الحقيقي بتاع النسخة اللي في pubspec.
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

/// ثيم التطبيق نفسه بدل نسخة مكتوبة بإيد (كانت بتفضل قديمة مع كل تغيير ثيم).
ThemeData _appTheme({
  required Brightness brightness,
  Color? background,
  Color? card,
  Color? primary,
}) =>
    harnessTheme(brightness);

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

  Future<void> openSheet(WidgetTester tester, List<AppChange> changes) async {
    await tester.pumpWidget(MaterialApp(
      debugShowCheckedModeBanner: false,
      locale: const Locale('ar'),
      supportedLocales: const <Locale>[Locale('ar'), Locale('en')],
      localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      theme: _appTheme(
        brightness: Brightness.dark,
        background: const Color(0xFF0B1315),
        card: const Color(0xFF132024),
        primary: const Color(0xFF10B981),
      ),
      home: Directionality(
        textDirection: TextDirection.rtl,
        child: Scaffold(
          body: Builder(
            builder: (BuildContext context) => Center(
              child: TextButton(
                onPressed: () => showWhatsNewSheet(context,
                    version: kAppVersion, changes: changes),
                child: const Text('عرض'),
              ),
            ),
          ),
        ),
      ),
    ));
    await tester.pump();
    await tester.tap(find.byType(TextButton));
    await tester.pumpAndSettle();
  }

  testWidgets('sheet height with the real current-version entry',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2400); // 360 x 800 @3x
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);

    final List<AppChange> real = changelogForVersion(kAppVersion);
    expect(real, isNotEmpty, reason: 'لازم يكون فيه بند للنسخة الحالية');

    await openSheet(tester, real);

    final Size sheet = tester.getSize(find.byKey(const Key('whats-new-sheet')));
    final Rect button = tester.getRect(find.byKey(const Key('whats-new-dismiss')));
    // ignore: avoid_print
    print('MEASURE real version=$kAppVersion groups=${real.length} '
        'lines=${real.fold<int>(0, (int n, AppChange c) => n + c.lines.length)} '
        'sheet=${sheet.width.toStringAsFixed(1)}x${sheet.height.toStringAsFixed(1)}dp '
        'screen=360x800 cap=${(800 * 0.92).toStringAsFixed(1)}dp '
        'button_bottom=${button.bottom.toStringAsFixed(1)}dp '
        'button_visible=${button.bottom <= 800}');

    expect(button.bottom, lessThanOrEqualTo(800),
        reason: 'زرار «تمام» لازم يبان كامل على الشاشة');
    // السقف اترفع من ٠٫٧٨ لـ٠٫٩٢ في مراجعة الإصدار، بقرار من محمد: عند ٠٫٧٨
    // كان آخر سطر ظاهر بيتقطع أفقيًا في نص حروفه، والقارئ بيقرا النص المقطوع
    // كأنه كلام تالف. التلاتة اللي مع بعض بيمنعوا القطع: سقف ٠٫٩٢ (مساحة
    // أكبر للسطر اللي على الحد)، و٧٦ تحت آخر بند، وتلاشي ٢٤ فوق حدّ السكرول
    // عشان اللي بيقع على الحد يبان «تحته محتوى» مش «اتقطع».
    expect(sheet.height, lessThanOrEqualTo(800 * 0.92 + 0.5),
        reason: 'الورقة مش بتعدّي ٩٢٪ من الشاشة');

    final bool previous = autoUpdateGoldenFiles;
    autoUpdateGoldenFiles = true;
    try {
      await expectLater(find.byType(MaterialApp),
          matchesGoldenFile('failures/sheet-real-1.9.1.png'));
    } finally {
      autoUpdateGoldenFiles = previous;
    }
  });

  testWidgets('sheet scrolls and keeps the button when the content is long',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2400); // 360 x 800 @3x
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);

    // أطول محتوى ممكن يوصله المستخدم في الورقة: النسختين مع بعض.
    final List<AppChange> long = <AppChange>[
      ...changelogForVersion(kAppVersion),
      ...changelogForVersion('1.9.0'),
    ];
    await openSheet(tester, long);

    final Size sheet = tester.getSize(find.byKey(const Key('whats-new-sheet')));
    final Rect button = tester.getRect(find.byKey(const Key('whats-new-dismiss')));
    final String lastLine = long.last.lines.last;
    final Finder lastLineFinder = find.text(lastLine);
    final bool visibleBefore = lastLineFinder.evaluate().isNotEmpty &&
        tester.getRect(lastLineFinder).bottom <= button.top;
    // ignore: avoid_print
    print('MEASURE long groups=${long.length} '
        'lines=${long.fold<int>(0, (int n, AppChange c) => n + c.lines.length)} '
        'sheet_height=${sheet.height.toStringAsFixed(1)}dp '
        'cap=${(800 * 0.92).toStringAsFixed(1)}dp '
        'button_bottom=${button.bottom.toStringAsFixed(1)}dp '
        'last_line_visible_before_scroll=$visibleBefore');

    expect(visibleBefore, isFalse,
        reason: 'المحتوى الطويل لازم يبدأ مخبّي آخر بند تحت');

    // المحتوى الطويل محتاج أكتر من سحبة: بنسحب لحد ما آخر بند يبان.
    var visibleAfter = false;
    for (var i = 0; i < 10 && !visibleAfter; i++) {
      await tester.drag(find.byType(SingleChildScrollView).last,
          const Offset(0, -400));
      await tester.pumpAndSettle();
      visibleAfter = lastLineFinder.evaluate().isNotEmpty &&
          tester.getRect(lastLineFinder).bottom <=
              tester.getRect(find.byKey(const Key('whats-new-dismiss'))).top;
    }
    // ignore: avoid_print
    print('MEASURE long after_scroll last_line_visible=$visibleAfter '
        'button_bottom=${tester.getRect(find.byKey(const Key('whats-new-dismiss'))).bottom.toStringAsFixed(1)}dp');

    expect(visibleAfter, isTrue, reason: 'السحب لازم يوصّل لآخر بند');
    expect(
        tester.getRect(find.byKey(const Key('whats-new-dismiss'))).bottom,
        lessThanOrEqualTo(800),
        reason: 'الزرار بيفضل مثبّت تحت مش بيسكرول');

    final bool previous = autoUpdateGoldenFiles;
    autoUpdateGoldenFiles = true;
    try {
      await expectLater(find.byType(MaterialApp),
          matchesGoldenFile('failures/sheet-long-scrolled.png'));
    } finally {
      autoUpdateGoldenFiles = previous;
    }
  });
}
