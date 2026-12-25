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
    await pumpUntil(
      tester,
      () => visibleTexts(tester).any((t) => t.contains('معاملة صالحة')),
      timeout: const Duration(seconds: 120),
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
    final before = visibleTexts(tester);
    print('SYNC_BEFORE >>> ${before.take(12).join(' || ')}');

    // The emulator script installs the APK before sending the test SMS, then
    // launches the app once and kills the process, so the receiver persists the
    // broadcast and startup imports it (queue first, then the system-inbox
    // catch-up for anything the broadcast missed).
    //
    // الفحص على القاعدة نفسها مش على نص ظاهر: «أحدث المعاملات» في الرئيسية تحت
    // الشاشة الأولى، فالصف مش مبني وقت الفحص. رن 51816626200 استورد الرسالة
    // فعلًا (Startup inbox catch-up imported 1 SMS، والمصروف زاد 250) وبرضه
    // فشل هنا لأن النص مش في الشجرة.
    Future<bool> imported250() async {
      final List<Map<String, dynamic>> rows =
          await app.DatabaseService.instance.getTransactions();
      return rows.any((Map<String, dynamic> row) {
        final double? amount = (row['amount'] as num?)?.toDouble();
        final String title = (row['title'] ?? '').toString().toUpperCase();
        return amount == 250.0 && title.contains('CARREFOUR');
      });
    }

    // الاستيراد بيحصل بعد أول فريم، فبنستنى النتيجة بدل ما نقرا مرة واحدة
    // (نفس فكرة expectTransactionsEventually في main).
    bool imported = await imported250();
    for (var i = 0; i < 45 && !imported; i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 200)));
      await tester.pump(const Duration(milliseconds: 100));
      imported = await imported250();
    }
    print('INBOX_IMPORTED >>> $imported');
    expect(
      imported,
      isTrue,
      reason: 'The SMS injected after APK installation must be imported from the native inbox',
    );

    print('STAGE tap-sync');
    expect(find.byTooltip('مزامنة رسائل SMS'), findsOneWidget);
    await tester.tap(find.byTooltip('مزامنة رسائل SMS'));
    await pumpUntil(
      tester,
      () => visibleTexts(tester).any((x) => x.contains('تمت مزامنة')),
      timeout: const Duration(seconds: 90),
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
