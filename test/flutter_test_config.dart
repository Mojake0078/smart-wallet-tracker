// إعداد لكل اختبار في الرن: خطوط الأيقونات بتتحمّل هنا مرة واحدة.
//
// من غير كده أي أيقونة من Phosphor بتترسم مربع فاضي في اللقطات، واللقطة
// بتورّي التطبيق مكسور وهو سليم على الجهاز. الخطوط نصية (زي Alexandria)
// بتيجي من خطوط النظام اللي الـCI بيثبتها، لكن خط الأيقونات أصل في الريبو
// ومحدش بيحمّله، فكان لازم يتحمّل هنا.
import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

Future<void> _loadFont(String path, String family) async {
  final File file = File(path);
  if (!file.existsSync()) return;
  final FontLoader loader = FontLoader(family)
    ..addFont(
      Future<ByteData>.value(
        ByteData.view(Uint8List.fromList(file.readAsBytesSync()).buffer),
      ),
    );
  await loader.load();
}

Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  TestWidgetsFlutterBinding.ensureInitialized();
  // المؤشر ثابت: خانة النص بترسم مؤشرها في طور متحرك، فاللقطة بتختلف من رن
  // لرن بفرق بكسلات (378 بكسل في name-01) من غير أي تغيير في الكود. تثبيت
  // المؤشر بيخلّي الإطار دالة في الشجرة، والمقارنة تفضل صارمة.
  EditableText.debugDeterministicCursor = true;
  await _loadFont('assets/fonts/phosphor/Phosphor-Regular.ttf', 'Phosphor');
  await _loadFont('assets/fonts/phosphor/Phosphor-Fill.ttf', 'PhosphorFill');
  await testMain();
}
