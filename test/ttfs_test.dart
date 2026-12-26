// قياس وقت أول شاشة مع 1000 معاملة. الأرقام دي على الهارنس مش على موبايله.
import 'package:smart_bank_tracker_egypt/money_storage.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/main.dart' as app;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'db_isolation.dart';
import 'shot_helper.dart';

const List<String> _mockedChannels = <String>[
  'x-slayer/notifications_channel',
  'x-slayer/notifications_event',
  'flutter.baseflow.com/permissions/methods',
  'dev.fluttercommunity.plus/connectivity',
  'dev.fluttercommunity.plus/connectivity_status',
  'dev.fluttercommunity.plus/connectivity_plus',
  'flutter_sms_inbox',
  'smart_wallet/sms_inbox_events',
];

Future<void> _seed(int count) async {
  final db = await app.DatabaseService.instance.database;
  await db.delete('transactions');
  final DateTime base = DateTime(2026, 12, 12, 20, 0);
  await db.transaction((Transaction txn) async {
    for (var i = 0; i < count; i++) {
      final DateTime at = base.subtract(Duration(minutes: i * 7));
      await txn.insertPounds('transactions', <String, Object?>{
        'account_id': null,
        'title': 'متجر ${i % 40}',
        'type': i % 5 == 0 ? 'credit' : 'debit',
        'amount': 50.0 + (i % 900),
        'category': i % 3 == 0 ? 'food' : 'other',
        'raw_sms': 'رسالة تجريبية رقم $i',
        'source_sender': 'cib',
        'received_at': at.toIso8601String(),
        'dedupe_key': 'measure-$i',
        'created_at': at.toIso8601String(),
      });
    }
  });
}

Future<double> _medianMs(Future<void> Function() body, {int runs = 7}) async {
  final List<double> out = <double>[];
  for (var i = 0; i < runs; i++) {
    final Stopwatch sw = Stopwatch()..start();
    await body();
    sw.stop();
    out.add(sw.elapsedMicroseconds / 1000.0);
  }
  out.sort();
  return out[out.length ~/ 2];
}

String _f(double v) => v.toStringAsFixed(1);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(isolateTestDatabases);
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;
  setUpAll(() async {
    for (final String name in _mockedChannels) {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(
            MethodChannel(name),
            (MethodCall call) async => null,
          );
    }
  });

  test('db read cost with 1000 rows', () async {
    await _seed(5000);
    // تسخين: أول قراءة بتفتح القاعدة وبتدفّي الكاش، ومش جزء من القياس.
    await app.DatabaseService.instance.getTransactions();
    final double all = await _medianMs(() async {
      await app.DatabaseService.instance.getTransactions();
    });
    double page = 0;
    double counts = 0;
    try {
      page = await _medianMs(() async {
        await app.DatabaseService.instance.transactionsPage(
          limit: 50,
          offset: 0,
        );
      });
      counts = await _medianMs(() async {
        await app.DatabaseService.instance.transactionsCount();
        await app.DatabaseService.instance.linkedTotals();
        await app.DatabaseService.instance.unlinkedTransactionsCount();
      });
    } catch (e) {
      page = -1;
    }
    debugPrint(
      'MEASURE_DB all_rows_ms=${_f(all)} '
      'first_page_ms=${_f(page)} counts_ms=${_f(counts)}',
    );
  });

  testWidgets('time to first transaction row with 1000 rows', (
    WidgetTester tester,
  ) async {
    await tester.runAsync(() => _seed(5000));
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const app.SmartBankTrackerApp());
    // الرئيسية بقت أطول: كارت «الاشتراكات والأقساط» بقى بيظهر دايماً فوق قسم
    // المعاملات، فأول صف بقى تحت الشاشة ومش بيتولد قبل التمرير. القياس هنا
    // لسه زمن أول صف، بس من لحظة ما القسم يبان — مش من لحظة فتح التطبيق.
    var ready = false;
    for (var i = 0; i < 300 && !ready; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 10)),
      );
      await tester.pump(const Duration(milliseconds: 10));
      drainPlatformExceptions(tester);
      ready = find.textContaining('أحدث المعاملات').evaluate().isNotEmpty;
    }
    expect(ready, isTrue, reason: 'قسم المعاملات ماظهرش أصلاً');
    final Stopwatch sw = Stopwatch()..start();
    var found = false;
    for (var i = 0; i < 600 && !found; i++) {
      await tester.drag(
        find.byType(Scrollable).first,
        const Offset(0, -120),
        warnIfMissed: false,
      );
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 10)),
      );
      await tester.pump(const Duration(milliseconds: 10));
      drainPlatformExceptions(tester);
      found = find.textContaining('متجر').evaluate().isNotEmpty;
    }
    sw.stop();
    debugPrint('MEASURE_TTFS ms=${sw.elapsedMilliseconds} found=$found');
    expect(found, isTrue, reason: 'الصفوف ماظهرتش');
  });
}
