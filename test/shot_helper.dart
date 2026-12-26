// لقطة شاشة واحدة تُقارَن بصورة مرجعية في test/shots أو test/goldens.
//
// الصورة المرجعية الغايبة مش «تخطي»: لو الملف مش موجود، اللقطة بتترسم وتتكتب
// في test/failures عشان تتاخد وتتكومّت، والاختبار بيفشل باسمها.
//
// والفشل بيتأجّل لآخر الاختبار عن قصد، للغايب وللمتحرّك الاتنين: كده تشغيل
// واحد بيطلّع كل اللي اتحرك في الملف، بدل لقطة واحدة كل تشغيل. الاختبار
// بيفشل برضه — بس الرسالة بتقول كل حاجة مرة واحدة.
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:smart_bank_tracker_egypt/app_theme.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:smart_bank_tracker_egypt/main.dart' show DatabaseService;

final Set<String> _missing = <String>{};
final Map<String, String> _mismatched = <String, String>{};
bool _teardownRegistered = false;

void _registerTeardown() {
  if (_teardownRegistered) return;
  _teardownRegistered = true;
  addTearDown(() {
    final List<String> gone = _missing.toList()..sort();
    final List<String> moved = _mismatched.keys.toList()..sort();
    final List<String> lines = <String>[];
    if (gone.isNotEmpty) {
      lines.add(
        'مفيش صورة مرجعية لـ ${gone.length} لقطة: ${gone.join(', ')}. '
        'الصور اتحفظت في test/failures كـ <الاسم>_newBaseline.png — '
        'خدها وحطها في نفس المسار اللي فوق تحت test/.',
      );
    }
    if (moved.isNotEmpty) {
      lines.add('${moved.length} لقطة اتحركت عن صورتها المرجعية:');
      for (final String name in moved) {
        lines.add('  - $name: ${_mismatched[name]}');
      }
    }
    _missing.clear();
    _mismatched.clear();
    _teardownRegistered = false;
    if (lines.isEmpty) return;
    fail(lines.join('\n'));
  });
}

/// بيثبّت تواريخ الصفوف قبل ما الواجهة تتفتح.
///
/// الصف بيعرض تاريخ التسجيل، والتسجيل بياخد DateTime.now() وقت الاستيراد،
/// فلقطة اتخدت الساعة ١١:٥٠ بالليل بتختلف عن اللي بعدها بساعة من غير أي
/// تغيير في الكود (12/12 مقابل 13/12). صورة بتتحرك كل يوم مش مرجع.
Future<void> pinRowDates(DatabaseService db) async {
  final raw = await db.database;
  await raw.rawUpdate(
    'UPDATE transactions SET received_at = ?, created_at = ?',
    <Object?>['2026-12-10T21:05:00.000', '2026-12-10T21:05:00.000'],
  );
}

