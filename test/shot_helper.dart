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
      lines.add('مفيش صورة مرجعية لـ ${gone.length} لقطة: ${gone.join(', ')}. '
          'الصور اتحفظت في test/failures كـ <الاسم>_newBaseline.png — '
          'خدها وحطها في نفس المسار اللي فوق تحت test/.');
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

/// بيقدّم الزمن الحقيقي شوية مع كل دورة، لحد ما شغل القاعدة يخلص.
///
/// pump لوحده بيقدّم الساعة الوهمية بس، وقراءة التحليلات بتحصل في زمن حقيقي،
/// فالصفحة كانت بتتصوّر وهي لسه فاضية رغم إن الصفوف في القاعدة.
Future<void> pumpRealTime(WidgetTester tester,
    {int rounds = 12, int stepMs = 300}) async {
  for (var i = 0; i < rounds; i++) {
    await tester
        .runAsync(() => Future<void>.delayed(Duration(milliseconds: stepMs)));
    await tester.pump(const Duration(milliseconds: 150));
  }
}

/// بيثبّت تواريخ الصفوف قبل ما الواجهة تتفتح.
///
/// الصف بيعرض تاريخ التسجيل، والتسجيل بياخد DateTime.now() وقت الاستيراد،
/// فلقطة اتاخدت الساعة ١١:٥٠ بالليل بتختلف عن اللي بعدها بساعة من غير أي
/// تغيير في الكود (12/12 مقابل 13/12). صورة بتتحرك كل يوم مش مرجع.
Future<void> pinRowDates(DatabaseService db) async {
  final raw = await db.database;
  await raw.rawUpdate(
    'UPDATE transactions SET received_at = ?, created_at = ?',
    <Object?>['2026-12-10T21:05:00.000', '2026-12-10T21:05:00.000'],
  );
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
    final Directory out = Directory('test/failures')..createSync(recursive: true);
    final File copy = File('${out.path}/${name}_newBaseline.png');
    if (baseline.existsSync()) {
      copy.writeAsBytesSync(baseline.readAsBytesSync());
    }
    _missing.add(path);
    _registerTeardown();
  // قراءة قاعدة لسه شغّالة بعد آخر رسم (فحص النسخة التلقائية)؛ بنسيبها تخلص
  // قبل ما الاختبار يقفل الشجرة، وإلا sqflite بيسيب مؤقت ١٠ ثواني شغّال.
  await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 120)));
    return;
  }
  try {
    await expectLater(find.byType(MaterialApp), matchesGoldenFile(path));
  } catch (error) {
    if (!recordGoldenFailure(error)) {
      _mismatched[name] = '$error'.split('\n').first.trim();
      _registerTeardown();
    }
  }
  // قراءة قاعدة لسه شغّالة بعد آخر رسم (فحص النسخة التلقائية)؛ بنسيبها تخلص
  // قبل ما الاختبار يقفل الشجرة، وإلا sqflite بيسيب مؤقت ١٠ ثواني شغّال.
  await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 120)));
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
      ..addFont(Future<ByteData>.value(
          ByteData.view(Uint8List.fromList(file.readAsBytesSync()).buffer)));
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
