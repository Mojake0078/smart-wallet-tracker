import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:smart_bank_tracker_egypt/backup_schema.dart';
import 'package:smart_bank_tracker_egypt/main.dart' as app;
import 'package:smart_bank_tracker_egypt/money_truth.dart' show kPaydayMetaKey;
import 'package:smart_bank_tracker_egypt/sms_benchmark_fixtures.dart';
import 'package:smart_bank_tracker_egypt/statement_page.dart'
    show statementRange, statementRangeLabel;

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

/// Polls the database until [condition] holds, then asserts it.
///
/// The home list is a lazy ListView, so a row that exists in the database may
/// not be built into the widget tree at all. Import is proved on the stored
/// row - amount equality and the merchant field - not on a substring of a
/// rendered text.
Future<void> expectTransactionsEventually(
  WidgetTester tester,
  bool Function(List<Map<String, dynamic>> rows) condition, {
  Duration timeout = const Duration(seconds: 30),
  required String what,
}) async {
  final Stopwatch elapsed = Stopwatch()..start();
  while (elapsed.elapsed < timeout) {
    final List<Map<String, dynamic>> rows =
        await app.DatabaseService.instance.getTransactions();
    if (condition(rows)) return;
    await tester.pump(const Duration(milliseconds: 250));
  }
  final List<Map<String, dynamic>> rows =
      await app.DatabaseService.instance.getTransactions();
  final String sample = rows
      .take(5)
      .map((Map<String, dynamic> r) => '${r['title']}|${r['amount']}')
      .join(' ; ');
  expect(condition(rows), isTrue,
      reason: 'waited ${timeout.inSeconds}s and the row never appeared: $what'
          '\nrows (${rows.length}): $sample');
}

Future<void> startApp(WidgetTester tester) async {
  _surfaceConverted = false;
  app.main();
  await settle(tester);
  await dismissFirstRunNameDialog(tester);
  await pumpUntil(
    tester,
    () => find.byTooltip('استيراد من الرسايل القديمة').evaluate().isNotEmpty,
    timeout: const Duration(seconds: 45),
  );
}

/// أول تشغيل بيسأل على الاسم في حوار modal (`barrierDismissible: false`)،
/// والحوار ده بيقفل اللمس على الشاشة كلها: التاب بيضرب على الحاجز مش على
/// التاب نفسه — في اللوج: "derived an Offset (Offset(68.6, 874.7)) that
/// would not hit test" واللي تحت النقطة `_RenderColoredBox`. النتيجة إن
/// الإعدادات مابتتفتحش و«الوضع الليلي» مش موجود في الشجرة، وده اللي كان
/// بيفشّل ثلاث سيناريوهات على الجهاز.
///
/// الاختبار بيسيب الاسم فاضي بزرار «تخطي» (الحوار ليه مفتاحه الخاص)، مش
/// بيعدّل أي توقع: اللي بيفشل بعد كده ليه سببه الحقيقي.
Future<void> dismissFirstRunNameDialog(WidgetTester tester) async {
  if (find.byKey(const Key('user-name-dialog')).evaluate().isEmpty) return;
  final Finder skip = find.byKey(const Key('user-name-skip'));
  if (skip.evaluate().isEmpty) return;
  await tester.tap(skip);
  await settle(tester);
}

// The render surface has to be converted once per test, after the app starts.
// Only the first test used to call it, so the simulator screenshots (04, 05)
// failed with "Call convertFlutterSurfaceToImage() before taking a screenshot".
bool _surfaceConverted = false;

Future<void> ensureSurfaceConverted(
  IntegrationTestWidgetsFlutterBinding binding,
  WidgetTester tester,
) async {
  if (_surfaceConverted) return;
  try {
    await binding.convertFlutterSurfaceToImage();
    _surfaceConverted = true;
    await settle(tester);
  } catch (e) {
    print('CONVERT_SURFACE_FAILED: $e');
  }
}

Future<void> shot(
  IntegrationTestWidgetsFlutterBinding binding,
  String name, {
  WidgetTester? tester,
}) async {
  if (!_surfaceConverted && tester != null) {
    await ensureSurfaceConverted(binding, tester);
  }
  try {
    await binding.takeScreenshot(name);
    print('SHOT_OK $name');
  } catch (e) {
    print('SCREENSHOT_FAILED $name: $e');
  }
}