/// بيثبّت الحالة قبل اللقطة: بيستنى شغل القاعدة يخلص، وبعدين بيقدّم الساعة
/// الوهمية لحد ما الحركة تهدى — فالإطار اللي بيتصوّر دالة في الشجرة، مش في
/// الوقت اللي أخده الجهاز.
///
/// The captured frame is a function of the widget tree, not of how long the
/// machine took. The wait ends when the tree stops changing, and the
/// animations finish on the fake clock, so a slower machine reaches the same
/// frame — it only takes more iterations. `rounds` and `stepMs` are kept for
/// the call sites that predate this and are ignored on purpose: a duration is
/// exactly what made these shots a coin toss.
Future<void> pumpRealTime(
  WidgetTester tester, {
  int rounds = 12,
  int stepMs = 300,
}) async {
  const Duration timeout = Duration(seconds: 12);
  final Stopwatch watch = Stopwatch()..start();
  String last = '';
  int stable = 0;
  int lastChange = 0;
  while (watch.elapsed < timeout) {
    // Real async work (sqlite on its own thread) runs here; the clock does
    // not move, so nothing that is drawn depends on how long it took.
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 1)),
    );
    await tester.pump(const Duration(milliseconds: 16));
    drainPlatformExceptions(tester);
    final String now = _treeSignature(tester);
    if (now == last) {
      stable++;
      // شاشة لسه بتحمّل مش حالة نهائية، مهما كانت الشجرة ساكنة: بنستنى
      // السبينر يختفي، وبنسيب نافذة سكون كفاية لجهاز مشغول.
      final bool loading =
          tester.any(find.byType(CircularProgressIndicator)) ||
          tester.any(find.byType(LinearProgressIndicator));
      if (stable >= 3 &&
          !loading &&
          watch.elapsedMilliseconds - lastChange > 2000) {
        break;
      }
    } else {
      last = now;
      stable = 0;
      lastChange = watch.elapsedMilliseconds;
    }
  }
  // الحركة بتخلص على الساعة الوهمية، فتقدّمها وقت اللقطة رقم مش سباق.
  try {
    await tester.pumpAndSettle(
      const Duration(milliseconds: 16),
      EnginePhase.sendSemanticsUpdate,
      const Duration(seconds: 10),
    );
  } on FlutterError {
    // حركة مالهاش آخر (مؤشر الكتابة في خانة نص مثلًا). مفيش استقرار، لكن
    // فيه مرحلة ثابتة: عدد ثابت من الإطارات على الساعة الوهمية، فالصورة
    // بتفضل دالة في الشجرة مش في الوقت.
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pump(const Duration(milliseconds: 200));
  }
  drainPlatformExceptions(tester);
}

/// بصمة الشجرة: بتتغيّر لما البيانات توصل، وبتفضل زي ما هي لما تستقر.
String _treeSignature(WidgetTester tester) {
  final StringBuffer b = StringBuffer()..write(tester.allWidgets.length);
  for (final Text t in tester.widgetList<Text>(find.byType(Text))) {
    b
      ..write('|')
      ..write(t.data ?? '');
  }
  return b.toString();
}

/// يقارن الشاشة الحالية بالصورة [path] (مثال `shots/nav-01-home.png`).
Future<void> captureShot(WidgetTester tester, String path) async {
  final File baseline = File('test/$path');
  final String name = path.split('/').last.replaceAll('.png', '');
  if (!baseline.existsSync()) {
    final bool previousAutoUpdate = autoUpdateGoldenFiles;
    autoUpdateGoldenFiles = true;
    try {
      await expectLater(find.byType(MaterialApp), matchesGoldenFile(path));
    } finally {
      autoUpdateGoldenFiles = previousAutoUpdate;
    }
    final Directory out = Directory('test/failures')
      ..createSync(recursive: true);
    final File copy = File('${out.path}/${name}_newBaseline.png');
    if (baseline.existsSync()) {
      copy.writeAsBytesSync(baseline.readAsBytesSync());
    }
    _missing.add(path);
    _registerTeardown();
    // قراءة قاعدة لسه شغّالة بعد آخر رسم (فحص النسخة التلقائية)؛ بنسيبها تخلص
    // قبل ما الاختبار يقفل الشجرة، وإلا sqflite بيسيب مؤقت ١٠ ثواني شغّال.
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 120)),
    );
    return;
  }
  try {
    await expectLater(find.byType(MaterialApp), matchesGoldenFile(path));
  } catch (error) {
    if (!recordGoldenFailure(error)) {
      // سطر الفشل بيقول الفرق بالبكسل والنسبة، مش اسم اللقطة بس: الرسالة
      // الافتراضية بتحط الرقم في سطر جوه الخطأ، والملخص كان بيسيب أول سطر.
      final List<String> lines = '$error'.split('\n');
      final String detail = lines
          .firstWhere(
            (String l) => l.contains('Pixel test failed'),
            orElse: () => lines.first,
          )
          .trim();
      _mismatched[name] = detail;
      _registerTeardown();
    }
  }
  // قراءة قاعدة لسه شغّالة بعد آخر رسم (فحص النسخة التلقائية)؛ بنسيبها تخلص
  // قبل ما الاختبار يقفل الشجرة، وإلا sqflite بيسيب مؤقت ١٠ ثواني شغّال.
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 120)),
  );
}

