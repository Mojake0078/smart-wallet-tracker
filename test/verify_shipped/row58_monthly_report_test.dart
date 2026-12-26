// بند ٥٨ — التقرير الشهري.
//
// اللي بيتأكد: تقرير ديسمبر ٢٠٢٦ من صفوف القاعدة الحقيقية — دخل 5000، مصروف
// 1500، صافي 3500، و٣ معاملات — وإن الشهر اللي بعده بيقول «مفيش مصاريف».
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:share_plus/share_plus.dart';
import 'package:smart_bank_tracker_egypt/main.dart' as app;
import 'package:smart_bank_tracker_egypt/monthly_report.dart';
import 'package:smart_bank_tracker_egypt/monthly_report_page.dart';
import 'package:smart_bank_tracker_egypt/piastres.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../db_isolation.dart';
import '../shot_helper.dart';

Future<void> _insert(
  app.DatabaseService db, {
  required String title,
  required String type,
  required double amount,
  required String category,
  required DateTime at,
}) async {
  final Database raw = await db.database;
  await raw.insert('transactions', <String, Object?>{
    'account_id': null,
    'title': title,
    'type': type,
    // القاعدة بتخزن قروش صحاح (schema 20).
    'amount': piastresFromPounds(amount),
    'category': category,
    'raw_sms': 'رسالة تجريبية: $title',
    'source_sender': 'CIB',
    'received_at': at.toIso8601String(),
    'dedupe_key': 'verify-58-$title',
    'created_at': at.toIso8601String(),
  });
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(isolateTestDatabases);
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  final app.DatabaseService db = app.DatabaseService.instance;

  test('أرقام التقرير من صفوف الشهر: دخل ومصروف وصافي وعدد', () async {
    await db.clearAllForTesting();
    await _insert(
      db,
      title: 'مرتب',
      type: 'credit',
      amount: 5000,
      category: 'salary',
      at: DateTime(2026, 12, 1, 9),
    );
    await _insert(
      db,
      title: 'سوبر ماركت',
      type: 'debit',
      amount: 600,
      category: 'food',
      at: DateTime(2026, 12, 5, 20),
    );
    await _insert(
      db,
      title: 'مطعم',
      type: 'debit',
      amount: 900,
      category: 'restaurants',
      at: DateTime(2026, 12, 7, 21),
    );
    // صف من شهر تاني مايدخلش في تقرير ديسمبر.
    await _insert(
      db,
      title: 'نوفمبر',
      type: 'debit',
      amount: 4000,
      category: 'other',
      at: DateTime(2026, 11, 20, 12),
    );

    final MonthlyReport report = buildMonthlyReport(
      await db.getTransactions(),
      month: DateTime(2026, 12),
    );
    expect(report.income, closeTo(5000, 0.001));
    expect(report.expense, closeTo(1500, 0.001));
    expect(report.net, closeTo(3500, 0.001));
    expect(report.transactionCount, 3, reason: 'صف نوفمبر مش من الشهر');
    expect(report.isEmpty, isFalse);
  });

  testWidgets('شاشة التقرير بتعرض شهره وأرقامه، والشهر الفاضي بيقول فاضي', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.reset);

    await tester.runAsync(() async {
      await db.clearAllForTesting();
      await _insert(
        db,
        title: 'مرتب',
        type: 'credit',
        amount: 5000,
        category: 'salary',
        at: DateTime(2026, 12, 1, 9),
      );
      await _insert(
        db,
        title: 'سوبر ماركت',
        type: 'debit',
        amount: 600,
        category: 'food',
        at: DateTime(2026, 12, 5, 20),
      );
      await _insert(
        db,
        title: 'مطعم',
        type: 'debit',
        amount: 900,
        category: 'restaurants',
        at: DateTime(2026, 12, 7, 21),
      );
    });

    await tester.pumpWidget(
      MaterialApp(
        theme: harnessTheme(Brightness.dark),
        home: MonthlyReportPage(
          load: () => db.getTransactions(),
          now: DateTime(2026, 12, 20),
          share: (List<XFile> files, String subject) async {},
          capturePng: (GlobalKey key) async =>
              Uint8List.fromList(<int>[1, 2, 3]),
        ),
      ),
    );
    for (var i = 0; i < 6; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 150)),
      );
      await tester.pump(const Duration(milliseconds: 100));
    }

    expect(
      tester.widget<Text>(find.byKey(const Key('report-month-label'))).data,
      contains('ديسمبر 2026'),
    );
    expect(
      tester.widget<Text>(find.byKey(const Key('report-count'))).data,
      contains('3'),
    );
    expect(
      find.textContaining('3,500'),
      findsWidgets,
      reason: 'الصافي 5000 − 1500',
    );
    expect(find.byKey(const Key('report-empty')), findsNothing);

    // الشهر اللي بعده فاضي.
    await tester.tap(find.byKey(const Key('report-next-month')));
    await tester.pump();
    for (var i = 0; i < 4; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 150)),
      );
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.byKey(const Key('report-empty')), findsOneWidget);
    expect(
      tester.widget<Text>(find.byKey(const Key('report-count'))).data,
      contains('0'),
    );
  });
}
