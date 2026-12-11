import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:smart_bank_tracker_egypt/main.dart' as app;

// pumpAndSettle waits for the frame queue to go idle. This app shows busy
// spinners (CircularProgressIndicator) that never go idle, so pumpAndSettle
// blocks for its full 10 minute timeout and looks like a hang. Pump a fixed
// number of frames instead.
Future<void> settle(WidgetTester tester,
    {int frames = 8, Duration step = const Duration(milliseconds: 250)}) async {
  for (var i = 0; i < frames; i++) {
    await tester.pump(step);
  }
}

Future<void> pumpUntil(
  WidgetTester tester,
  bool Function() condition, {
  Duration timeout = const Duration(seconds: 180),
}) async {
  final end = DateTime.now().add(timeout);
  while (DateTime.now().isBefore(end)) {
    await tester.pump(const Duration(milliseconds: 200));
    if (condition()) return;
  }
  throw Exception('timed out waiting for condition');
}

List<String> visibleTexts(WidgetTester tester) {
  final out = <String>[];
  for (final w in tester.widgetList<Text>(find.byType(Text))) {
    final d = w.data;
    if (d != null && d.trim().isNotEmpty) out.add(d.trim());
  }
  return out;
}

/// Polls the widget tree until [condition] holds, then returns; fails with the
/// wait duration when it never does.
///
/// The startup import runs after the first frame - it drains the durable native
/// queue and then catches up from the system inbox - so a single read of the
/// tree can land before the list rebuilds. Waiting does not weaken the check:
/// if the message never arrives the test still fails, and the failure says how
/// long it waited, so a slow import reads differently from an absent one.
Future<void> expectTextsEventually(
  WidgetTester tester,
  bool Function(List<String> texts) condition, {
  Duration timeout = const Duration(seconds: 30),
  required String what,
  Future<String> Function()? onTimeoutDetails,
}) async {
  final Stopwatch elapsed = Stopwatch()..start();
  while (elapsed.elapsed < timeout) {
    if (condition(visibleTexts(tester))) return;
    await tester.pump(const Duration(milliseconds: 200));
  }
  final List<String> seen = visibleTexts(tester);
  if (condition(seen)) return;
  final String details =
      onTimeoutDetails == null ? '' : '\n${await onTimeoutDetails()}';
  expect(
    false,
    isTrue,
    reason: 'waited ${timeout.inSeconds}s and the message never appeared: $what'
        '\nvisible texts (${seen.length}): ${seen.join(' | ')}$details',
  );
}

Future<void> startApp(WidgetTester tester) async {
  app.main();
  await settle(tester);
  await pumpUntil(
    tester,
    () => find.byTooltip('مزامنة رسائل SMS').evaluate().isNotEmpty,
    timeout: const Duration(seconds: 45),
  );
}