/// Goes back one route on any platform.
///
/// tester.pageBack() looks for a Cupertino back button (or a 'Back' tooltip),
/// so on Android it finds nothing and the capture run dies right after the
/// first shot. Tap the Material BackButton when the screen has one, otherwise
/// pop the navigator directly.
Future<void> backFromScreen(WidgetTester tester) async {
  final Finder materialBack = find.byType(BackButton);
  if (materialBack.evaluate().isNotEmpty) {
    await tester.tap(materialBack.first);
    return;
  }
  final Finder tooltipBack = find.byTooltip('رجوع');
  if (tooltipBack.evaluate().isNotEmpty) {
    await tester.tap(tooltipBack.first);
    return;
  }
  final Finder scaffold = find.byType(Scaffold);
  if (scaffold.evaluate().isNotEmpty) {
    Navigator.of(tester.element(scaffold.last)).maybePop();
    return;
  }
  fail('no way back from this screen');
}

/// Opens one of the debug-only dev tools from Settings → «الاختبار».
///
/// They used to be tooltip buttons on the dashboard, then PopupMenuItems behind
/// the ⋮ button in the top bar. In 1.7.0 that menu was removed and the same
/// three tools became rows in Settings under «الاختبار», so the helper walks
/// there now: the Settings tab, then the row itself by its key.
///
/// The rows are built even when they are below the fold — the settings list is
/// a plain ListView with a children list, not a builder — so ensureVisible can
/// scroll to the row without guessing which Scrollable is the right one.
Future<void> openDevTools(WidgetTester tester, Key rowKey) async {
  await tester.tap(find.text('الإعدادات').last);
  await settle(tester);
  expect(find.text('الوضع الليلي'), findsOneWidget,
      reason: 'the Settings tab did not open');
  // الصفوف تحت الشاشة مابتتبنيش أصلاً: القايمة sliver، فبنسكرول لحد ما
  // الصف يظهر، وبعدين بندوس عليه.
  final Finder row = find.byKey(rowKey);
  await tester.scrollUntilVisible(
    row,
    300,
    scrollable: find.descendant(
      of: find.byKey(const Key('settings-list')),
      matching: find.byType(Scrollable),
    ),
  );
  await settle(tester);
  expect(row, findsOneWidget,
      reason: 'row $rowKey is missing from Settings → الاختبار');
  await tester.tap(row);
  await settle(tester);
}

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  // Runs first, before the three tests that clear the database, and that is
  // deliberate: the emulator injects the SMS before this run starts, and an
  // in-app wipe is meant to keep messages from before the wipe out. The old
  // launch catch-up re-imported the whole inbox on every app.main(), so this
  // test used to pass even after a wipe; that is the behaviour we removed, so
  // the test now proves the surviving path instead of depending on it.
  testWidgets('inbox sync of an injected bank sms', (tester) async {
    print('STAGE app.main for inbox sync');
    await startApp(tester);

    // The emulator script injects the test SMS after installing the APK. The
    // app must end up with that transaction whichever way it arrives: the
    // receiver writes the durable JSONL queue when the broadcast reaches it,
    // and startup also catches up from the system inbox for messages newer
    // than the last import, which is the only path left once the app was
    // force-stopped. Older inbox messages are not imported on launch any
    // more; the button below is what fetches them.
    // Both run after the first frame, so wait for the result.
    //
    // "أحدث المعاملات التلقائية" on the home tab is where a transaction's
    // title and amount are rendered (main.dart _buildHomeTab), so the list is
    // read there; the wallet tab shows accounts and cards, not transactions.
    await expectTransactionsEventually(
      tester,
      (List<Map<String, dynamic>> rows) => rows.any((Map<String, dynamic> r) =>
          (r['amount'] as num?)?.toDouble() == 250.0 &&
          (r['title'] as String?)?.toUpperCase().contains('CARREFOUR') == true),
      what: 'the injected CIB 250.00 EGP CARREFOUR SMS was never imported',
    );
    final before = visibleTexts(tester);
    print('SYNC_BEFORE >>> ${before.take(12).join(' || ')}');

    print('STAGE tap-sync');
    expect(find.byTooltip('استيراد من الرسايل القديمة'), findsOneWidget);
    await tester.tap(find.byTooltip('استيراد من الرسايل القديمة'));
    await settle(tester);
    // الاستيراد القديم بقى بدوسة تأكيد واحدة: الزر بيفتح سؤال، و«استيراد»
    // هي اللي بتبدأ القراءة.
    expect(find.text('استيراد'), findsOneWidget,
        reason: 'the old-messages button must ask before importing the archive');
    await tester.tap(find.text('استيراد'));
    // The app deliberately says «مفيش جديد» when the archive held nothing new
    // and «تم استيراد» only when something landed. This fixture imports the
    // same SMS an earlier test already stored, so the honest answer here is
    // «مفيش جديد»; the old assertion waited for «تم استيراد» and was therefore
    // testing the fixture's state, not the app's behaviour.
    await expectTextsEventually(
      tester,
      (List<String> texts) => texts.any((String x) =>
          x.contains('تم استيراد') || x.contains('مفيش جديد')),
      timeout: const Duration(seconds: 90),
      what: 'the old-messages import never reported a result',
    );
    await settle(tester);
    final after = visibleTexts(tester);
    print('SYNC_AFTER >>> ${after.join(' || ')}');
    expect(
        after.any((x) =>
            x.contains('تم استيراد') || x.contains('مفيش جديد')),
        isTrue,
        reason: 'the import must report either what it saved or that nothing '
            'was new');
    await shot(binding, '06-after-sync', tester: tester);

    print('STAGE tap-wallet');
    await tester.tap(find.text('التحليلات').last);
    await settle(tester);
    await shot(binding, '07-wallet', tester: tester);
  });

  testWidgets('1000 message benchmark', (tester) async {
    // Seed synthetic accounts in the emulator test database explicitly.
    // The production benchmark must never manufacture accounts in a user's DB.
    await app.DatabaseService.instance.clearAllForTesting();
    for (final fixture in benchmarkAccountSuffixes.entries) {
      final sender = fixture.key;
      await app.DatabaseService.instance.addAccount(
        bankName: sender,
        accountType: sender == 'CIB'
            ? 'credit_card'
            : sender == 'VF-Cash' ? 'wallet' : 'bank_account',
        last4: fixture.value,
        initialBalance: sender == 'CIB' ? 50000 : 100000,
      );
    }
    print('STAGE app.main');
    await startApp(tester);
    print('STAGE convert-surface');
    await ensureSurfaceConverted(binding, tester);
    await shot(binding, '01-dashboard-before', tester: tester);

    print('STAGE tap-1000');
    await openDevTools(tester, const Key('settings-benchmark'));
    await pumpUntil(
      tester,
      () => find.text('تقرير الاختبار الإلزامي (1000 رسالة)').evaluate().isNotEmpty,
      timeout: const Duration(seconds: 240),
    );
    await settle(tester);
    final report = visibleTexts(tester);
    print('RESULT_1000 >>> ${report.join(' || ')}');
    await shot(binding, '02-report-1000', tester: tester);
    expect(find.textContaining('إجمالي الرسائل المختبرة'), findsOneWidget);
    expect(find.text('تقرير الاختبار الإلزامي (1000 رسالة)'), findsOneWidget);

    print('STAGE close-1000');
    await tester.tap(find.text('تمام'));
    await settle(tester);
    await shot(binding, '03-dashboard-after-1000', tester: tester);
  });

  // The same 1000 messages as runMandatory1000SmsBenchmark, but delivered in
  // five batches of 200 a few seconds apart, so ordering and de-duplication
  // are exercised across separate moments instead of one tight loop.
  testWidgets('1000 messages in batches of 200', (tester) async {
    print('STAGE progressive-start');
    const targetCount = benchmarkMessageCount;
    const batchSize = 200;
    const batchGap = Duration(seconds: 3);
    int parsedValid = 0;
    int filteredOut = 0;
    int savedNew = 0;
    int duplicatesIgnored = 0;
    final total = Stopwatch()..start();

    await app.DatabaseService.instance.clearAllForTesting();

    for (var start = 1; start <= targetCount; start += batchSize) {
      final end = (start + batchSize - 1) > targetCount
          ? targetCount
          : start + batchSize - 1;
      final batchWatch = Stopwatch()..start();
      var batchSaved = 0;
      var batchDup = 0;
      var batchRejected = 0;
      for (var i = start; i <= end; i++) {
        final (:sender, body: sms) = benchmarkSmsAt(i);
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
    print('STAGE convert-surface for simulator');
    await ensureSurfaceConverted(binding, tester);
    print('STAGE tap-simulator');
    await openDevTools(tester, const Key('settings-simulator'));
    await settle(tester);
    await shot(binding, '04-simulator-list', tester: tester);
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
    await shot(binding, '05-simulator-result', tester: tester);
    expect(res.isNotEmpty, true);
  });

  // Checklist item 29. Android's SQLite is not the host's: locking, journal
  // mode and concurrency behave differently, so the concurrency claim has to
  // be proven on the emulator image, not only in the host unit test.
  testWidgets('android sqlite: concurrent import, read and backup', (tester) async {
    final db = app.DatabaseService.instance;
    await db.clearAllForTesting();
    await db.addAccount(
      bankName: 'NBE',
      accountType: 'bank_account',
      last4: '1234',
      initialBalance: 100000,
    );

    final stopwatch = Stopwatch()..start();
    final imports = <Future<bool>>[
      for (var i = 0; i < 120; i++)
        db.processIncomingSms(
          'NBE',
          'تم خصم مبلغ ${1 + i}.00 جم من بطاقتك ***1234 لدى MERCHANT$i',
          receivedAt: DateTime.utc(2026, 12, 10).add(Duration(minutes: i)),
        ),
    ];
    final reads = <Future<void>>[
      for (var i = 0; i < 20; i++)
        db.getTransactions().then((rows) => rows.length),
    ];
    final backups = <Future<String>>[for (var i = 0; i < 3; i++) db.exportBackupJson()];

    final saved = await Future.wait(imports);
    await Future.wait(reads);
    final exported = await Future.wait(backups);
    stopwatch.stop();

    final rows = await db.getTransactions();
    final keys = rows.map((r) => r['dedupe_key']).toSet();
    final spent = rows.fold<double>(0, (sum, r) => sum + (r['amount'] as num).toDouble());
    final balance = (await db.getAccounts()).single['balance'];

    print('VOLUME29 >>> saved=${saved.where((ok) => ok).length} rows=${rows.length} '
        'unique_keys=${keys.length} balance=$balance spent=$spent '
        'ms=${stopwatch.elapsedMilliseconds}');

    expect(saved.where((ok) => ok).length, 120);
    expect(rows, hasLength(120));
    expect(keys, hasLength(120));
    expect((balance as num).toDouble(), 100000 - spent);
    final parsed = jsonDecode(exported.first) as Map<String, dynamic>;
    expect((parsed['transactions'] as List), hasLength(120));
  }, timeout: const Timeout(Duration(minutes: 6)));

  testWidgets('android sqlite: restore a full wallet ZIP and its photo', (tester) async {
    final dir = await Directory.systemTemp.createTemp('wallet-archive-ci-');
    addTearDown(() => dir.delete(recursive: true));
    final source = await app.DatabaseService.openForTesting(path: '${dir.path}/source.db');
    addTearDown(source.closeForTesting);
    await source.addAccount(bankName: 'CIB', accountType: 'bank_account',
        last4: '1234', initialBalance: 25.50);
    final raw = await source.database;
    await raw.execute(optionalBackupSchemas['ora_wealth_purchases']!);
    final photoDir = await Directory('${dir.path}/ora_wealth_invoices').create();
    final photo = File('${photoDir.path}/invoice-1797508800000.jpg');
    final bytes = (await rootBundle.load('assets/logos/cibeg.com-on-light.png'))
        .buffer.asUint8List();
    await photo.writeAsBytes(bytes);
    await raw.insert('ora_wealth_purchases', {
      'id': 3, 'amount_egp': 90.09, 'grams': 1.125, 'karat': 21,
      'photo_path': photo.path, 'at': '2026-12-17', 'created_at': '2026-12-17',
    });
    final archive = await source.exportBackupArchive();
    await photoDir.delete(recursive: true);
    final target = await app.DatabaseService.openForTesting(path: '${dir.path}/target.db');
    addTearDown(target.closeForTesting);
    await target.restoreBackupBytes(archive);
    final restored = await target.database;
    expect((await restored.query('accounts')).single['balance'], 2550);
    final invoice = (await restored.query('ora_wealth_purchases')).single;
    expect(invoice['photo_path'], photo.path);
    expect(invoice['amount_egp'], 90.09);
    expect(await photo.readAsBytes(), bytes);
  });

  // Checklist item 30. A large backup restored through the real device
  // database: every row lands, the totals match, and a second restore of the
  // same file adds nothing.
  testWidgets('android sqlite: restore 1000 transactions', (tester) async {
    final db = app.DatabaseService.instance;
    await db.clearAllForTesting();

    final rows = <Map<String, dynamic>>[
      for (var i = 0; i < 1000; i++)
        <String, dynamic>{
          'id': i + 1,
          'account_id': 1,
          'title': 'MERCHANT $i',
          'type': i.isEven ? 'debit' : 'credit',
          'amount': 10.0 + i,
          'category': 'مصاريف عامة',
          'raw_sms': 'bulk sms $i',
          'source_sender': 'nbe',
          'received_at': DateTime.utc(2026, 1, 1).add(Duration(minutes: i)).toIso8601String(),
          'dedupe_key': 'nbe|bulk sms $i|$i',
          'created_at': DateTime.utc(2026, 1, 2).toIso8601String(),
        },
    ];
    final backup = jsonEncode(<String, dynamic>{
      'accounts': <Map<String, dynamic>>[
        <String, dynamic>{
          'id': 1,
          'bank_name': 'NBE',
          'account_type': 'bank_account',
          'last4': '1234',
          'balance': 5000.0,
        }
      ],
      'transactions': rows,
    });

    final stopwatch = Stopwatch()..start();
    final restored = await db.restoreBackupJson(backup);
    final secondRestore = await db.restoreBackupJson(backup);
    stopwatch.stop();

    final stored = await db.getTransactions();
    final debits = rows
        .where((r) => r['type'] == 'debit')
        .fold<double>(0, (sum, r) => sum + (r['amount'] as num).toDouble());
    final storedDebits = stored
        .where((r) => r['type'] == 'debit')
        .fold<double>(0, (sum, r) => sum + (r['amount'] as num).toDouble());

    print('VOLUME30 >>> restored=$restored second=$secondRestore rows=${stored.length} '
        'debits=$debits stored_debits=$storedDebits ms=${stopwatch.elapsedMilliseconds}');

    expect(restored, 1000);
    expect(secondRestore, 0);
    expect(stored, hasLength(1000));
    expect(storedDebits, debits);
    expect((await db.getAccounts()).single['balance'], 5000.0);
  }, timeout: const Timeout(Duration(minutes: 6)));
  // The case the user hits: the app is open, a bank message arrives, and the
  // transaction must appear without the user leaving the app or restarting it.
  // The record is written straight into the receiver's queue, which is exactly
  // what SmsReceiver does before it emits on the queue channel.
  testWidgets('a record queued while the app is open is imported without a restart',
      (tester) async {
    await startApp(tester);

    const MethodChannel channel = MethodChannel('smart_wallet/sms_inbox');
    final String? queuePath = await channel.invokeMethod<String>('inboxPath');
    expect(queuePath, isNotNull, reason: 'the queue path must be available');

    final File queue = File(queuePath!);
    final String record = jsonEncode(<String, Object>{
      'sender': 'CIB',
      'body': 'تم خصم مبلغ 375.50 EGP من بطاقتك المنتهية بـ 6520 لدى METRO. '
          'الرصيد المتاح 4374.50 EGP',
      'received_at': DateTime.now().toIso8601String(),
      'parts': 1,
      'source': 'sms_receiver',
    });
    queue.writeAsStringSync('$record\n', mode: FileMode.append, flush: true);
    print('QUEUED_WHILE_OPEN >>> $queuePath');

    // No lifecycle change and no restart: the app has to pick it up itself.
    await expectTransactionsEventually(
      tester,
      (List<Map<String, dynamic>> rows) => rows.any((Map<String, dynamic> r) =>
          (r['amount'] as num?)?.toDouble() == 375.5 &&
          (r['title'] as String?)?.toUpperCase().contains('METRO') == true),
      what: 'the SMS queued while the app was open was never imported',
    );
  });
  // لقطات مسارات ORA الاربعة من المحاكي: كل مسار بيتفتح من صف الاعدادات زي
  // المستخدم، واللقطة بتورّي الشاشة اللي وصلها.
  testWidgets('ora tracks from settings', (tester) async {
    final IntegrationTestWidgetsFlutterBinding binding =
        IntegrationTestWidgetsFlutterBinding.ensureInitialized();
    await startApp(tester);
    await dismissFirstRunNameDialog(tester);
    // اللقطة على أندرويد محتاجة السطح يتحوّل لصورة الأول، زي باقي اختبارات
    // الملف: من غيرها takeScreenshot بيرمي Bad state وبيضيع اللقطة.
    await ensureSurfaceConverted(binding, tester);

    await tester.tap(find.text('الإعدادات').last);
    await settle(tester);

    // لقطة رقم النسخة اللي التطبيق بيعرضه فعلاً: الإعدادات ← عن التطبيق ←
    // «الإصدار». الرقم بيتقري من kAppVersion مش من الاسم في الـmanifest.
    final Finder versionRow = find.byKey(const Key('settings-version'));
    for (var i = 0; i < 20 && versionRow.evaluate().isEmpty; i++) {
      await tester.drag(
          find.byKey(const Key('settings-list')), const Offset(0, -320));
      await settle(tester, frames: 3);
    }
    expect(versionRow, findsOneWidget, reason: 'the version row is missing');
    await tester.ensureVisible(versionRow);
    await settle(tester, frames: 2);
    await shot(binding, 'rel-01-version');

    // ولقطة صفوف المسارات الأربعة مع بعض في آخر الإعدادات.
    final Finder lastTrackRow =
        find.byKey(const Key('settings-ora-obligations'));
    for (var i = 0; i < 20 && lastTrackRow.evaluate().isEmpty; i++) {
      await tester.drag(
          find.byKey(const Key('settings-list')), const Offset(0, -320));
      await settle(tester, frames: 3);
    }
    expect(lastTrackRow, findsOneWidget, reason: 'the last track row is missing');
    await tester.ensureVisible(lastTrackRow);
    await settle(tester, frames: 4);
    await shot(binding, 'rel-02-settings-tracks');

    final List<List<String>> tracks = <List<String>>[
      <String>['ora-01-ingest-a', 'settings-ora-ingest-a'],
      <String>['ora-02-insight', 'insight-settings-row'],
      <String>['ora-03-data', 'settings-ora-data'],
      <String>['ora-04-obligations', 'settings-ora-obligations'],
    ];
    for (final List<String> t in tracks) {
      final Finder row = find.byKey(Key(t[1]));
      for (var i = 0; i < 20 && row.evaluate().isEmpty; i++) {
        await tester.drag(
          find.byKey(const Key('settings-list')), const Offset(0, -320));
        await settle(tester, frames: 3);
      }
      expect(row, findsOneWidget, reason: 'row ${t[1]} is missing');
      await tester.ensureVisible(row);
      await settle(tester, frames: 2);
      await tester.tap(row);
      await settle(tester, frames: 8);
      await shot(binding, t[0]);
      await backFromScreen(tester);
      await settle(tester, frames: 6);
    }
  });


  // 1.17.0: بداية الفترة في كشف الحساب. على الجهاز، بمحاكي حقيقي.
  //
  // الحركتين بيتولّدوا من تاريخ الجهاز نفسه، مش من تاريخ مكتوب في الاختبار:
  // واحدة جوه الشهر الميلادي وبرّه فترة المرتب، وواحدة العكس. الاختبار كان
  // بيحط «ديسمبر ٢٠٢٦» كالشهر الحالي، فبيسقط أول ما الشهر يتقلب.
  testWidgets('statement period: payday start wraps the current month',
      (tester) async {
    final db = app.DatabaseService.instance;
    final DateTime now = DateTime.now();
    final DateTime month = DateTime(now.year, now.month);
    // يوم المرتب بيتظبط على النهاردة (أو ٢ لو النهاردة أول الشهر)، عشان الحد
    // يقع جوه الجزء اللي فات من الشهر. الحركة اللي جوه الشهر وبرّه الفترة
    // تبقى امبارح — يعني دايمًا ≤ النهاردة، مش تاريخ في المستقبل.
    final int paydayDay = now.day >= 2 ? now.day : 2;
    final ({DateTime from, DateTime to}) payday = statementRange(month, paydayDay);
    // جوه الشهر الميلادي وبرّه فترة المرتب (امبارح).
    final DateTime monthOnly = now.day >= 2
        ? DateTime(month.year, month.month, now.day - 1, 12)
        : DateTime(month.year, month.month, 2, 12);
    // برّه الشهر الميلادي وجوه فترة المرتب.
    final DateTime paydayOnly = now.day >= 2
        ? DateTime(month.year, month.month + 1, 1, 12)
        : DateTime(month.year, month.month - 1, 20, 12);
    late int accountId;
    await tester.runAsync(() async {
      await db.clearAllForTesting();
      await db.addAccount(
        bankName: 'NBE',
        accountType: 'bank_account',
        last4: '1234',
        initialBalance: 5000,
      );
      accountId = (await db.getAccounts()).single['id'] as int;
      await db.writeMeta(kPaydayMetaKey, '$paydayDay');
      await db.processIncomingSms(
          'NBE', 'تم خصم مبلغ 111.00 جم من بطاقتك ***1234 لدى CARREFOUR',
          receivedAt: monthOnly);
      await db.processIncomingSms(
          'NBE', 'تم خصم مبلغ 222.00 جم من بطاقتك ***1234 لدى CARREFOUR',
          receivedAt: paydayOnly);
    });

    await startApp(tester);
    print('STAGE open-account-sheet');
    final Finder row = find.byKey(Key('account-row-$accountId'));
    await pumpUntil(tester, () => row.evaluate().isNotEmpty,
        timeout: const Duration(seconds: 30));
    await tester.ensureVisible(row);
    await settle(tester);
    await tester.tap(row);
    await settle(tester);
    expect(find.byKey(const Key('account-sheet-statement')), findsOneWidget);
    await tester.tap(find.byKey(const Key('account-sheet-statement')));
    await settle(tester);
    await pumpUntil(
        tester,
        () => find.byKey(const Key('statement-period-payday')).evaluate().isNotEmpty,
        timeout: const Duration(seconds: 30));
    print('STAGE statement-open');

    // أول الشهر (افتراضي): حركة الشهر ظاهرة، وحركة فترة المرتب اللي برّاه مش ظاهرة.
    await expectTextsEventually(
      tester,
      (List<String> texts) => texts.any((String t) => t.contains('111.00')),
      what: 'the transaction inside the current calendar month never appeared',
    );
    expect(visibleTexts(tester).any((String t) => t.contains('222.00')), isFalse,
        reason: 'the payday-period row is outside the current calendar month');
    expect(find.byKey(const Key('statement-range-label')), findsNothing);
    await shot(binding, '08-statement-month', tester: tester);

    // من يوم المرتب: العكس، والفترة مكتوبة صريحة.
    await tester.tap(find.byKey(const Key('statement-period-payday')));
    await settle(tester);
    await expectTextsEventually(
      tester,
      (List<String> texts) => texts.any((String t) => t.contains('222.00')),
      what: 'the row inside the payday period never appeared',
    );
    expect(visibleTexts(tester).any((String t) => t.contains('111.00')), isFalse,
        reason: 'the calendar-month row is outside the payday period');
    expect(find.text(statementRangeLabel(payday.from, payday.to)),
        findsOneWidget);
    print('STATEMENT_PERIOD >>> ${visibleTexts(tester).take(12).join(" || ")}');
    await shot(binding, '09-statement-payday', tester: tester);

    // نرجّع الإعداد لحاله عشان الاختبارات اللي بعده ما تتأثرش.
    await tester.runAsync(() => db.writeMeta(kPaydayMetaKey, ''));
  }, timeout: const Timeout(Duration(minutes: 6)));
}
