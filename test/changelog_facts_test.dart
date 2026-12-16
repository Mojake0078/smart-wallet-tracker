// الأرقام اللي سجل التغييرات بيقولها لازم تطلع من العينة نفسها.
//
// `test/benchmark_500_test.dart` بيثبت الأرقام على قيمها، لكنه مابيقراش النص:
// لو الجملة في `CHANGELOG.md` اتغيّرت لرقم غلط، الاختبار بيفضل أخضر والنص
// بيغلط. الاختبار ده بيقفل الفجوة: بيشغّل العينة الحقيقية، وبيقرا الرقم من
// الجملة اللي في الملف، وبيقارن الاتنين. أي انحراف — في الكود أو في النص —
// بيوقّعه.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'benchmark_500_test.dart' show lastReport, runFixture;
import 'db_isolation.dart';

/// أرقام عربية-هندية (٤٤٢) لأرقام لاتينية (442)، عشان النص يتقري بنفس الكود
/// اللي بيقري الأرقام اللي الكود بطلعها.
String westernDigits(String input) {
  const String arabicIndic = '٠١٢٣٤٥٦٧٨٩';
  final StringBuffer out = StringBuffer();
  for (final int rune in input.runes) {
    final int index = arabicIndic.indexOf(String.fromCharCode(rune));
    out.write(index >= 0 ? '$index' : String.fromCharCode(rune));
  }
  return out.toString();
}

/// كل الأرقام اللي في سطر، بالترتيب.
List<int> numbersIn(String line) => RegExp(r'\d+')
    .allMatches(westernDigits(line))
    .map((RegExpMatch m) => int.parse(m.group(0)!))
    .toList(growable: false);

/// السطر الوحيد اللي فيه [needle]. مش موجود أو متكرر = فشل واضح، مش صفر.
String lineContaining(String text, String needle) {
  final List<String> hits = <String>[
    for (final String line in const LineSplitter().convert(text))
      if (line.contains(needle)) line,
  ];
  expect(hits, hasLength(1),
      reason: 'CHANGELOG.md لازم يكون فيه سطر واحد فيه «$needle» — '
          'الاختبار ده بيقارن أرقامه، فسطر ناقص أو مكرر معناه إنه مش بيفحص حاجة');
  return hits.single;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(isolateTestDatabases);
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  test('the numbers in the changelog sentence are the fixture facts', () async {
    await runFixture();
    final Map<String, dynamic> report = lastReport!;

    final int total = report['total'] as int;
    final int saved = report['saved'] as int;
    final int rejected = report['rejected'] as int;
    final int pending = report['review_queue_pending'] as int;
    final Map<String, dynamic> composition =
        report['review_queue_composition'] as Map<String, dynamic>;
    final int otp = composition['otp'] as int;
    final int declined = composition['declined'] as int;
    final int marketing = composition['marketing'] as int;
    final int balanceOnly = composition['balance_only'] as int;
    final Map<String, int> months = (report['saved_by_month']
            as Map<String, dynamic>)
        .map((String k, dynamic v) => MapEntry<String, int>(k, v as int));

    final String changelog = File('CHANGELOG.md').readAsStringSync();

    // «على عينة اختبار من ٥٠٠ رسالة: ٤٤٢ اتسجلت، ٥٨ اترمت، و٣ بس فضلوا في المراجعة.»
    final List<int> totals =
        numbersIn(lineContaining(changelog, 'عينة اختبار من'));
    expect(totals, <int>[total, saved, rejected, pending],
        reason: 'الجملة في CHANGELOG.md لازم تقول $total/$saved/$rejected/'
            '$pending زي ما العينة طلعت، مش العكس');

    // «الـ٥٨: ٣٤ كود تحقق، ١٢ مرفوضة، ٩ إعلانات، ٣ رصيد.»
    final List<int> split =
        numbersIn(lineContaining(changelog, 'إعلانات،'));
    expect(split, <int>[rejected, otp, declined, marketing, balanceOnly],
        reason: 'تقسيم الـ$rejected لازم يطابق العينة: $otp كود تحقق، '
            '$declined مرفوضة، $marketing إعلانات، $balanceOnly رصيد');

    // جدول الشهور مش مكتوب في نص المستخدم لسه، فبيتثبت هنا: نفس الاختبار
    // اللي بيقارن الجملة هو اللي بيمسك لو توزيع الشهور اتحرك مع تغيير في
    // الكود أو في العينة.
    expect(months, <String, int>{
      '2026-07': 46,
      '2026-08': 104,
      '2026-09': 72,
      '2026-10': 94,
      '2026-11': 94,
      '2026-12': 32,
    }, reason: 'توزيع الـ$saved رسالة اللي اتسجلت على شهور تاريخ الرسالة');
    expect(months.values.fold<int>(0, (int a, int b) => a + b), saved,
        reason: 'مجموع جدول الشهور لازم يساوي اللي اتسجل');
    expect(total, saved + rejected,
        reason: 'كل رسالة في العينة إما اتسجلت أو اترمت');
    expect(otp + declined + marketing + balanceOnly, rejected,
        reason: 'تقسيم الـ$rejected لازم يغطيه كله');
  }, timeout: const Timeout(Duration(minutes: 10)));

  test('westernDigits reads the changelog digits', () {
    // الاختبار اللي فوق بيعتمد على التحويل ده؛ لو اتكسر، الأرقام كلها هتبقى
    // صفر ومفيش مقارنة بتحصل.
    expect(westernDigits('٥٠٠ رسالة، ٤٤٢ اتسجلت و٣'), '500 رسالة، 442 اتسجلت و3');
    expect(numbersIn('الـ٥٨: ٣٤ كود تحقق، ١٢ مرفوضة، ٩ إعلانات، ٣ رصيد'),
        <int>[58, 34, 12, 9, 3]);
  });
}
