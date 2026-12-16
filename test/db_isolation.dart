import 'dart:io';

import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:smart_bank_tracker_egypt/main.dart' show DatabaseService;
import 'package:smart_bank_tracker_egypt/user_name.dart';

/// Gives this test process its own databases directory.
///
/// `flutter test` runs test files concurrently, and every file that touches
/// `DatabaseService` otherwise opens the same sqlite file under
/// `.dart_tool/sqflite_common_ffi/databases`, which makes parallel runs fail
/// with "database is locked". Isolating the directory per process keeps each
/// file's database to itself without changing what any test asserts.
///
/// The same setup answers the first-run name prompt, because none of the tests
/// that call this are about it: without the flag every test that opens the app
/// would render the dialog on top of the home screen and every home screenshot
/// baseline would move. `test/user_name_test.dart` clears the flag itself when
/// it wants the first-run flow.
Future<void> isolateTestDatabases() async {
  final Directory dir = await Directory.systemTemp.createTemp('swt_db_');
  await databaseFactory.setDatabasesPath(dir.path);
  await markUserNameAsked(DatabaseService.instance);
}
