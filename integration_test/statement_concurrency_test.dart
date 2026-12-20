// تأكيد إن كشف الحساب بيقرا الصفوف والعدد مع بعض — على جهاز فعلي مش الهوست بس.
//
// بيشتغل بأمر:
//   flutter test integration_test/statement_concurrency_test.dart -d <device>
// وبيسيب سطر RESULT_STATEMENT_CONCURRENCY في اللوج عشان CI يقراه.
//
// الفكرة: بنمسك طابور الكتابة بكاتب واقف على بوابة، وبنطلب كشف الحساب في نفس
// اللحظة. لو القراءة مش جوّه الطابور، الشاشة بتقرا العدد قبل ما الكتابة تخلص
// فبيطلع «٥ من ٢٠٥» اللي مابيطابقش. الاختبار بيثبت إن الطلب **استنى**، وإن
// اللي رجع بعد كده العدد فيه = عدد الصفوف.
import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:smart_bank_tracker_egypt/main.dart';
import 'package:smart_bank_tracker_egypt/statement_page.dart';
import 'package:sqflite/sqflite.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('كشف الحساب بيستنى الكتابة الجارية والعدد بيطابق الصفوف',
      (WidgetTester tester) async {
    final DatabaseService db = DatabaseService.instance;
    await tester.runAsync(() async {
      await db.clearAllForTesting();
      await db.addAccount(
        bankName: 'NBE',
        accountType: 'bank_account',
        last4: '9911',
        initialBalance: 5000,
      );
      final List<Map<String, dynamic>> accounts = await db.getAccounts();
      final int accountId = (accounts.single['id'] as num).toInt();
      final Database raw = await db.database;

      // صف واحد قبل الكتابة، عشان الكشف يبقى فيه حاجة يقراها.
      await raw.insert('transactions', <String, Object?>{
        'account_id': accountId,
        'title': 'BEFORE',
        'type': 'debit',
        'amount': 10000,
        'category': 'مصاريف عامة',
        'raw_sms': 'تم خصم 100.00 جم',
        'received_at': DateTime.utc(2026, 12, 10, 12).toIso8601String(),
        'created_at': DateTime.utc(2026, 12, 10, 12).toIso8601String(),
      });

      final Completer<void> gate = Completer<void>();
      // كاتب واخد الطابور: بيكتب صفين وبعدين بيستنى البوابة.
      final Future<void> held = db.serializedWrite(() async {
        for (int i = 0; i < 2; i++) {
          await raw.insert('transactions', <String, Object?>{
            'account_id': accountId,
            'title': 'DURING-$i',
            'type': 'debit',
            'amount': 2500,
            'category': 'مصاريف عامة',
            'raw_sms': 'تم خصم 25.00 جم',
            'received_at': DateTime.utc(2026, 12, 11, 12).toIso8601String(),
            'created_at': DateTime.utc(2026, 12, 11, 12).toIso8601String(),
          });
        }
        await gate.future;
      });

      bool loaded = false;
      final Future<StatementSlice> load = loadStatementFromDatabase(
        accountId,
        DateTime.utc(2026, 12, 1),
        DateTime.utc(2027, 1, 1),
      ).then((StatementSlice slice) {
        loaded = true;
        return slice;
      });

      await Future<void>.delayed(const Duration(milliseconds: 300));
      final bool waited = !loaded;

      gate.complete();
      await held;
      final StatementSlice slice = await load;

      expect(waited, isTrue, reason: 'الطلب لازم يستنى الكتابة اللي في الطابور');
      expect(slice.total, slice.rows.length,
          reason: 'العدد لازم يطابق الصفوف اللي في الإيد');
      expect(slice.total, 3, reason: 'الصف الأول + الصفين اللي اتكتبوا');

      // ignore: avoid_print
      print('RESULT_STATEMENT_CONCURRENCY >>> waited=$waited '
          'total=${slice.total} rows=${slice.rows.length}');
    });
  });
}
