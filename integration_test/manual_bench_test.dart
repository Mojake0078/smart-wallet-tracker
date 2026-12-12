// Two back-to-back runs of the 1000-message benchmark on one device, one
// session, to tell a real regression from run-to-run noise.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:smart_bank_tracker_egypt/main.dart' as app;

final db = app.DatabaseService.instance;

Future<void> settle(WidgetTester tester,
    {int frames = 8, Duration step = const Duration(milliseconds: 250)}) async {
  for (var i = 0; i < frames; i++) {
    await tester.pump(step);
  }
}

List<String> visibleTexts(WidgetTester tester) {
  final out = <String>[];
  for (final w in tester.widgetList<Text>(find.byType(Text))) {
    final d = w.data;
    if (d != null && d.trim().isNotEmpty) out.add(d.trim());
  }
  return out;
}

String? firstContaining(WidgetTester tester, String needle) {
  for (final t in visibleTexts(tester)) {
    if (t.contains(needle)) return t;
  }
  return null;
}

Future<void> seed() async {
  await db.clearAllForTesting();
  await db.addAccount(
      bankName: 'البنك التجاري الدولي - CIB',
      accountType: 'credit_card',
      last4: '6520',
      initialBalance: 47700);
  await db.addAccount(
      bankName: 'البنك الأهلي المصري - NBE',
      accountType: 'debit_card',
      last4: '4410',
      initialBalance: 28450);
  await db.addAccount(
      bankName: 'بنك مصر - Banque Misr',
      accountType: 'bank_account',
      last4: '3091',
      initialBalance: 14200);
  await db.addAccount(
      bankName: 'فودافون كاش - VF-Cash',
      accountType: 'wallet',
      last4: '5678',
      initialBalance: 1499);
}

Future<String> runBenchOnce(WidgetTester tester, int round) async {
  await tester.tap(find.byTooltip('القائمة'));
  await settle(tester, frames: 8);
  await tester.tap(find.text('اختبار إلزامي لـ1000 رسالة').last);
  await settle(tester, frames: 6);
  final watch = Stopwatch()..start();
  for (var i = 0; i < 3000; i++) {
    await tester.pump(const Duration(milliseconds: 200));
    if (find.text('تقرير الاختبار الإلزامي (1000 رسالة)').evaluate().isNotEmpty) {
      break;
    }
  }
  watch.stop();
  await settle(tester, frames: 6);
  final report = visibleTexts(tester)
      .where((t) =>
          t.contains('إجمالي الرسائل') ||
          t.contains('صالحة') ||
          t.contains('مستبعدة') ||
          t.contains('محفوظة') ||
          t.contains('مكررة') ||
          t.contains('زمن التنفيذ'))
      .join(' || ');
  print('BENCH_$round >>> $report | wall_ms=${watch.elapsedMilliseconds}');
  final done = find.text('تم');
  if (done.evaluate().isNotEmpty) {
    await tester.tap(done.last);
    await settle(tester, frames: 8);
  }
  return report;
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('1000 messages twice in one session', (tester) async {
    app.main();
    await settle(tester);
    for (var i = 0; i < 60; i++) {
      await tester.pump(const Duration(milliseconds: 200));
      if (find.byTooltip('القائمة').evaluate().isNotEmpty) break;
    }
    await seed();
    await settle(tester, frames: 6);
    await runBenchOnce(tester, 1);
    await seed();
    await settle(tester, frames: 6);
    await runBenchOnce(tester, 2);
  }, timeout: const Timeout(Duration(minutes: 20)));
}
