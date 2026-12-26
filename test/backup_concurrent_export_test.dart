// الباك أب لازم يبقى صورة كاملة، حتى لو اتعمل بالتوازي مع استيراد رسائل.
//
// ده اللي وقع على المحاكي في رن 50479004551: ١٢٠ معاملة اتستوردت كلها
// (saved=120 rows=120)، لكن الباك أب اللي اتطلب في نفس اللحظة كان فيه
// ٢ صفوف بس، لأن exportBackupJson مكانش داخل طابور الكتابة. المستخدم
// بياخد ملف ناقص ويفتكره كامل.
//
// نفس سيناريو integration_test/app_test.dart («concurrent import, read and
// backup») بس على الهوست، عشان يتلقط في الـgate مش على المحاكي بس.
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/main.dart' as app;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'db_isolation.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(isolateTestDatabases);
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  test('باك أب أثناء الاستيراد بيطلع كامل ١٢٠ من ١٢٠', () async {
    final app.DatabaseService db = app.DatabaseService.instance;
    await db.clearAllForTesting();
    await db.addAccount(
      bankName: 'NBE',
      accountType: 'bank_account',
      last4: '1234',
      initialBalance: 100000,
    );

    final imports = <Future<bool>>[
      for (var i = 0; i < 120; i++)
        db.processIncomingSms(
          'NBE',
          'تم خصم مبلغ ${1 + i}.00 جم من بطاقتك ***1234 لدى MERCHANT$i',
          receivedAt: DateTime.utc(2026, 12, 10).add(Duration(minutes: i)),
        ),
    ];
    final reads = <Future<void>>[
      for (var i = 0; i < 20; i++)
        db.getTransactions().then((rows) => rows.length),
    ];
    final backups = <Future<String>>[
      for (var i = 0; i < 3; i++) db.exportBackupJson(),
    ];

    final saved = await Future.wait(imports);
    await Future.wait(reads);
    final exported = await Future.wait(backups);

    final rows = await db.getTransactions();
    expect(saved.where((ok) => ok).length, 120);
    expect(rows, hasLength(120));

    for (final String json in exported) {
      final parsed = jsonDecode(json) as Map<String, dynamic>;
      expect((parsed['transactions'] as List), hasLength(120));
      expect((parsed['accounts'] as List), hasLength(1));
    }
  });
}
