// نسخة البرنامج اللي بتتسلّم للمستخدم لازم تبدأ من غير أي حسابات. الاختبار ده
// بيمسح قاعدة البيانات ويفتحها من جديد (زي أول تثبيت) ويتأكد إن الجداول فاضية،
// يعني مفيش أي كود بيزرع حسابات تجريبية عند أول تشغيل.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:smart_bank_tracker_egypt/main.dart' as app;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'db_isolation.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(isolateTestDatabases);
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  test('a fresh install starts with no accounts at all', () async {
    await app.DatabaseService.closeSingletonForTesting();
    final String dbPath = p.join(
      await getDatabasesPath(),
      'smart_wallet_egypt_approved.db',
    );
    final File dbFile = File(dbPath);
    if (await dbFile.exists()) {
      await dbFile.delete();
    }

    final accounts = await app.DatabaseService.instance.getAccounts();
    expect(
      accounts,
      isEmpty,
      reason: 'مفيش حسابات تجريبية بتتزرع عند أول تشغيل',
    );

    final txs = await app.DatabaseService.instance.getTransactions();
    expect(txs, isEmpty, reason: 'مفيش معاملات بتتزرع عند أول تشغيل');
  });
}
