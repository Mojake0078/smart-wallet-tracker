// مكان ملف الطابور على الجهاز.
//
// جوه مساحة التطبيق الخاصة (نفس مجلد قواعد البيانات)، فمحتاجش أي صلاحية
// تخزين، وبيتمسح مع التطبيق نفسه — وده مقبول لإدخالات عمرها ٧ أيام.
library;

import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

/// مجلد الطابور، بيتعمل لو مش موجود.
Future<Directory> oraQueueDirectory() async {
  final String base = await getDatabasesPath();
  return Directory(p.join(base, 'ora_ingest_a'));
}