Future<void> shot(IntegrationTestWidgetsFlutterBinding binding, String name) async {
  try {
    await binding.takeScreenshot(name);
    print('SHOT_OK $name');
  } catch (e) {
    print('SCREENSHOT_FAILED $name: $e');
  }
}

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('1000 message benchmark', (tester) async {
    // Seed synthetic accounts in the emulator test database explicitly.
    // The production benchmark must never manufacture accounts in a user's DB.
    await app.DatabaseService.instance.clearAllForTesting();
    const senders = ['NBE', 'CIB', 'BM', 'QNB', 'InstaPay', 'VF-Cash'];
    const cards = ['6520', '4410', '3091', '5678'];
    for (final sender in senders) {
      for (final card in cards) {
        await app.DatabaseService.instance.addAccount(
          bankName: sender,
          accountType: sender == 'CIB'
              ? 'credit_card'
              : sender == 'VF-Cash'
                  ? 'wallet'
                  : 'bank_account',
          last4: card,
          initialBalance: sender == 'CIB' ? 50000 : 100000,
        );
      }
    }
    print('STAGE app.main');
    await startApp(tester);
    print('STAGE convert-surface');
    try {
      await binding.convertFlutterSurfaceToImage();
      await settle(tester);
    } catch (e) {
      print('CONVERT_SURFACE_FAILED: $e');
    }
    await shot(binding, '01-dashboard-before');

    print('STAGE tap-1000');
    expect(find.byTooltip('اختبار إلزامي لـ 1000 رسالة'), findsOneWidget);
    await tester.tap(find.byTooltip('اختبار إلزامي لـ 1000 رسالة'));
    await pumpUntil(
      tester,
      () => find.text('تقرير الاختبار الإلزامي (1000 رسالة)').evaluate().isNotEmpty,
      timeout: const Duration(seconds: 240),
    );
    await settle(tester);
    final report = visibleTexts(tester);
    print('RESULT_1000 >>> ${report.join(' || ')}');
    await shot(binding, '02-report-1000');
    expect(find.textContaining('إجمالي الرسائل المختبرة'), findsOneWidget);
    expect(find.text('تقرير الاختبار الإلزامي (1000 رسالة)'), findsOneWidget);

    print('STAGE close-1000');
    await tester.tap(find.text('تم'));
    await settle(tester);
    await shot(binding, '03-dashboard-after-1000');
  });

  // The same 1000 messages as runMandatory1000SmsBenchmark, but delivered in
  // five batches of 200 a few seconds apart, so ordering and de-duplication
  // are exercised across separate moments instead of one tight loop.
  testWidgets('1000 messages in batches of 200', (tester) async {
    print('STAGE progressive-start');
    const targetCount = 1000;
    const batchSize = 200;
    const batchGap = Duration(seconds: 3);
    int parsedValid = 0;
    int filteredOut = 0;
    int savedNew = 0;
    int duplicatesIgnored = 0;
    final total = Stopwatch()..start();

    await app.DatabaseService.instance.clearAllForTesting();

    final senders = ['NBE', 'CIB', 'BM', 'QNB', 'InstaPay', 'VF-Cash'];
    final merchantsDebit = [
      'CARREFOUR EGYPT',
      'TALABAT EGYPT',
      'AMAZON.EG',
      'VODAFONE EGYPT',
      'UBER EGYPT',
      'ZARA EGYPT',
    ];
    final cards = ['6520', '4410', '3091', '5678'];

    for (var start = 1; start <= targetCount; start += batchSize) {
      final end = (start + batchSize - 1) > targetCount
          ? targetCount
          : start + batchSize - 1;
      final batchWatch = Stopwatch()..start();
      var batchSaved = 0;
      var batchDup = 0;
      var batchRejected = 0;
      for (var i = start; i <= end; i++) {
        String sender;
        String sms;
        if (i % 15 == 0) {
          sender = 'NBE';
          sms =
              'رمز التحقق الخاص بك هو ${100000 + i} لإتمام عملية بمبلغ 500.00 جم. لا تشارك الرمز مع أحد.';
        } else if (i % 20 == 0) {
          sender = 'CIB';
          sms =
              'Declined: Transaction of EGP 1,500.00 on card ***6520 at IKEA EGYPT on 10/12/2026 was declined.';
        } else if (i % 5 == 0) {
          sender = 'NBE';
          final amt = (1000 + (i % 40) * 100).toStringAsFixed(2);
          sms =
              'تم إضافة مبلغ $amt جم إلى حسابك رقم ***3091 بتاريخ 10/12/2026 (تحويل راتب) [دفعة اختبار رقم $i].';
        } else {
          sender = senders[i % senders.length];
          final merchant = merchantsDebit[i % merchantsDebit.length];
          final card = cards[i % cards.length];
          final amt = (120 + (i % 25) * 35.5).toStringAsFixed(2);
          sms =
              'تم خصم مبلغ $amt جم من بطاقتك ***$card لدى $merchant بتاريخ 10/12/2026 [رسالة اختبار رقم $i].';
        }
        if (app.EgyptSmsParser.parse(sender, sms) == null) {
          filteredOut++;
          batchRejected++;
          continue;
        }
        parsedValid++;
        final wasSaved =
            await app.DatabaseService.instance.processIncomingSms(sender, sms);
        if (wasSaved) {
          savedNew++;
          batchSaved++;
        } else {
          duplicatesIgnored++;
          batchDup++;
        }
      }
      batchWatch.stop();
      print('BATCH_$start-$end >>> saved=$batchSaved dup=$batchDup '
          'rejected=$batchRejected batch_ms=${batchWatch.elapsedMilliseconds} '
          'total_saved=$savedNew total_dup=$duplicatesIgnored '
          'total_rejected=$filteredOut');
      await settle(tester, frames: 4);
      if (end < targetCount) {
        await Future.delayed(batchGap);
      }
    }
    total.stop();
    print('RESULT_PROGRESSIVE >>> total=$targetCount parsed_valid=$parsedValid '
        'filtered_out=$filteredOut saved_new=$savedNew '
        'duplicates_ignored=$duplicatesIgnored '
        'elapsed_ms=${total.elapsedMilliseconds}');
    final rows = await app.DatabaseService.instance.getTransactions();
    print('DB_ROWS_PROGRESSIVE >>> ${rows.length}');
  });


  testWidgets('identical bank SMS is imported only once', (tester) async {
    const sender = 'CIB';
    const sms = 'تم خصم مبلغ 123.45 جم من بطاقتك ***6520 لدى TEST MERCHANT بتاريخ 11/12/2026 [DEDUP-EXACT-TEST].';
    await app.DatabaseService.instance.clearAllForTesting();

    final first = await app.DatabaseService.instance.processIncomingSms(sender, sms);
    final second = await app.DatabaseService.instance.processIncomingSms(sender, sms);
    final rows = await app.DatabaseService.instance.getTransactions();

    print('DEDUP_EXACT >>> first=$first second=$second rows=${rows.length}');
    expect(first, isTrue);
    expect(second, isFalse);
    expect(rows.length, 1);
  });

  testWidgets('14 scenario simulator', (tester) async {
    print('STAGE app.main for simulator');
    await startApp(tester);
    print('STAGE tap-simulator');
    expect(find.byTooltip('مُحاكي الرسائل البنكية (14 تجربة)'), findsOneWidget);
    await tester.tap(find.byTooltip('مُحاكي الرسائل البنكية (14 تجربة)'));
    await settle(tester);
    await shot(binding, '04-simulator-list');
    print('STAGE run-all-14');
    expect(find.text('تشغيل الكل دفعة واحدة'), findsOneWidget);
    await tester.tap(find.text('تشغيل الكل دفعة واحدة'));
    await expectTextsEventually(
      tester,
      (List<String> texts) => texts.any((String t) => t.contains('معاملة صالحة')),
      timeout: const Duration(seconds: 120),
      what: 'the 14-scenario simulator never reported a valid transaction',
    );
    await settle(tester);
    final res = visibleTexts(tester).where((t) => t.contains('معاملة صالحة')).toList();
    print('RESULT_14 >>> ${res.join(' || ')}');
    await shot(binding, '05-simulator-result');
    expect(res.isNotEmpty, true);
  });

  testWidgets('inbox sync of an injected bank sms', (tester) async {
    print('STAGE app.main for inbox sync');
    await startApp(tester);

    // The emulator script injects the test SMS after installing the APK. The
    // app must end up with that transaction whichever way it arrives: the
    // receiver writes the durable JSONL queue when the broadcast reaches it,
    // and startup also catches up from the system inbox, which is the only
    // path left once the app was force-stopped or the database was cleared.
    // Both run after the first frame, so wait for the result.
    //
    // "أحدث المعاملات التلقائية" on the home tab is where a transaction's
    // title and amount are rendered (main.dart _buildHomeTab), so the list is
    // read there; the wallet tab shows accounts and cards, not transactions.
    await expectTextsEventually(
      tester,
      (List<String> texts) =>
          texts.any((String x) => x.contains('250')) &&
          texts.any((String x) => x.contains('CARREFOUR')),
      what: 'the injected CIB 250.00 EGP CARREFOUR SMS was never imported',
      onTimeoutDetails: () async {
        final List<Map<String, Object?>> rows =
            await app.DatabaseService.instance.getTransactions();
        final List<String> matches = rows
            .where((Map<String, Object?> row) =>
                row.toString().contains('CARREFOUR') ||
                row.toString().contains('250'))
            .map((Map<String, Object?> row) => row.toString())
            .toList();
        return 'DB rows: ${rows.length}; rows matching 250/CARREFOUR: ${matches.length}'
            '${matches.isEmpty ? '' : ' -> ${matches.first}'}';
      },
    );
    final before = visibleTexts(tester);
    print('SYNC_BEFORE >>> ${before.take(12).join(' || ')}');

    print('STAGE tap-sync');
    expect(find.byTooltip('مزامنة رسائل SMS'), findsOneWidget);
    await tester.tap(find.byTooltip('مزامنة رسائل SMS'));
    await expectTextsEventually(
      tester,
      (List<String> texts) => texts.any((String x) => x.contains('تمت مزامنة')),
      timeout: const Duration(seconds: 90),
      what: 'the sync button never reported a completed sync',
    );
    await settle(tester);
    final after = visibleTexts(tester);
    print('SYNC_AFTER >>> ${after.join(' || ')}');
    expect(after.any((x) => x.contains('تمت مزامنة')), isTrue);
    await shot(binding, '06-after-sync');

    print('STAGE tap-wallet');
    await tester.tap(find.text('المحفظة').last);
    await settle(tester);
    await shot(binding, '07-wallet');
  });
}
