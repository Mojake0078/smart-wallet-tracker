// حارس: أي هارنس لقطات بيرسم بثيم التطبيق (harnessTheme) مش بثيم يبنيه بإيده.
//
// السبب حقيقي وحصل: الثيم اتحوّل من cardColor لهيكس لـColorScheme، و14 هارنس
// كانوا بانين ThemeData بأنفسهم، فاللقطات فضلت شغالة لكن بقت صور لهارنس قديم
// مش للتطبيق — وواحد منها ادّى فرق 90% في لقطة الكلمات من غير أي تغيير حقيقي.
//
// الحارس ده مابيعرفش أسماء. بيسأل سؤالين على الكود نفسه:
//   ١) الملف بيبني ThemeData بإيده؟ (theme:/darkTheme: ThemeData( أو cardColor:)
//   ٢) لو بيبني، هو معلن استثناؤه جوّاه ولا لأ؟
//
// الاستثناء بيتكتب في الملف نفسه:  // harness-theme-exempt: السبب
// عشان لو الملف اتسمى غيره أو اتنقل، الاستثناء يفضل معاه — والاسم مابيبقاش
// جزء من الحارس. والاستثناء اللي مابقاش له لزوم (الملف مابقاش بيبني ثيم)
// بيفشّل الحارس كمان، عشان القايمة ماتتقادمش في أي اتجاه.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// أقل طول لسبب الاستثناء — «لأنه» مش سبب.
const int _minReason = 12;

/// تعريف الثيم نفسه: مصدر الحقيقة، مش مستهلك.
final RegExp _definition = RegExp(r'ThemeData\s+harnessTheme\s*\(');

/// بناء ثيم بإيده.
final RegExp _builds = RegExp(
  r'(?:^|[^A-Za-z])(?:theme|darkTheme)\s*:\s*ThemeData\(',
);

/// إعلان الاستثناء جوّه الملف، بسبب مكتوب.
final RegExp _exempt = RegExp(
  r'^//[ \t]*harness-theme-exempt[ \t]*:[ \t]*(.*)$',
  multiLine: true,
);

/// الكود من غير تعليقات ومن غير نصوص.
///
/// من غير ده الحارس بيطابق نفسه: نمط `ThemeData(` مكتوب جوّاه كنص، فبيعتبر
/// نفسه مخالف. وبيطابق كمان أي ملف بيشرح القاعدة في تعليق.
String _code(String source) {
  final StringBuffer out = StringBuffer();
  bool inLine = false;
  bool inBlock = false;
  String? quote;
  for (int i = 0; i < source.length; i++) {
    final String c = source[i];
    final String next = i + 1 < source.length ? source[i + 1] : '';
    if (inLine) {
      if (c == '\n') {
        inLine = false;
        out.write('\n');
      }
      continue;
    }
    if (inBlock) {
      if (c == '*' && next == '/') {
        inBlock = false;
        i++;
      }
      continue;
    }
    if (quote != null) {
      if (c == '\\') {
        i++;
        continue;
      }
      if (c == quote) quote = null;
      continue;
    }
    if (c == '/' && next == '/') {
      inLine = true;
      i++;
      continue;
    }
    if (c == '/' && next == '*') {
      inBlock = true;
      i++;
      continue;
    }
    if (c == "'" || c == '"') {
      quote = c;
      continue;
    }
    out.write(c);
  }
  return out.toString();
}

void main() {
  test('capture harnesses render with the app theme', () {
    final List<String> offenders = <String>[];
    int scanned = 0;

    for (final FileSystemEntity entity in Directory(
      'test',
    ).listSync(recursive: true)) {
      if (entity is! File || !entity.path.endsWith('.dart')) continue;
      final String source = entity.readAsStringSync();
      final String code = _code(source);
      scanned++;

      // مصدر الثيم نفسه مش مخالف.
      if (_definition.hasMatch(code)) continue;

      final bool builds = _builds.hasMatch(code) || code.contains('cardColor:');
      final RegExpMatch? exempt = _exempt.firstMatch(source);
      final String reason = (exempt?.group(1) ?? '').trim();

      if (builds && exempt == null) {
        offenders.add('${entity.path}: بيبني ThemeData بدل harnessTheme');
      } else if (builds && reason.length < _minReason) {
        offenders.add('${entity.path}: استثناء من غير سبب واضح');
      } else if (!builds && exempt != null) {
        offenders.add(
          '${entity.path}: استثناء مابقاش له لزوم — '
          'الملف مابقاش بيبني ثيم، فاشيله',
        );
      }
    }

    // لو المسح نفسه اتكسر (مجلد غلط، مش recursive)، الاختبار ده بيفشل بدل
    // ما يعدّي وهو مش شايف حاجة.
    expect(
      scanned,
      greaterThan(150),
      reason: 'المسح لاقى $scanned ملف بس — الحارس مش شايف الشجرة كلها',
    );

    expect(
      offenders,
      isEmpty,
      reason:
          'هارنسات اللقطات لازم تاخد الثيم من harnessTheme عشان '
          'اللقطة تفضل صورة للتطبيق:\n${offenders.join('\n')}',
    );
  });

  test('الحارس بيشوف الملفات اللي جوّه مجلدات كمان', () {
    final List<String> nested = <String>[];
    for (final FileSystemEntity entity in Directory(
      'test',
    ).listSync(recursive: true)) {
      if (entity is File && entity.path.endsWith('.dart')) {
        final String rel = entity.path.substring('test/'.length);
        if (rel.contains('/')) nested.add(rel);
      }
    }
    expect(
      nested,
      isNotEmpty,
      reason:
          'مفيش ملفات في مجلدات فرعية — لو المسح بقى غير recursive '
          'الحارس هيبقى أعمى عن ${nested.length} ملف',
    );
  });
}
