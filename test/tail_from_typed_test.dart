// خانة الرقم بتحفظ آخر أربع خانات من اللي المستخدم كتبه، مش أولهم.
//
// السيناريو اللي اتظبط: حساب بيتضاف برقم كامل، والرسالة جاية بآخر أربعة من
// الرقم ده. قبل الإصلاح كان الذيل بيتحفظ «0101» (أول أربع من الرقم)، فالمزامنة
// ما كانتش بتلاقي حاجة أبدًا.
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/account_sync.dart';
import 'package:smart_bank_tracker_egypt/last4.dart';
import 'package:smart_bank_tracker_egypt/main.dart' as app;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'db_isolation.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(isolateTestDatabases);
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  test('trailingLast4 بياخد آخر أربعة، ويسيب الأربع خانات زي ما هي', () {
    expect(trailingLast4('01012345678'), '5678');
    expect(trailingLast4('+20 101 234 5678'), '5678');
    expect(trailingLast4('٠١٠١٢٣٤٥٦٧٨'), '5678');
    expect(trailingLast4('6520'), '6520');
    expect(trailingLast4('A4B2'), 'A4B2');
    expect(trailingLast4('X675'), 'X675');
    expect(trailingLast4(' 65 20 '), '6520');
    expect(trailingLast4('0101'), '0101');
    expect(digitsOnly('+20 101 234 5678'), '201012345678');
    expect(digitsOnly('٠١٠١٢٣٤٥٦٧٨'), '01012345678');
  });

  test('حساب اتضاف برقم كامل: الذيل آخر أربعة والرسالة بتتربط بيه', () async {
    final app.DatabaseService db = app.DatabaseService.instance;
    await db.clearAllForTesting();
    await db.importSms(
      'CIB',
      'تم خصم مبلغ 250.00 جم من بطاقتك ***5678 لدى CARREFOUR.',
      receivedAt: DateTime(2026, 12, 10, 20, 0),
    );
    await db.addAccount(
      bankName: 'البنك التجاري الدولي - CIB',
      accountType: 'debit_card',
      last4: '01012345678',
      initialBalance: 5000,
    );
    final Map<String, dynamic> acc = (await db.getAccounts()).single;
    expect(acc['last4'], '5678');
    final AccountSyncPreview plan = await db.previewAccountSync();
    expect(plan.links.length, 1);
    await db.applyAccountSync(plan, AccountSyncMode.linkAndAdjust);
    expect(
      ((await db.getAccounts()).single['balance'] as num).toDouble(),
      4750,
    );
  });
}
