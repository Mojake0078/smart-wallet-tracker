// بيولّد فيكستشر قاعدة v6 الحقيقي من كود 1.3.0 نفسه.
//
// ليه من الكود ومش بالإيد: أي فيكستشر مكتوب بالإيد هيكشف ترحيل مكتوب على نفس
// الفهم الغلط. اللي تحت بيفتح قاعدة بالكود اللي شايب في 1.3.0 (version: 6)،
// بيزرع بيانات معروفة عبر الـAPI العامة بتاعته، وبعدين بينسخ الملف زي ما هو
// لـtest/fixtures/db_v6_full.db.
//
// التشغيل (من جذر الريبو على الفرع اللي فيه v6):
//   flutter test tool/make_db_v6_fixture_test.dart
//
// الملف ده مش تحت test/ عن قصد، عشان مايتشغّلش مع الطقم بعد ما الإصدار يبقى 7
// ويعيد كتابة الفيكستشر ببيانات مش v6.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/main.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  test('generate db_v6_full fixture from the 1.3.0 code', () async {
    final Directory dir = Directory.systemTemp.createTempSync('sw_v6_fixture');
    addTearDown(() => dir.deleteSync(recursive: true));
    final String path = '${dir.path}/db_v6_full.db';

    final DatabaseService db = await DatabaseService.openForTesting(path: path);

    await db.addAccount(bankName: 'NBE', accountType: 'bank_account', last4: '4512', initialBalance: 20000);
    await db.addAccount(bankName: 'CIB', accountType: 'credit_card', last4: '6520', initialBalance: 50000);
    await db.addAccount(bankName: 'بنك مصر', accountType: 'bank_account', last4: '3091', initialBalance: 5000);
    await db.addAccount(bankName: 'QNB', accountType: 'debit_card', last4: '3321', initialBalance: 12000);

    await db.addCustomCategory('صيانة');
    await db.addCustomCategory('هدايا', parent: 'shopping');

    final List<List<Object?>> messages = <List<Object?>>[
      <Object?>['NBE', 'تم خصم مبلغ 2,500.00 جم من حسابك رقم ***4512 بتاريخ 10/12/2026 الساعة 14:30 سحب نقدي من ماكينة ATM فرع الهرم. رصيدك المتاح هو 17,500.00 جم.', DateTime.utc(2026, 12, 10, 12, 30)],
      <Object?>['NBE', 'تم إضافة مبلغ 15,000.00 جم إلى حسابك رقم ***4512 بتاريخ 10/12/2026 الساعة 09:15 (تحويل راتب). رصيدك الحالي هو 32,500.00 جم.', DateTime.utc(2026, 12, 10, 7, 15)],
      <Object?>['CIB', 'Your Credit Card ending with 6520 was used for EGP 1,240.50 at CARREFOUR EGYPT on 10-DEC-2026 18:20. Available credit limit is EGP 48,759.50.', DateTime.utc(2026, 12, 10, 16, 20)],
      <Object?>['CIB', 'Your Credit Card ending with 6520 was used for EGP 320.00 at TALABAT EGYPT on 10-DEC-2026 21:05. Available credit limit is EGP 48,439.50.', DateTime.utc(2026, 12, 10, 19, 5)],
      <Object?>['بنك مصر', 'تم خصم مبلغ 640.00 جنيه مصري من حسابك ***3091 سداد فاتورة كهرباء جنوب القاهرة بتاريخ 09/12/2026. رصيدك المتاح 4,360.00 جنيه مصري.', DateTime.utc(2026, 12, 9, 10, 0)],
      <Object?>['QNB', 'تم خصم مبلغ 450.00 جم من بطاقة الخصم المباشر ***3321 مقابل عملية شراء عبر الإنترنت لدى AMAZON.EG بتاريخ 09/12/2026. رصيدك المتاح 11,550.00 جم.', DateTime.utc(2026, 12, 9, 18, 0)],
      <Object?>['InstaPay', 'You have received an Instant Transfer of EGP 3,000.00 from sara.m@instapay to your account ***4512 on 08/12/2026. Ref: 610948990.', DateTime.utc(2026, 12, 8, 13, 0)],
      // رسالة لحساب مش موجود: الصف بيتسجل من غير account_id، وده اللي بيخلي
      // الترحيل لازم يفرّق بين «صف مالوش حساب» و«صف بيتطبق».
      <Object?>['BM', 'تم خصم مبلغ 90.00 جم من حسابك ***9999 مقابل شراء. رصيدك المتاح 1,000.00 جم.', DateTime.utc(2026, 12, 8, 9, 30)],
    ];
    for (final List<Object?> m in messages) {
      await db.processIncomingSms(m[0]! as String, m[1]! as String, receivedAt: m[2]! as DateTime);
    }

    await db.setLastInboxImportAt(DateTime.utc(2026, 12, 11, 8, 0));

    // حساب قديم بيتقفل بمعاملاته: ده اللي بيخلي الفيكستشر يغطي closed_at.
    final List<Map<String, dynamic>> accounts = await db.getAccounts();
    final Map<String, dynamic> bm = accounts.firstWhere((Map<String, dynamic> a) => a['last4'] == '3091');
    await db.replaceAccountWithNewIdentity(
      accountId: bm['id'] as int,
      bankName: 'بنك مصر',
      accountType: 'bank_account',
      last4: '7777',
      balance: (bm['balance'] as num).toDouble(),
    );

    final Database handle = await db.database;
    final int version = await handle.getVersion();
    final List<Map<String, Object?>> tableCounts = <Map<String, Object?>>[
      for (final String table in <String>['accounts', 'transactions', 'custom_categories', 'app_meta'])
        <String, Object?>{'table': table, 'rows': ((await handle.rawQuery('SELECT COUNT(*) AS c FROM $table')).first['c'] as num).toInt()},
    ];
    final List<Map<String, Object?>> balances = await handle.rawQuery(
        'SELECT id, bank_name, account_type, last4, balance, closed_at FROM accounts ORDER BY id');
    final List<Map<String, Object?>> columns = await handle.rawQuery('PRAGMA table_info(transactions)');
    await db.closeForTesting();

    // ignore: avoid_print
    print('FIXTURE version=$version tables=$tableCounts');
    // ignore: avoid_print
    print('FIXTURE accounts=$balances');
    // ignore: avoid_print
    print('FIXTURE transaction_columns=${columns.map((Map<String, Object?> c) => c['name']).toList()}');
    expect(version, 6, reason: 'الفيكستشر لازم يتولّد من كود v6 نفسه');

    final File source = File(path);
    final Directory target = Directory('test/fixtures')..createSync(recursive: true);
    final File copy = await source.copy('${target.path}/db_v6_full.db');
    final String digest = (await Process.run('sha256sum', <String>[copy.path])).stdout.toString().split(' ').first;
    // ignore: avoid_print
    print('FIXTURE written=${copy.path} bytes=${await copy.length()} sha256=$digest');
  });
}