/// بيسجّل فشل مقارنة لقطة بدل ما يوقّف الاختبار عندها.
///
/// فشل `matchesGoldenFile` بيوصل كاستثناء معلّق على الـtester، مش كـthrow من
/// `expectLater`، فأول ما حد يـpump أو يـtakeException بيطلع ويوقف الاختبار —
/// يعني لقطة واحدة كل تشغيل في الملف. بنمسكه هنا ونسجّله، والتيرداون بيفشّل
/// الاختبار بكل اللقطات اللي اتحركت مرة واحدة.
bool recordGoldenFailure(Object error) {
  // فشل اللقطة بيوصل FlutterError («The following assertion was thrown»)،
  // مش TestFailure، فالمطابقة على نص الرسالة نفسه.
  final String text = '$error';
  if (!text.contains('Pixel test failed')) return false;
  final RegExpMatch? match = RegExp(r'Golden "([^"]+)"').firstMatch(text);
  if (match == null) return false;
  final String path = match.group(1)!;
  final String name = path.split('/').last.replaceAll('.png', '');
  _mismatched[name] = text.split('\n').first.trim();
  _registerTeardown();
  return true;
}

/// بيفرّغ الاستثناءات المعلّقة، وبيسمح بس للي جاي من قنوات المنصة الغايبة على
/// الهوست (إشعارات أندرويد وصلاحياتها) — دول مش عيب في التطبيق.
///
/// أي حاجة تانية بتطلع. فشل مقارنة لقطة كان بيتبلع هنا في لقطات كتير،
/// فالاختبار كان بيعدّي والـbaseline بايت. اللقطة اللي مش بتقدر تفشل أسوأ من
/// مفيش لقطة، لأنها بتدّي طمأنينة مش حقيقية.
void drainPlatformExceptions(WidgetTester tester) {
  for (var i = 0; i < 5; i++) {
    final Object? error = tester.takeException();
    if (error == null) return;
    if (error is MissingPluginException || error is PlatformException) {
      continue;
    }
    if (recordGoldenFailure(error)) {
      continue;
    }
    throw error;
  }
}

/// خطوط التطبيق اللي الـtheme بيطلبها: ألكسندريا، الخمس أوزان اللي في
/// assets/fonts/alexandria. أي لقطة بتبوّت التطبيق الحقيقي لازم تحمّلها،
/// وإلا الرندرة بتطلع مربعات فاضية — ودي مش لقطة، دي صورة خط ناقص.
Future<void> loadAlexandria() async {
  // بتسجّل خط التطبيق تحت اسم العيلة اللي التطبيق بيطلبها، عشان اللقطات
  // ترسم بالخط الحقيقي مش بخط احتياطي. الاسم فضل زي ما هو عشان كل
  // الاختبارات بتناديها، والخط نفسه بقى IBM Plex Sans Arabic.
  for (final String weight in <String>[
    'Regular',
    'Medium',
    'SemiBold',
    'Bold',
  ]) {
    final File file = File('assets/fonts/plex/IBMPlexSansArabic-$weight.ttf');
    if (!file.existsSync()) {
      throw StateError('خط مش موجود: ${file.path}');
    }
    final FontLoader loader = FontLoader(AppTheme.fontFamily)
      ..addFont(
        Future<ByteData>.value(
          ByteData.view(Uint8List.fromList(file.readAsBytesSync()).buffer),
        ),
      );
    await loader.load();
  }
}

/// ثيم التطبيق نفسه، عشان أي هارنس لقطات يرسم بنفس ثيم الشاشة الحقيقية.
///
/// قبل كده كل هارنس كان بيبني ThemeData بإيده (لون الكارت وهيكس)، فلما الثيم
/// اتحوّل لـColorScheme الهارنسات فضلت على القيم القديمة — واللقطات بقت
/// صور لهارنس مش للتطبيق.
ThemeData harnessTheme(Brightness brightness) =>
    brightness == Brightness.dark ? AppTheme.dark() : AppTheme.light();
