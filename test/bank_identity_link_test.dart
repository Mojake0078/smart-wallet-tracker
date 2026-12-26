// هوية البنك جدول واحد: اللي البادچ بيعرضه هو اللي قاعدة الربط بتقبله.
//
// الاختبار بيمشي على السجل كله (البنوك والمحافظ): كل كود وكل اسم عربي لازم
// يرجع لنفسه، وكل مرسل البادچ بيعرفه لازم قاعدة الربط تعرف تربط بيه حساب
// بنفس الهوية — طالما الرسالة فيها ذيل مطابق.
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/bank_directory.dart';
import 'package:smart_bank_tracker_egypt/main.dart' as app;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'db_isolation.dart';

const String _tail = '4512';

String _messageWithTail() =>
    'Purchase of EGP 120.00 on card ***$_tail at UBER EGYPT on 10/12/2026 22:10.';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(isolateTestDatabases);
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  test('كل اسم في السجل بيرجع لنفسه', () {
    final List<String> wrong = <String>[];
    for (final BankEntry entry in kEgyptDirectory) {
      final BankEntry? byArabic = bankEntryFor(entry.nameAr);
      if (byArabic?.number != entry.number) {
        wrong.add('${entry.nameAr} → ${byArabic?.number}');
      }
    }
    expect(wrong, isEmpty, reason: 'أسماء بترجع لبنك تاني: $wrong');
  });

  test('كل مرسل البادچ بيعرفه، الربط بيعرفه', () async {
    final app.DatabaseService db = app.DatabaseService.instance;
    final List<String> broken = <String>[];
    for (final BankEntry entry in kEgyptDirectory) {
      final List<String> senders = <String>[...entry.codes, entry.nameAr];
      for (final String sender in senders) {
        final BankEntry? badge = bankEntryFor(sender);
        // المرسل اللي البادچ نفسه مش عارفه مش موضوع الاختبار: الاتنين
        // بيتفقوا إنهم مش عارفينه.
        if (badge == null || badge.number != entry.number) continue;
        await db.clearAllForTesting();
        await db.addAccount(
          bankName: entry.nameAr,
          accountType: entry.number >= 101 ? 'wallet' : 'debit_card',
          last4: _tail,
          initialBalance: 10000,
        );
        final int accountId = (await db.getAccounts()).single['id'] as int;
        await db.importSms(
          sender,
          _messageWithTail(),
          receivedAt: DateTime(2026, 12, 10, 22, 0),
        );
        final Map<String, dynamic> row = (await db.getTransactions()).single;
        if (row['account_id'] != accountId) {
          broken.add(
            '$sender (بادچ ${badge.number}) → ربط ${row['account_id']}',
          );
        }
      }
    }
    expect(
      broken,
      isEmpty,
      reason: 'مرسلين البادچ بيعرفهم والربط بيرفضهم: $broken',
    );
  });

  test('«الأهلي» و«AlAhly» و«Ahly» بادچ وربط متفقين', () async {
    final app.DatabaseService db = app.DatabaseService.instance;
    for (final String sender in <String>['الأهلي', 'AlAhly', 'Ahly', 'NBE']) {
      expect(bankEntryFor(sender)?.number, 2, reason: 'بادچ $sender');
      await db.clearAllForTesting();
      await db.addAccount(
        bankName: 'البنك الأهلي المصري - NBE',
        accountType: 'debit_card',
        last4: _tail,
        initialBalance: 10000,
      );
      final int accountId = (await db.getAccounts()).single['id'] as int;
      await db.importSms(
        sender,
        _messageWithTail(),
        receivedAt: DateTime(2026, 12, 10, 22, 0),
      );
      expect(
        (await db.getTransactions()).single['account_id'],
        accountId,
        reason: 'مرسل $sender معروف كـ NBE ومابيربطش',
      );
    }
  });

  test('الذيل شرط: مرسل معروف من غير ذيل مابيربطش', () async {
    final app.DatabaseService db = app.DatabaseService.instance;
    await db.clearAllForTesting();
    await db.addAccount(
      bankName: 'البنك الأهلي المصري - NBE',
      accountType: 'debit_card',
      last4: _tail,
      initialBalance: 10000,
    );
    await db.importSms(
      'الأهلي',
      'Purchase of EGP 120.00 at UBER EGYPT on 10/12/2026 22:10.',
      receivedAt: DateTime(2026, 12, 10, 22, 0),
    );
    expect(
      (await db.getTransactions()).single['account_id'],
      isNull,
      reason: 'من غير ذيل مفيش ربط، حتى لو المرسل معروف',
    );
  });

  test('نفس الذيل في بنكين مختلفين: الربط بيمشي على هوية المرسل', () async {
    final app.DatabaseService db = app.DatabaseService.instance;
    await db.clearAllForTesting();
    await db.addAccount(
      bankName: 'البنك الأهلي المصري - NBE',
      accountType: 'debit_card',
      last4: _tail,
      initialBalance: 10000,
    );
    await db.addAccount(
      bankName: 'البنك التجاري الدولي - CIB',
      accountType: 'credit_card',
      last4: _tail,
      initialBalance: 10000,
    );
    final int nbeId =
        (await db.getAccounts()).firstWhere(
              (Map<String, dynamic> a) => '${a['bank_name']}'.contains('NBE'),
            )['id']
            as int;
    await db.importSms(
      'الأهلي',
      _messageWithTail(),
      receivedAt: DateTime(2026, 12, 10, 22, 0),
    );
    expect(
      (await db.getTransactions()).single['account_id'],
      nbeId,
      reason: 'الذيل موجود في بنكين، والمرسل بيقول أنهي واحد',
    );
  });
}
