// لقطة شاشة واحدة تُقارَن بصورة مرجعية في test/shots.
//
// الصورة المرجعية الغايبة مش «تخطي»: لو الملف مش موجود، اللقطة بتترسم وتتكتب
// في test/failures عشان تتاخد وتتكومّت، والاختبار بيفشل باسم اللقطة. التخطي
// الصامت كان بيخلّي سويت كاملة تبان خضرا وهي مش بتقارن حاجة.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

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
    fail('مفيش صورة مرجعية لـ $path. '
        'اللقطة اتحفظت في test/failures/${name}_newBaseline.png — '
        'خدها وحطها في test/shots/$name.png.');
  }
  await expectLater(find.byType(MaterialApp), matchesGoldenFile(path));
}
