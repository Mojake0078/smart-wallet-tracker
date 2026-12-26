// الترقية لإصدار 16: الذيل اللي اتخزن من قدام رقم المحفظة بيتصلّح، وأي حساب
// الدليل عليه مش موجود بيتساب زي ما هو.
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/main.dart' as app;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'db_isolation.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(isolateTestDatabases);
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  test(
    'بيصلّح الذيل المقطوع من قدام رقم المحفظة، وبيسيب اللي مالوش دليل',
    () async {
      final app.DatabaseService db = app.DatabaseService.instance;
      await db.clearAllForTesting();
      final Database raw = await db.database;
      expect(await raw.getVersion(), 20);

      Future<int> add(
        String bank,
        String type,
        String last4, {
        String? wallet,
      }) async {
        return raw.insert('accounts', <String, Object?>{
          'bank_name': bank,
          'account_type': type,
          'last4': last4,
          'balance': 0,
          'wallet_number': wallet,
        });
      }

      final int broken = await add(
        'فودافون كاش',
        'wallet',
        '0101',
        wallet: '01012345678',
      );
      final int noNumber = await add('CIB', 'debit_card', '0101');
      final int notPrefix = await add(
        'NBE',
        'wallet',
        '9999',
        wallet: '01012345678',
      );
      final int already = await add(
        'اتصالات كاش',
        'wallet',
        '5678',
        wallet: '01012345678',
      );

      await app.DatabaseService.repairWalletTailPrefixes(raw);

      final Map<int, String> tails = <int, String>{
        for (final Map<String, dynamic> row in await db.getAccounts())
          row['id'] as int: '${row['last4']}',
      };
      expect(tails[broken], '5678', reason: 'ذيله كان بادئة لرقمه، فاتصلح');
      expect(tails[noNumber], '0101', reason: 'مالوش رقم، فمفيش دليل');
      expect(tails[notPrefix], '9999', reason: 'ذيله مش بادئة لرقمه');
      expect(tails[already], '5678', reason: 'كان صح أصلاً');
    },
  );
}
