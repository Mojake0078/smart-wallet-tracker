// القراءة اللي بتشوف نص كتابة.
//
// اللي حصل: `exportBackupJson` كانت بتقرا بره طابور الكتابة، فنسخة احتياطية
// أثناء استيراد ١٢٠ رسالة طلعت صفّين. الصنف نفسه في أي قارئ بيجمع أكتر من
// قراءة ويبني عليها رقم: تقرير، كشف حساب، أرقام الودجت.
//
// الاختبارات دي بتثبت إن القارئ **بيستنى** الكتابة اللي في الطابور، وبيشوف
// اللي كتبته. من غير اللف في الطابور بيرجع فورًا بالحالة القديمة.
import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/main.dart';
import 'package:smart_bank_tracker_egypt/money_storage.dart';
import 'package:smart_bank_tracker_egypt/statement_page.dart';
import 'package:smart_bank_tracker_egypt/tracks/data/data_source.dart';
import 'package:smart_bank_tracker_egypt/tracks/surface/surface_publisher.dart';
import 'package:smart_bank_tracker_egypt/tracks/surface/surface_snapshot.dart';
import 'package:smart_bank_tracker_egypt/tracks/surface/surface_store.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'db_isolation.dart';

const String sms =
    'تم خصم مبلغ 100.00 جم من بطاقتك ***1234 لدى CARREFOUR. رصيدك الحالي 900.00 جم';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(isolateTestDatabases);
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  late DatabaseService db;

  setUp(() async {
    db = await DatabaseService.openForTesting();
  });

  tearDown(() async {
    await db.closeForTesting();
  });

  /// بيمسك الطابور بكاتب واقف على بوابة، وبيرجّع البوابة والوعد بتاعه.
  (Completer<void>, Future<void>) holdQueue({
    required Future<void> Function() work,
  }) {
    final Completer<void> gate = Completer<void>();
    final Future<void> held = db.serializedWrite(() async {
      await gate.future;
      await work();
    });
    return (gate, held);
  }

  test('تقرير البيانات بيستنى دفعة الكتابة ويشوفها', () async {
    final Database raw = await db.database;
    final (Completer<void> gate, Future<void> held) = holdQueue(
      work: () async {
        // كتابة خام: الدوال بتاعة الخدمة نفسها بتدخل الطابور، فاستخدامها هنا
        // بيعمل انتظار دائري.
        await raw.insertPounds('accounts', <String, Object?>{
          'bank_name': 'NBE',
          'account_type': 'bank_account',
          'last4': '1234',
          'balance': 1000.0,
        });
      },
    );

    bool loaded = false;
    final Future<OraData> load = loadOraData(db: db).then((OraData data) {
      loaded = true;
      return data;
    });

    await pumpEventQueue();
    expect(
      loaded,
      isFalse,
      reason:
          'القراءة سبقت الكتابة اللي في الطابور — ده اللي بيطلع تقرير نص حالة',
    );

    gate.complete();
    await held;
    final OraData data = await load;
    expect(
      data.accounts,
      hasLength(1),
      reason: 'الحساب اللي كتبه الكاتب لازم يبان في القراءة',
    );
  });

  test('كشف الحساب: الصفوف والعدد بيتقروا مع بعض', () async {
    await db.addAccount(
      bankName: 'NBE',
      accountType: 'bank_account',
      last4: '1234',
      initialBalance: 1000,
    );
    final int accountId = ((await db.getAccounts()).single['id'] as num)
        .toInt();
    final DateTime month = DateTime(2026, 12, 1);

    final Database raw = await db.database;
    final (Completer<void> gate, Future<void> held) = holdQueue(
      work: () async {
        await raw.insertPounds('transactions', <String, Object?>{
          'account_id': accountId,
          'title': 'CARREFOUR',
          'type': 'debit',
          'amount': 100.0,
          'category': 'مصاريف عامة',
          'raw_sms': 'تم خصم مبلغ 100.00 جم من بطاقتك ***1234 لدى CARREFOUR',
          'received_at': DateTime(2026, 12, 10, 12).toIso8601String(),
          'created_at': DateTime(2026, 12, 10, 12).toIso8601String(),
        });
      },
    );

    bool loaded = false;
    final Future<StatementSlice> load =
        loadStatementFromDatabase(
          accountId,
          month,
          DateTime(2027, 1, 1),
          db: db,
        ).then((StatementSlice slice) {
          loaded = true;
          return slice;
        });

    await pumpEventQueue();
    expect(loaded, isFalse, reason: 'العدد والصفوف لازم يستنوا الكتابة');

    gate.complete();
    await held;
    final StatementSlice slice = await load;
    expect(
      slice.total,
      slice.rows.length,
      reason: 'العدد لازم يطابق الصفوف اللي في الإيد',
    );
    expect(slice.total, 1);
  });

  test('نشر أرقام الودجت بيستنى الكتابة', () async {
    final Directory dir = Directory.systemTemp.createTempSync('surface_');
    addTearDown(() => dir.deleteSync(recursive: true));

    final Database raw = await db.database;
    final (Completer<void> gate, Future<void> held) = holdQueue(
      work: () async {
        // كتابة خام: الدوال بتاعة الخدمة نفسها بتدخل الطابور، فاستخدامها هنا
        // بيعمل انتظار دائري.
        await raw.insertPounds('accounts', <String, Object?>{
          'bank_name': 'NBE',
          'account_type': 'bank_account',
          'last4': '1234',
          'balance': 1000.0,
        });
      },
    );

    final SurfacePublisher publisher = SurfacePublisher(
      source: DatabaseSurfaceDataSource(raw),
      files: SurfaceFiles(dir),
      clock: () => DateTime(2026, 12, 15),
      serialize: db.serializedWrite,
    );

    bool published = false;
    final Future<SurfaceSnapshot?> run = publisher.publish().then((
      SurfaceSnapshot? snapshot,
    ) {
      published = true;
      return snapshot;
    });

    await pumpEventQueue();
    expect(published, isFalse, reason: 'الودجت مابيعرضش أرقام نص استيراد');

    gate.complete();
    await held;
    final SurfaceSnapshot? snapshot = await run;
    expect(snapshot, isNotNull);
  });
}
