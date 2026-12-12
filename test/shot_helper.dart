// لقطة شاشة واحدة تُقارَن بصورة مرجعية في test/shots.
//
// الصورة المرجعية الغايبة مش «تخطي»: لو الملف مش موجود، اللقطة بتترسم وتتكتب
// في test/failures عشان تتاخد وتتكومّت، والاختبار بيفشل باسم اللقطة. التخطي
// الصامت كان بيخلّي سويت كاملة تبان خضرا وهي مش بتقارن حاجة.
//
// الفشل بيتأجّل لآخر الاختبار عن قصد: كده تشغيل واحد بيطلّع كل الصور الغايبة
// في السويت، بدل تشغيل لكل صورة.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

final Set<String> _missing = <String>{};
bool _teardownRegistered = false;

/// يقارن الشاشة الحالية بالصورة [path] (مثال `shots/nav-01-home.png`).
Future<void> captureShot(WidgetTester tester, String path) async {
  final File baseline = File('test/$path');
  if (!baseline.existsSync()) {
    final bool previousAutoUpdate = autoUpdateGoldenFiles;
    autoUpdateGoldenFiles = true;
    try {
      await expectLater(find.byType(MaterialApp), matchesGoldenFile(path));
    } finally {
      autoUpdateGoldenFiles = previousAutoUpdate;
    }
    final String name = path.split('/').last.replaceAll('.png', '');
    final Directory out = Directory('test/failures')..createSync(recursive: true);
    final File copy = File('${out.path}/${name}_newBaseline.png');
    if (baseline.existsSync()) {
      copy.writeAsBytesSync(baseline.readAsBytesSync());
    }
    _missing.add(path);
    if (!_teardownRegistered) {
      _teardownRegistered = true;
      addTearDown(() {
        if (_missing.isEmpty) return;
        final List<String> gone = _missing.toList()..sort();
        _missing.clear();
        _teardownRegistered = false;
        fail('مفيش صورة مرجعية لـ ${gone.length} لقطة: ${gone.join(', ')}. '
            'الصور اتحفظت في test/failures كـ <الاسم>_newBaseline.png — '
            'خدها وحطها في نفس المسار اللي فوق تحت test/.');
      });
    }
    return;
  }
  await expectLater(find.byType(MaterialApp), matchesGoldenFile(path));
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
    throw error;
  }
}
