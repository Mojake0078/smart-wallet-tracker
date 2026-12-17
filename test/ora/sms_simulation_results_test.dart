import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/main.dart';
import 'package:smart_bank_tracker_egypt/ora/simulator/simulator_sms_cases.dart';
import 'package:smart_bank_tracker_egypt/ora/simulator/sms_simulation_results.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../shot_helper.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  test('run all writes the entire catalog in the simulator only', () async {
    final result = await DatabaseService.runSmsSimulation([
      for (final item in simulatorSmsCases)
        (sender: item['sender']!, body: item['sms']!),
    ]);
    expect(result.saved, simulatorSmsCases.length - 2);
    expect(result.rejected, 2);
    expect(result.rows, hasLength(result.saved));
    expect(result.duplicates, 0);
    final unreadable = simulatorSmsCases.singleWhere(
      (item) => item['id'] == 'unreadable-account-transfer',
    );
    final unlinked = result.rows.singleWhere(
      (r) => r['raw_sms'] == unreadable['sms'],
    );
    expect(unlinked['account_id'], isNull);
    expect(unlinked['account_tail'], isNull);
    expect(
      result.rows.every((r) => '${r['dedupe_key']}'.startsWith('simulator|')),
      isTrue,
    );
  });

  testWidgets('the salary-to-Uber run renders separate timed test movements', (
    tester,
  ) async {
    await loadAlexandria();
    tester.view.physicalSize = const Size(720, 1440);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    // Reverse the two inputs to prove event time, not insert order, determines
    // the result. The dialog uses the same ordering as the real timeline.
    final result = (await tester.runAsync(
      () => DatabaseService.runSmsSimulation([
        for (final item in simulatorSmsCases.reversed)
          if (item['id']!.startsWith('timeline-'))
            (sender: item['sender']!, body: item['sms']!),
      ]),
    ))!;
    expect(result.rows.map((r) => r['type']), ['debit', 'credit']);
    expect(result.rows.map((r) => r['received_at']), [
      '2026-12-17T09:41:00.000',
      '2026-12-17T09:15:00.000',
    ]);
    final key = GlobalKey();
    await tester.pumpWidget(
      RepaintBoundary(
        key: key,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: harnessTheme(Brightness.dark),
          home: Scaffold(
            body: SmsSimulationResults(
              rows: result.rows,
              saved: result.saved,
              rejected: result.rejected,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('نتيجة المحاكاة'), findsOneWidget);
    expect(find.textContaining('معاملات اختبار فقط'), findsOneWidget);
    expect(find.textContaining('09:41'), findsOneWidget);
    expect(find.textContaining('09:15'), findsOneWidget);
    expect(find.text('-84.25 ج.م'), findsOneWidget);
    expect(find.text('+12,250.00 ج.م'), findsOneWidget);
    if (Platform.environment['SMS_SIMULATION_CAPTURE'] == '1') {
      final boundary =
          key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      await tester.runAsync(() async {
        final image = await boundary.toImage(pixelRatio: 2);
        final data = (await image.toByteData(format: ui.ImageByteFormat.png))!;
        await File(
          '/downloads/ora-simulator-timeline.png',
        ).writeAsBytes(data.buffer.asUint8List());
        image.dispose();
      });
    }
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 200)),
    );
    await tester.pump();
  });
}
