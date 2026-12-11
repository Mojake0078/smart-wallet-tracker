import 'dart:io';

import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// Gives this test process its own databases directory.
///
/// `flutter test` runs test files concurrently, and every file that touches
/// `DatabaseService` otherwise opens the same sqlite file under
/// `.dart_tool/sqflite_common_ffi/databases`, which makes parallel runs fail
/// with "database is locked". Isolating the directory per process keeps each
/// file's database to itself without changing what any test asserts.
Future<void> isolateTestDatabases() async {
  final Directory dir = await Directory.systemTemp.createTemp('swt_db_');
  await databaseFactory.setDatabasesPath(dir.path);
}
