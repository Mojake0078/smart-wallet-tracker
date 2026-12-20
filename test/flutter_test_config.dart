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
import 'package:flutter_test/flutter_test.dart';

import 'shot_helper.dart';

Future<void> _loadFont(String path, String family) async {
  final File file = File(path);
  if (!file.existsSync()) return;
  final FontLoader loader = FontLoader(family)
    ..addFont(Future<ByteData>.value(
        ByteData.view(Uint8List.fromList(file.readAsBytesSync()).buffer)));
  await loader.load();
}

Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  TestWidgetsFlutterBinding.ensureInitialized();
  // مقارنة اللقطات بتتظبط هنا: أي ملف اختبار بيلتزم بالسماحية، مش بس اللي
  // بينادي captureShot.
  goldenFileComparator =
      TolerantGoldenComparator(Uri.directory('${Directory.current.path}/test/'));
  await _loadFont('assets/fonts/phosphor/Phosphor-Regular.ttf', 'Phosphor');
  await _loadFont('assets/fonts/phosphor/Phosphor-Fill.ttf', 'PhosphorFill');
  await testMain();
}
