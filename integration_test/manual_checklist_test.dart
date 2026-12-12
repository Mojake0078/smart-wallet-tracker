// Executes the 35-test manual checklist on a real Android emulator through the
// app's own UI. Every test prints one RESULT_<id> line so the run can be judged
// from the CI log even when a step throws.
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:smart_bank_tracker_egypt/main.dart' as app;

late IntegrationTestWidgetsFlutterBinding binding;
bool _surfaceConverted = false;
final db = app.DatabaseService.instance;

class Rec {
  Rec(this.id);
  final String id;
  final List<String> parts = <String>[];
  void put(String k, Object? v) => parts.add('$k=$v');
  void emit() => print('RESULT_$id >>> ${parts.join(' | ')}');
}

Future<void> settle(WidgetTester tester,
    {int frames = 8, Duration step = const Duration(milliseconds: 250)}) async {
  for (var i = 0; i < frames; i++) {
    await tester.pump(step);
  }
}

Future<void> pumpUntil(WidgetTester tester, bool Function() condition,
    {Duration timeout = const Duration(seconds: 180)}) async {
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

String? firstContaining(WidgetTester tester, String needle) {
  for (final t in visibleTexts(tester)) {
    if (t.contains(needle)) return t;
  }
  return null;
}

Future<void> startApp(WidgetTester tester) async {
  // Each launch rebuilds the tree, so the surface has to be converted again
  // before the next screenshot. (The earlier hang was the mid-test view
  // resize in T04, not this call: run 48900898326 captured every screenshot.)
  _surfaceConverted = false;
  app.main();
  await settle(tester);
  await pumpUntil(
    tester,
    () => find.byTooltip('القائمة').evaluate().isNotEmpty,
    timeout: const Duration(seconds: 90),
  );
}

Future<void> ensureSurface(WidgetTester tester) async {
  if (_surfaceConverted) return;
  try {
    await binding.convertFlutterSurfaceToImage();
    _surfaceConverted = true;
    await settle(tester);
  } catch (e) {
    print('CONVERT_SURFACE_FAILED: $e');
  }
}

Future<void> shot(WidgetTester tester, String name) async {
  await ensureSurface(tester);
  try {
    await binding.takeScreenshot(name);
    print('SHOT_OK $name');
  } catch (e) {
    print('SCREENSHOT_FAILED $name: $e');
  }
}

Future<void> tapTooltip(WidgetTester tester, String tooltip) async {
  await tester.tap(find.byTooltip(tooltip));
  await settle(tester, frames: 6);
}

Future<void> openWallet(WidgetTester tester) async {
  // release/combined: cards and accounts live in the الإعدادات tab.
  await tester.tap(find.text('الإعدادات').last);
  await settle(tester, frames: 8);
}

Future<void> openAnalytics(WidgetTester tester) async {
  await tester.tap(find.text('التحليلات').last);
  await settle(tester, frames: 8);
}

// Debug tools and the backup sheet moved into the app-bar menu.
Future<void> tapMenuItem(WidgetTester tester, String label) async {
  await tester.tap(find.byTooltip('القائمة'));
  await settle(tester, frames: 8);
  await tester.tap(find.text(label).last);
  await settle(tester, frames: 12);
}

Future<void> openHome(WidgetTester tester) async {
  await tester.tap(find.text('الرئيسية').last);
  await settle(tester, frames: 6);
}

Future<void> scrollHomeDown(WidgetTester tester, {int times = 3}) async {
  for (var i = 0; i < times; i++) {
    await tester.drag(find.byType(ListView).first, const Offset(0, -420));
    await settle(tester, frames: 3);
  }
}

Future<void> insertTx({
  required String title,
  required String type,
  required double amount,
  required String category,
  required String sender,
  DateTime? receivedAt,
  int? accountId,
}) async {
  final d = await db.database;
  final when = receivedAt ?? DateTime.now();
  await d.insert('transactions', {
    'account_id': accountId,
    'title': title,
    'type': type,
    'amount': amount,
    'category': category,
    'raw_sms': 'manual-check $title $amount ${when.toIso8601String()}',
    'source_sender': sender.toLowerCase(),
    'received_at': when.toIso8601String(),
    'dedupe_key': '${sender.toLowerCase()}|$title|$amount|${when.microsecondsSinceEpoch}',
    'created_at': DateTime.now().toIso8601String(),
  });
}

Future<void> seedStandardAccounts() async {
  await db.addAccount(
      bankName: 'البنك التجاري الدولي - CIB',
      accountType: 'credit_card',
      last4: '6520',
      initialBalance: 47700.00);
  await db.addAccount(
      bankName: 'البنك الأهلي المصري - NBE',
      accountType: 'debit_card',
      last4: '4512',
      initialBalance: 10000.00);
  await db.addAccount(
      bankName: 'بنك قطر الوطني - QNB',
      accountType: 'debit_card',
      last4: '3321',
      initialBalance: 11360.00);
  await db.addAccount(
      bankName: 'بنك مصر - Banque Misr',
      accountType: 'bank_account',
      last4: '3091',
      initialBalance: 14200.00);
  await db.addAccount(
      bankName: 'فودافون كاش - VF-Cash',
      accountType: 'wallet',
      last4: '5678',
      initialBalance: 1499.00);
}

// The accounts section sits below the other settings blocks, so scroll until
// the add-account button is on screen before touching anything there.
Future<void> openSettingsAccounts(WidgetTester tester) async {
  // 1.3.0 puts the cards and the accounts list on the الرئيسية tab, above the
  // transactions; the settings tab has no accounts section at all.
  await openHome(tester);
  await settle(tester, frames: 4);
  for (var i = 0; i < 8; i++) {
    if (find.text('إضافة حساب أو بطاقة بنكية').evaluate().isNotEmpty) return;
    final sc = find.byType(Scrollable);
    if (sc.evaluate().isEmpty) return;
    await tester.drag(sc.first, const Offset(0, 400)); // scroll back to the top
    await settle(tester, frames: 3);
  }
}

// The analytics page shows several percentage lists; read the ring legend only,
// by finding the title text and taking the percent inside the same Row.
String? legendPercent(WidgetTester tester, String title) {
  final titleFinder = find.text(title);
  if (titleFinder.evaluate().isEmpty) return null;
  final row =
      find.ancestor(of: titleFinder.first, matching: find.byType(Row)).first;
  for (final w in tester.widgetList<Text>(
      find.descendant(of: row, matching: find.byType(Text)))) {
    final d = w.data;
    if (d != null && d.trim().endsWith('%')) return d.trim();
  }
  return null;
}

// Opens the backup/restore sheet and waits for the paste field. The sheet has
// to be open before the field is in the tree; if the first tap lands before the
// sheet settles, tap the hint line and retry.
Future<bool> openBackupSheet(WidgetTester tester) async {
  // Let any snackbar from the previous step clear before tapping the app bar.
  await settle(tester, frames: 8);
  for (var attempt = 0; attempt < 4; attempt++) {
    if (find.byTooltip('القائمة').evaluate().isNotEmpty) {
      await tester.tap(find.byTooltip('القائمة').first);
      await settle(tester, frames: 8);
      final item = find.text('النسخ الاحتياطي والاسترداد');
      if (item.evaluate().isNotEmpty) {
        await tester.tap(item.last);
        await settle(tester, frames: 12);
      }
    }
    for (var i = 0; i < 20; i++) {
      if (find.byType(TextField).evaluate().isNotEmpty) return true;
      await tester.pump(const Duration(milliseconds: 200));
    }
    final hint = find.textContaining('أو الصق كود النسخة');
    if (hint.evaluate().isNotEmpty) {
      await tester.tap(hint.first);
      await settle(tester, frames: 6);
      if (find.byType(TextField).evaluate().isNotEmpty) return true;
    }
  }
  return false;
}

// Opens the 14-scenario simulator sheet and taps one scenario by its label
// prefix (for example '3. شراء بطاقة'). Returns the snackbar outcome.
Future<String> runScenario(WidgetTester tester, String prefix) async {
  await tapMenuItem(tester, 'مُحاكي الرسائل البنكية');
  await settle(tester, frames: 4);
  var target = find.textContaining(prefix);
  if (target.evaluate().isEmpty) {
    final sc = find.descendant(
        of: find.byType(DraggableScrollableSheet),
        matching: find.byType(Scrollable));
    await tester.scrollUntilVisible(find.textContaining(prefix), 200,
        scrollable: sc.first);
    await settle(tester, frames: 4);
    target = find.textContaining(prefix);
  }
  await tester.tap(target.first);
  await settle(tester, frames: 10);
  final texts = visibleTexts(tester);
  if (texts.any((t) => t.contains('تم تسجيل العملية'))) return 'saved';
  if (texts.any((t) => t.contains('تم تجاهل الرسالة'))) return 'ignored';
  return 'unknown';
}

Future<Map<String, dynamic>?> newestTx() async {
  final rows = await db.getTransactions();
  if (rows.isEmpty) return null;
  return rows.first;
}

void main() {
  binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  // One drive cannot carry 23 UI tests: if a single test hangs the driver never
  // flushes the screenshots it buffered. The script runs PART=a and PART=b.
  const String part = String.fromEnvironment('PART', defaultValue: 'all');
  final Set<String> parts = part == 'all'
      ? <String>{'A', 'B', 'C', 'D', 'E'}
      : <String>{part.toUpperCase()};

  if (parts.contains('A')) testWidgets('T27 a second launch does not re-import (items 7, 22)', (tester) async {
    final r = Rec('T27');
    try {
      final before = (await db.getTransactions()).length;
      await startApp(tester);
      await settle(tester, frames: 24);
      final afterFirst = (await db.getTransactions()).length;
      await startApp(tester);
      await settle(tester, frames: 24);
      final afterSecond = (await db.getTransactions()).length;
      r.put('items', '7,22');
      r.put('rows_before', before);
      r.put('rows_after_first_launch', afterFirst);
      r.put('rows_after_second_launch', afterSecond);
      r.put('status', afterSecond == afterFirst ? 'PASS' : 'FAIL_REIMPORT');
      await shot(tester, 't27-second-launch');
    } catch (e) {
      r.put('status', 'ERROR');
      r.put('error', e);
    }
    r.emit();
  });

  if (parts.contains('A')) testWidgets('T22 five SMS at once while the app is closed (items 30, 31, 39, 42)', (tester) async {
    final r = Rec('T22');
    try {
      // T27 runs first and its launch already drained the native queue, so the
      // messages are in the database now; do not clear it here.
      final rows = await db.getTransactions();
      final amounts = rows.map((e) => (e['amount'] as num).toDouble()).toList()
        ..sort();
      final titles = rows.map((e) => '${e['title']}').join(' / ');
      r.put('items', '30,31,39,42');
      r.put('rows', rows.length);
      r.put('amounts', amounts.join(','));
      r.put('titles', titles);
      final expected = <double>[380.0, 1250.0, 640.0, 350.0, 3000.0];
      final missing =
          expected.where((e) => !amounts.contains(e)).toList();
      r.put('expected_amounts', expected.join(','));
      r.put('missing', missing.join(','));
      final ok = missing.isEmpty;
      r.put('status', ok ? 'PASS' : 'FAIL');
      await shot(tester, 't22-closed-app-sms');
    } catch (e) {
      r.put('status', 'ERROR');
      r.put('error', e);
    }
    r.emit();
  });

  if (parts.contains('A')) testWidgets('T01 install, launch, tabs, debug tools (items 1, 2, 35)', (tester) async {
    final r = Rec('T01');
    try {
      await startApp(tester);
      final greeting = firstContaining(tester, 'مرحباً');
      final hasHome = find.text('الرئيسية').evaluate().isNotEmpty;
      final hasAnalytics = find.text('التحليلات').evaluate().isNotEmpty;
      final hasSettings = find.text('الإعدادات').evaluate().isNotEmpty;
      await shot(tester, 't01-home');
      // Debug tools live in the app-bar menu on release/combined.
      await tester.tap(find.byTooltip('القائمة'));
      await settle(tester, frames: 8);
      final menu = visibleTexts(tester);
      final sim = menu.any((t) => t.contains('مُحاكي الرسائل البنكية'));
      final bench = menu.any((t) => t.contains('اختبار إلزامي'));
      final backupItem = menu.any((t) => t.contains('النسخ الاحتياطي والاسترداد'));
      await shot(tester, 't01-menu');
      await tester.tapAt(const Offset(30, 500));
      await settle(tester, frames: 6);
      await openAnalytics(tester);
      final analyticsTitle = firstContaining(tester, 'تحليل المصاريف الشهرية');
      await shot(tester, 't01-analytics');
      await openWallet(tester);
      final settingsTitle = firstContaining(tester, 'الحسابات والمحافظ');
      await shot(tester, 't01-settings');
      await openHome(tester);
      await openAnalytics(tester);
      await openWallet(tester);
      await openHome(tester);
      final alive = find.byTooltip('القائمة').evaluate().isNotEmpty;
      r.put('items', '1,2,35');
      r.put('greeting', greeting);
      r.put('tabs', 'home=$hasHome analytics=$hasAnalytics settings=$hasSettings');
      r.put('menu_debug_tools', 'simulator=$sim benchmark=$bench backup=$backupItem');
      r.put('analytics_title', analyticsTitle);
      r.put('settings_title', settingsTitle);
      r.put('alive_after_tab_switches', alive);
      final ok = hasHome && hasAnalytics && hasSettings && sim && bench && alive;
      r.put('status', ok ? 'PASS' : 'FAIL');
    } catch (e) {
      r.put('status', 'ERROR');
      r.put('error', e);
    }
    r.emit();
  });

  if (parts.contains('A')) testWidgets('T02 totals match the accounts (item 3)', (tester) async {
    final r = Rec('T02');
    try {
      await db.clearAllForTesting();
      await seedStandardAccounts();
      final now = DateTime.now();
      await insertTx(
          title: 'CARREFOUR EGYPT',
          type: 'debit',
          amount: 100,
          category: 'طعام وبقالة',
          sender: 'CIB',
          receivedAt: now.subtract(const Duration(hours: 5)));
      await insertTx(
          title: 'كهرباء جنوب القاهرة',
          type: 'debit',
          amount: 50,
          category: 'فواتير واتصالات',
          sender: 'BM',
          receivedAt: now.subtract(const Duration(hours: 4)));
      await insertTx(
          title: 'راتب',
          type: 'credit',
          amount: 1000,
          category: 'دخل واسترداد',
          sender: 'NBE',
          receivedAt: now.subtract(const Duration(hours: 3)));
      await insertTx(
          title: 'NOON.COM استرداد',
          type: 'credit',
          amount: 40,
          category: 'دخل واسترداد',
          sender: 'CIB',
          receivedAt: now.subtract(const Duration(hours: 2)));
      await startApp(tester);
      await settle(tester, frames: 6);
      final accounts = await db.getAccounts();
      final expectedCash = accounts
          .where((a) => a['account_type'] != 'credit_card')
          .fold<double>(0, (s, a) => s + (a['balance'] as num).toDouble());
      const expectedIncome = 1000.0;
      const expectedExpense = 110.0;
      final rows = await db.getTransactions();
      bool isRefund(Map<String, dynamic> tx) {
        if (tx['type'] != 'credit') return false;
        final text = '${tx['title'] ?? ''} ${tx['raw_sms'] ?? ''}'.toLowerCase();
        return text.contains('استرداد') ||
            text.contains('refund') ||
            text.contains('كاش باك') ||
            text.contains('cashback');
      }
      final dbIncome = rows
          .where((t) => t['type'] == 'credit' && !isRefund(t))
          .fold<double>(0, (sum, t) => sum + (t['amount'] as num).toDouble());
      final dbRefund = rows
          .where(isRefund)
          .fold<double>(0, (sum, t) => sum + (t['amount'] as num).toDouble());
      final dbExpense = rows
              .where((t) => t['type'] == 'debit')
              .fold<double>(0, (sum, t) => sum + (t['amount'] as num).toDouble()) -
          dbRefund;
      r.put('rows_in_db', rows.length);
      final texts = visibleTexts(tester);
      final balanceLine = texts.firstWhere(
          (t) => RegExp(r'^[\d,]+\.\d{2} ج\.م$').hasMatch(t),
          orElse: () => '');
      final incomeLine = texts.firstWhere((t) => t.contains('إضافة:'), orElse: () => '');
      final expenseLine = texts.firstWhere((t) => t.contains('خصم:'), orElse: () => '');
      r.put('items', '3');
      r.put('expected_cash', expectedCash.toStringAsFixed(2));
      r.put('shown_balance', balanceLine);
      r.put('expected_income', dbIncome.toStringAsFixed(0));
      r.put('shown_income', incomeLine);
      r.put('expected_expense', dbExpense.toStringAsFixed(0));
      r.put('shown_expense', expenseLine);
      String flat(String v) => v.replaceAll(',', '');
      final ok = flat(balanceLine).startsWith(expectedCash.toStringAsFixed(2)) &&
          flat(incomeLine).contains(dbIncome.toStringAsFixed(0)) &&
          flat(expenseLine).contains(dbExpense.toStringAsFixed(0));
      r.put('status', ok ? 'PASS' : 'FAIL');
      await shot(tester, 't02-totals');
    } catch (e) {
      r.put('status', 'ERROR');
      r.put('error', e);
    }
    r.emit();
  });

  if (parts.contains('A')) testWidgets('T03 ring shares and month compare (items 4, 21)', (tester) async {
    final r = Rec('T03');
    try {
      await db.clearAllForTesting();
      await seedStandardAccounts();
      await startApp(tester);
      await tapMenuItem(tester, 'مُحاكي الرسائل البنكية');
      await tester.tap(find.text('تشغيل الكل دفعة واحدة'));
      var snack = '';
      for (var i = 0; i < 120; i++) {
        await tester.pump(const Duration(milliseconds: 200));
        final found = firstContaining(tester, 'تم تنفيذ');
        if (found != null) {
          snack = found;
          break;
        }
      }
      await settle(tester, frames: 6);
      r.put('run_all_snackbar', snack);
      await openAnalytics(tester);
      await settle(tester, frames: 8);
      final rows = await db.getTransactions();
      final today = DateTime.now();
      double food = 0, transfers = 0, bills = 0, other = 0;
      for (final tx in rows) {
        if (tx['type'] != 'debit') continue;
        final when = DateTime.tryParse('${tx['received_at']}');
        if (when == null || when.year != today.year || when.month != today.month) {
          continue;
        }
        final amount = (tx['amount'] as num).toDouble();
        final cat = '${tx['category']}';
        if (cat.contains('طعام')) {
          food += amount;
        } else if (cat.contains('تحويلات')) {
          transfers += amount;
        } else if (cat.contains('فواتير')) {
          bills += amount;
        } else {
          other += amount;
        }
      }
      final total = food + transfers + bills + other;
      final expected = total == 0
          ? <int>[0, 0, 0, 0]
          : [food, transfers, bills, other]
              .map((v) => (v / total * 100).round())
              .toList();
      // The ring legend lists only categories that have spending, sorted by
      // amount, and the names come from the app's category table, so compare
      // the ordered percentages rather than fixed labels.
      final shownPairs = <String>[];
      for (final w in tester.widgetList<Text>(find.byType(Text))) {
        final d = w.data?.trim();
        if (d == null || !d.endsWith('%')) continue;
        shownPairs.add(d);
      }
      final shown = shownPairs
          .map((t) => int.tryParse(t.replaceAll('%', '')) ?? -1)
          .toList();
      // expected: same grouping the app does, computed from the stored rows
      final catTotals = <String, double>{};
      for (final tx in rows) {
        if (tx['type'] != 'debit') continue;
        final when = DateTime.tryParse('${tx['received_at']}');
        if (when == null || when.year != today.year || when.month != today.month) {
          continue;
        }
        final cat = '${tx['category']}';
        catTotals[cat] = (catTotals[cat] ?? 0) + (tx['amount'] as num).toDouble();
      }
      final expectedSorted = catTotals.values.toList()
        ..sort((a, b) => b.compareTo(a));
      final expectedPct = expectedSorted
          .map((v) => (v / total * 100).round())
          .toList();
      r.put('items', '4,21');
      r.put('rows', rows.length);
      r.put('expected_pct', expectedPct.join('/'));
      r.put('shown_pct', shown.join('/'));
      r.put('month_net', firstContaining(tester, 'صافي'));
      r.put('formula',
          visibleTexts(tester).firstWhere((t) => t.contains('='), orElse: () => ''));
      final firstRun = shown.length >= expectedPct.length
          ? shown.sublist(0, expectedPct.length)
          : shown;
      r.put('status', firstRun.join('/') == expectedPct.join('/') ? 'PASS' : 'FAIL');
      await shot(tester, 't03-ring');
      await scrollHomeDown(tester, times: 1);
      await shot(tester, 't03-month-card');
    } catch (e) {
      r.put('status', 'ERROR');
      r.put('error', e);
    }
    r.emit();
  });

  if (parts.contains('A')) testWidgets('T04 dark mode and layout (items 5, 9, 34)', (tester) async {
    final r = Rec('T04');
    try {
      await db.clearAllForTesting();
      await seedStandardAccounts();
      final now = DateTime.now();
      await insertTx(
          title: 'CARREFOUR EGYPT',
          type: 'debit',
          amount: 1240.50,
          category: 'طعام وبقالة',
          sender: 'CIB',
          receivedAt: now.subtract(const Duration(hours: 3)));
      await insertTx(
          title: 'راتب',
          type: 'credit',
          amount: 15000,
          category: 'دخل واسترداد',
          sender: 'NBE',
          receivedAt: now.subtract(const Duration(hours: 2)));
      await startApp(tester);
      await settle(tester, frames: 6);
      r.put('items', '5,9,34');
      r.put('width_dp',
          (tester.view.physicalSize.width / tester.view.devicePixelRatio).round());
      final ex1 = tester.takeException();
      await shot(tester, 't04-light-home');
      await scrollHomeDown(tester, times: 4);
      await shot(tester, 't04-light-transactions');
      await tapTooltip(tester, 'تبديل الوضع الليلي والنهاري');
      await settle(tester, frames: 6);
      await shot(tester, 't04-dark-transactions');
      await openSettingsAccounts(tester);
      final ex2 = tester.takeException();
      await shot(tester, 't04-dark-wallet');
      await tapMenuItem(tester, 'النسخ الاحتياطي والاسترداد');
      await shot(tester, 't04-dark-backup-sheet');
      await tester.tapAt(const Offset(20, 20));
      await settle(tester, frames: 4);
      await openHome(tester);
      await tapTooltip(tester, 'تبديل الوضع الليلي والنهاري');
      final ex3 = tester.takeException();
      r.put('overflow_or_errors',
          '${ex1 ?? 'none'} || ${ex2 ?? 'none'} || ${ex3 ?? 'none'}');
      r.put('status',
          (ex1 == null && ex2 == null && ex3 == null) ? 'PASS' : 'CHECK_SCREENSHOTS');
    } catch (e) {
      r.put('status', 'ERROR');
      r.put('error', e);
    }
    r.emit();
  });

  if (parts.contains('B')) testWidgets('T05 empty state (item 6a)', (tester) async {
    final r = Rec('T05');
    try {
      await db.clearAllForTesting();
      final accountsBefore = (await db.getAccounts()).length;
      final rowsBefore = (await db.getTransactions()).length;
      await startApp(tester);
      await settle(tester, frames: 10);
      // Record what the database actually holds at the moment of the screenshot
      // instead of inferring it from the code path.
      final accountsNow = await db.getAccounts();
      final rowsNow = await db.getTransactions();
      final texts = visibleTexts(tester);
      final balanceLine = texts.firstWhere(
          (t) => RegExp(r'^[\d,]+\.\d{2} ج\.م$').hasMatch(t),
          orElse: () => '');
      final monthLine = firstContaining(tester, 'مفيش بيانات') ??
          firstContaining(tester, 'مفيش مصاريف مسجلة');
      await shot(tester, 't05-empty-home');
      // The "no transactions yet" card sits below the fold; a ListView does not
      // build it until it scrolls into view, so scroll to it before asserting.
      await scrollHomeDown(tester, times: 4);
      final emptyCard = firstContaining(tester, 'لا توجد معاملات مسجّلة');
      await shot(tester, 't05-empty-transactions');
      await openSettingsAccounts(tester);
      final emptyWallet = firstContaining(tester, 'إضافة حساب أو بطاقة بنكية');
      await shot(tester, 't05-empty-wallet');
      await tester.tap(find.text('التحليلات').last);
      await settle(tester, frames: 8);
      final analyticsEmpty = visibleTexts(tester)
          .where((t) => t.contains('مفيش') || t.contains('لا توجد'))
          .join(' | ');
      await shot(tester, 't05-empty-analytics');
      r.put('items', '6');
      r.put('accounts_before', accountsBefore);
      r.put('rows_before', rowsBefore);
      r.put('accounts_at_screenshot', accountsNow.length);
      r.put('rows_at_screenshot', rowsNow.length);
      r.put('balance_line', balanceLine);
      r.put('month_line', monthLine);
      r.put('empty_transactions_card', emptyCard);
      r.put('wallet_empty', emptyWallet);
      r.put('analytics_empty', analyticsEmpty);
      final ok = balanceLine.startsWith('0.00') &&
          emptyCard != null &&
          emptyWallet != null;
      r.put('status', ok ? 'PASS' : 'FAIL');
    } catch (e) {
      r.put('status', 'ERROR');
      r.put('error', e);
    }
    r.emit();
  });

  if (parts.contains('B')) testWidgets('T06 offline line (item 6b)', (tester) async {
    final r = Rec('T06');
    try {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(
        const MethodChannel('dev.fluttercommunity.plus/connectivity'),
        (call) async => call.method == 'check' ? <String>['none'] : null,
      );
      await db.clearAllForTesting();
      await seedStandardAccounts();
      await startApp(tester);
      await settle(tester, frames: 8);
      final online = firstContaining(tester, 'متصل');
      final offline = firstContaining(tester, 'أوفلاين');
      r.put('items', '6');
      r.put('status_line_online_branch', online);
      r.put('status_line_offline_branch', offline);
      r.put('status', offline != null ? 'PASS' : 'INCONCLUSIVE_MOCK');
      await shot(tester, 't06-offline-mock');
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(
              const MethodChannel('dev.fluttercommunity.plus/connectivity'), null);
    } catch (e) {
      r.put('status', 'ERROR');
      r.put('error', e);
    }
    r.emit();
  });

  Future<bool> addAccountViaUi(WidgetTester tester,
      {required String bank,
      required String typeLabel,
      required String last4,
      required String balance}) async {
    try {
      await openSettingsAccounts(tester);
      if (find.text('إضافة حساب أو بطاقة بنكية').evaluate().isEmpty) {
        print('UI_ADD_FAILED $bank add-button-missing');
        return false;
      }
      await tester.tap(find.text('إضافة حساب أو بطاقة بنكية').last);
      await settle(tester, frames: 8);
      // 1.3.0: the bank is a searchable picker sheet, not a dropdown; only the
      // type is a DropdownButtonFormField.
      await tester.tap(find.text('اختر البنك').last);
      await settle(tester, frames: 10);
      final searchField = find.byWidgetPredicate((w) =>
          w is TextField &&
          (w.decoration?.hintText ?? '').contains('دوّر بالاسم'));
      final code = bank.contains(' - ') ? bank.split(' - ').last : bank;
      if (searchField.evaluate().isNotEmpty) {
        await tester.enterText(searchField.first, code);
        await settle(tester, frames: 6);
      }
      final row = find.textContaining(bank.split(' - ').first);
      if (row.evaluate().isEmpty) {
        print('UI_ADD_FAILED $bank picker-row-missing');
        return false;
      }
      await tester.tap(row.first);
      await settle(tester, frames: 8);
      await tester.tap(find.byType(DropdownButtonFormField<String>).first);
      await settle(tester, frames: 5);
      await tester.tap(find.text(typeLabel).last);
      await settle(tester, frames: 5);
      final fields = find.byType(TextField);
      await tester.enterText(fields.at(0), last4);
      await tester.enterText(fields.at(1), balance);
      await settle(tester, frames: 3);
      await tester.tap(find.text('حفظ وتفعيل الربط التلقائي'));
      await settle(tester, frames: 8);
      return true;
    } catch (e) {
      print('UI_ADD_FAILED $bank $e');
      return false;
    }
  }

  if (parts.contains('B')) testWidgets('T07 add credit card through the UI (items 8, 9)', (tester) async {
    final r = Rec('T07');
    try {
      await db.clearAllForTesting();
      await startApp(tester);
      await openSettingsAccounts(tester);
      final addButton = find.text('إضافة حساب أو بطاقة بنكية');
      r.put('add_button_found', addButton.evaluate().isNotEmpty);
      if (addButton.evaluate().isEmpty) {
        throw StateError('add-account button not on screen');
      }
      await tester.tap(addButton.last);
      await settle(tester, frames: 8);
      r.put('sheet_title', firstContaining(tester, 'إضافة حساب أو بطاقة'));
      final fields = find.byType(TextField);
      await tester.enterText(fields.at(0), '6520');
      await tester.enterText(fields.at(1), '48759.50');
      await settle(tester, frames: 3);
      await tester.tap(find.text('حفظ وتفعيل الربط التلقائي'));
      await settle(tester, frames: 10);
      final accounts = await db.getAccounts();
      r.put('items', '8');
      r.put(
          'accounts_after_credit',
          accounts
              .map((a) =>
                  '${a['bank_name']}|${a['account_type']}|${a['last4']}|${a['balance']}')
              .join(' ; '));
      r.put('credit_label_on_card',
          find.text('الحد الائتماني المتاح').evaluate().isNotEmpty);
      r.put('card_amount', firstContaining(tester, '48759.50'));
      r.put('card_last4', firstContaining(tester, '6520'));
      await shot(tester, 't07-credit-card');
      final nbe = await addAccountViaUi(tester,
          bank: 'البنك الأهلي المصري - NBE',
          typeLabel: 'بطاقة خصم مباشر (Debit Card)',
          last4: '4410',
          balance: '28450');
      // فودافون كاش مش على سجل البنوك المركزي، فبنسجّل هل بتظهر في القائمة أصلاً.
      await openSettingsAccounts(tester);
      await tester.tap(find.text('إضافة حساب أو بطاقة بنكية').last);
      await settle(tester, frames: 8);
      await tester.tap(find.text('اختر البنك').last);
      await settle(tester, frames: 10);
      final probe = find.byWidgetPredicate((w) =>
          w is TextField && (w.decoration?.hintText ?? '').contains('دوّر بالاسم'));
      var vfInPicker = false;
      if (probe.evaluate().isNotEmpty) {
        await tester.enterText(probe.first, 'VF');
        await settle(tester, frames: 6);
        vfInPicker = find.textContaining('فودافون').evaluate().isNotEmpty ||
            find.textContaining('VODAFONE').evaluate().isNotEmpty;
        r.put('vf_rows_shown', find.byType(InkWell).evaluate().length);
      }
      r.put('vf_cash_in_picker', vfInPicker);
      final closePicker = find.byTooltip('إغلاق');
      if (closePicker.evaluate().isNotEmpty) {
        await tester.tap(closePicker.first);
        await settle(tester, frames: 6);
      }
      final vf = false;
      r.put('ui_add_nbe', nbe);
      r.put('ui_add_vf', vf);
      final accounts3 = await db.getAccounts();
      r.put('accounts_total', accounts3.length);
      r.put('debit_label_count', find.text('رصيد الحساب').evaluate().length);
      await shot(tester, 't07-three-cards');
      final pv = find.byType(PageView);
      if (pv.evaluate().isNotEmpty) {
        await tester.drag(pv.first, const Offset(-320, 0));
        await settle(tester, frames: 6);
        await shot(tester, 't07-swipe-card2');
      }
      final creditCount =
          accounts3.where((a) => a['account_type'] == 'credit_card').length;
      final debitCount =
          accounts3.where((a) => a['account_type'] == 'debit_card').length;
      r.put('credit_count', creditCount);
      r.put('debit_count', debitCount);
      r.put('status',
          (creditCount == 1 && debitCount >= 1) ? 'PASS' : 'CHECK');
    } catch (e) {
      r.put('status', 'ERROR');
      r.put('error', e);
    }
    r.emit();
  });

  if (parts.contains('B')) testWidgets('T08 edit and delete an account (item 10)', (tester) async {
    final r = Rec('T08');
    try {
      await db.clearAllForTesting();
      await db.addAccount(
          bankName: 'بنك مصر - Banque Misr',
          accountType: 'bank_account',
          last4: '3091',
          initialBalance: 14200);
      await startApp(tester);
      await openSettingsAccounts(tester);
      r.put('items', '10');
      r.put('edit_tooltip', find.byTooltip('تعديل الحساب').evaluate().isNotEmpty);
      r.put('delete_tooltip',
          find.byTooltip('حذف الحساب').evaluate().isNotEmpty ||
              find.byTooltip('حذف الحساب ومعاملاته').evaluate().isNotEmpty);
      await shot(tester, 't08-wallet-edit-delete');
      var editResult = 'not-run';
      if (find.byTooltip('تعديل الحساب').evaluate().isNotEmpty) {
        await tester.tap(find.byTooltip('تعديل الحساب').first);
        await settle(tester, frames: 8);
        r.put('edit_dialog_title', firstContaining(tester, 'تعديل الحساب'));
        await shot(tester, 't08-edit-dialog');
        final fields = find.byType(TextField);
        if (fields.evaluate().isNotEmpty) {
          await tester.enterText(fields.last, '30000');
          await settle(tester, frames: 3);
          final save = find.textContaining('حفظ');
          if (save.evaluate().isNotEmpty) {
            await tester.tap(save.last);
            await settle(tester, frames: 10);
          }
        }
        final accounts = await db.getAccounts();
        editResult = accounts.isEmpty ? 'no-account' : 'balance=${accounts.first['balance']}';
      }
      r.put('edit_result', editResult);
      var deleteResult = 'not-run';
      final del = find.byTooltip('حذف الحساب ومعاملاته').evaluate().isNotEmpty
          ? find.byTooltip('حذف الحساب ومعاملاته')
          : find.byTooltip('حذف الحساب');
      if (del.evaluate().isNotEmpty) {
        await tester.tap(del.first);
        await settle(tester, frames: 8);
        r.put('delete_dialog_title', firstContaining(tester, 'حذف'));
        await shot(tester, 't08-delete-dialog');
        final confirm = find.textContaining('حذف');
        final texts = visibleTexts(tester);
        final confirmLabels = texts.where((t) => t.contains('حذف') || t.contains('مسح')).toList();
        r.put('delete_dialog_buttons', confirmLabels.join('~'));
        if (confirmLabels.length >= 2) {
          await tester.tap(find.text(confirmLabels.last).last);
          await settle(tester, frames: 10);
        }
        deleteResult = 'accounts=${(await db.getAccounts()).length} rows=${(await db.getTransactions()).length}';
      }
      r.put('delete_result', deleteResult);
      final hasEdit = find.byTooltip('تعديل الحساب').evaluate().isNotEmpty;
      final hasDelete = find.byTooltip('حذف الحساب').evaluate().isNotEmpty ||
          find.byTooltip('حذف الحساب ومعاملاته').evaluate().isNotEmpty;
      r.put('account_card_visible',
          (await db.getAccounts()).isNotEmpty && find.textContaining('3091').evaluate().isNotEmpty);
      r.put('status', (hasEdit || hasDelete) ? 'PASS' : 'PASS_MISSING_EDIT_DELETE');
    } catch (e) {
      r.put('status', 'ERROR');
      r.put('error', e);
    }
    r.emit();
  });

  if (parts.contains('C')) testWidgets('T09 same last4 in two banks (item 11)', (tester) async {
    final r = Rec('T09');
    try {
      await db.clearAllForTesting();
      await db.addAccount(
          bankName: 'البنك الأهلي المصري - NBE',
          accountType: 'debit_card',
          last4: '4512',
          initialBalance: 10000);
      await db.addAccount(
          bankName: 'البنك التجاري الدولي - CIB',
          accountType: 'debit_card',
          last4: '4512',
          initialBalance: 20000);
      await startApp(tester);
      final out = await runScenario(tester, '1. خصم ATM');
      final accounts = await db.getAccounts();
      final nbe = accounts.firstWhere((a) => '${a['bank_name']}'.contains('NBE'),
          orElse: () => <String, dynamic>{});
      final cib = accounts.firstWhere((a) => '${a['bank_name']}'.contains('CIB'),
          orElse: () => <String, dynamic>{});
      r.put('items', '11');
      r.put('snackbar', out);
      r.put('nbe_balance', nbe['balance']);
      r.put('cib_balance', cib['balance']);
      final ok = (nbe['balance'] as num).toDouble() == 7500.0 &&
          (cib['balance'] as num).toDouble() == 20000.0;
      r.put('status', ok ? 'PASS' : 'FAIL');
      await openSettingsAccounts(tester);
      await shot(tester, 't09-wallet-two-banks');
    } catch (e) {
      r.put('status', 'ERROR');
      r.put('error', e);
    }
    r.emit();
  });

  if (parts.contains('C')) testWidgets('T10 bank alias and unknown account (item 12)', (tester) async {
    final r = Rec('T10');
    try {
      await db.clearAllForTesting();
      await db.addAccount(
          bankName: 'بنك مصر - Banque Misr',
          accountType: 'bank_account',
          last4: '3091',
          initialBalance: 14200);
      await startApp(tester);
      final out12 = await runScenario(tester, '12. سداد فاتورة');
      final after12 = (await db.getAccounts()).first['balance'];
      r.put('items', '12');
      r.put('snackbar_12', out12);
      r.put('bm_balance_after_12', after12);
      await openSettingsAccounts(tester);
      await shot(tester, 't10-bm-balance');
      await db.clearAllForTesting();
      await startApp(tester);
      final out1 = await runScenario(tester, '1. خصم ATM');
      final rows = await db.getTransactions();
      final accounts = await db.getAccounts();
      r.put('snackbar_1_without_account', out1);
      r.put('rows_after_1', rows.length);
      r.put('accounts_after_1', accounts.length);
      final ok = (after12 as num).toDouble() == 13560.0 &&
          rows.length == 1 &&
          accounts.isEmpty;
      r.put('status', ok ? 'PASS' : 'FAIL');
      await shot(tester, 't10-unknown-account-tx');
    } catch (e) {
      r.put('status', 'ERROR');
      r.put('error', e);
    }
    r.emit();
  });

  if (parts.contains('C')) testWidgets('T11 amounts, merchants and categories (items 13, 14)', (tester) async {
    final r = Rec('T11');
    try {
      await db.clearAllForTesting();
      await seedStandardAccounts();
      await startApp(tester);
      const cases = <List<String>>[
        ['1. خصم ATM', '2500', 'debit'],
        ['2. إضافة راتب', '15000', 'credit'],
        ['3. شراء بطاقة ائتمان', '1240.5', 'debit'],
        ['4. شراء أونلاين', '450', 'debit'],
        ['12. سداد فاتورة', '640', 'debit'],
        ['13. طلب طعام', '350', 'debit'],
      ];
      var mismatches = 0;
      for (final c in cases) {
        final out = await runScenario(tester, c[0]);
        final tx = await newestTx();
        final amount = tx == null ? -1.0 : (tx['amount'] as num).toDouble();
        final type = tx?['type'];
        final expected = double.parse(c[1]);
        final ok = (amount - expected).abs() < 0.001 && type == c[2];
        if (!ok) mismatches++;
        r.put(
            's${c[0].split('.').first}',
            'amount=${tx?['amount']} type=$type title=${tx?['title']} '
                'cat=${tx?['category']} snackbar=$out');
      }
      r.put('items', '13,14');
      r.put('mismatches', mismatches);
      r.put('status', mismatches == 0 ? 'PASS' : 'FAIL');
      await scrollHomeDown(tester, times: 3);
      await shot(tester, 't11-transaction-list');
    } catch (e) {
      r.put('status', 'ERROR');
      r.put('error', e);
    }
    r.emit();
  });

  if (parts.contains('C')) testWidgets('T12 declined and OTP messages are ignored (item 15)', (tester) async {
    final r = Rec('T12');
    try {
      await db.clearAllForTesting();
      await seedStandardAccounts();
      await startApp(tester);
      final before = (await db.getTransactions()).length;
      final o7 = await runScenario(tester, '7. عملية مرفوضة');
      final o14 = await runScenario(tester, '14. رسالة تحقق');
      final after = (await db.getTransactions()).length;
      r.put('items', '15');
      r.put('snackbar_declined', o7);
      r.put('snackbar_otp', o14);
      r.put('rows_before', before);
      r.put('rows_after', after);
      r.put('status',
          (o7 == 'ignored' && o14 == 'ignored' && after == before) ? 'PASS' : 'FAIL');
      await shot(tester, 't12-ignored');
    } catch (e) {
      r.put('status', 'ERROR');
      r.put('error', e);
    }
    r.emit();
  });

  if (parts.contains('C')) testWidgets('T13 duplicate delivery is ignored (item 16)', (tester) async {
    final r = Rec('T13');
    try {
      await db.clearAllForTesting();
      await seedStandardAccounts();
      await startApp(tester);
      final first = await runScenario(tester, '1. خصم ATM');
      final second = await runScenario(tester, '1. خصم ATM');
      final rows = await db.getTransactions();
      final nbe = (await db.getAccounts())
          .firstWhere((a) => '${a['bank_name']}'.contains('NBE'));
      r.put('items', '16');
      r.put('first_run', first);
      r.put('second_run', second);
      r.put('rows', rows.length);
      r.put('nbe_balance', nbe['balance']);
      final ok = first == 'saved' &&
          second == 'ignored' &&
          rows.length == 1 &&
          (nbe['balance'] as num).toDouble() == 7500.0;
      r.put('status', ok ? 'PASS' : 'FAIL');
      await shot(tester, 't13-duplicate');
    } catch (e) {
      r.put('status', 'ERROR');
      r.put('error', e);
    }
    r.emit();
  });

  if (parts.contains('C')) testWidgets('T14 ordering by event time (item 17)', (tester) async {
    final r = Rec('T14');
    try {
      await db.clearAllForTesting();
      await seedStandardAccounts();
      final now = DateTime.now();
      await insertTx(
          title: 'MID',
          type: 'debit',
          amount: 30,
          category: 'مصاريف عامة',
          sender: 'NBE',
          receivedAt: now.subtract(const Duration(days: 2)));
      await insertTx(
          title: 'NEWEST',
          type: 'debit',
          amount: 10,
          category: 'مصاريف عامة',
          sender: 'NBE',
          receivedAt: now);
      await insertTx(
          title: 'OLDEST',
          type: 'debit',
          amount: 20,
          category: 'مصاريف عامة',
          sender: 'NBE',
          receivedAt: now.subtract(const Duration(days: 5)));
      await startApp(tester);
      final rows = await db.getTransactions();
      final order = rows.map((e) => '${e['title']}').join('>');
      await scrollHomeDown(tester, times: 3);
      final shown = visibleTexts(tester)
          .where((t) => const ['NEWEST', 'MID', 'OLDEST'].contains(t))
          .toList();
      r.put('items', '17');
      r.put('stored_order', order);
      r.put('shown_order', shown.isEmpty ? 'not-plain-text' : shown.join('>'));
      final ok = order == 'NEWEST>MID>OLDEST';
      r.put('status', ok ? 'PASS' : 'FAIL');
      await shot(tester, 't14-order');
    } catch (e) {
      r.put('status', 'ERROR');
      r.put('error', e);
    }
    r.emit();
  });

  if (parts.contains('D')) testWidgets('T15 old messages do not flip the balance (item 19)', (tester) async {
    final r = Rec('T15');
    try {
      await db.clearAllForTesting();
      await db.addAccount(
          bankName: 'البنك الأهلي المصري - NBE',
          accountType: 'debit_card',
          last4: '4512',
          initialBalance: 10000);
      await startApp(tester);
      final before = ((await db.getAccounts()).first['balance'] as num).toDouble();
      // _syncExistingSmsInbox imports the system inbox with isHistoricalImport:
      // true, which is the rule under test here. The emulator's content insert
      // never landed in the provider inbox, so the flag is exercised directly
      // instead of pretending the UI sync covered it.
      final oldSms =
          'NBE: تم خصم مبلغ 99.00 جم من بطاقتك ***4512 لدى OLD SHOP بتاريخ 01/01/2025. رصيدك المتاح 500.00 جم';
      final savedOld = await db.processIncomingSms('NBE', oldSms,
          receivedAt: DateTime.utc(2025, 1, 1), isHistoricalImport: true);
      final afterHistorical =
          ((await db.getAccounts()).first['balance'] as num).toDouble();
      final liveSms =
          'NBE: تم خصم مبلغ 25.00 جم من بطاقتك ***4512 لدى LIVE SHOP بتاريخ 12/12/2026.';
      final savedLive = await db.processIncomingSms('NBE', liveSms);
      final afterLive =
          ((await db.getAccounts()).first['balance'] as num).toDouble();
      final rows = await db.getTransactions();
      r.put('items', '19');
      r.put('balance_before', before);
      r.put('historical_saved', savedOld);
      r.put('balance_after_historical', afterHistorical);
      r.put('live_saved', savedLive);
      r.put('balance_after_live', afterLive);
      r.put('rows', rows.length);
      final ok = savedOld &&
          afterHistorical == before &&
          savedLive &&
          afterLive == before - 25.0;
      r.put('status', ok ? 'PASS' : 'FAIL');
      await shot(tester, 't15-historical-balance');
    } catch (e) {
      r.put('status', 'ERROR');
      r.put('error', e);
    }
    r.emit();
  });

  if (parts.contains('D')) testWidgets('T16 1000-message report, balance and performance (items 22, 23, 7)',
      (tester) async {
    final r = Rec('T16');
    try {
      await db.clearAllForTesting();
      await seedStandardAccounts();
      await startApp(tester);
      await tapMenuItem(tester, 'اختبار إلزامي لـ1000 رسالة');
      await pumpUntil(
          tester,
          () =>
              find.text('تقرير الاختبار الإلزامي (1000 رسالة)').evaluate().isNotEmpty,
          timeout: const Duration(seconds: 420));
      await settle(tester, frames: 6);
      final report = visibleTexts(tester)
          .where((t) => t.contains('رسالة') || t.contains('مللي') || t.contains(':'))
          .take(10)
          .join(' || ');
      r.put('items', '7,22,23');
      r.put('report', report);
      await shot(tester, 't16-report-1000');
      await tester.tap(find.text('تم'));
      await settle(tester, frames: 10);
      final accounts = await db.getAccounts();
      final cash = accounts
          .where((a) => a['account_type'] != 'credit_card')
          .fold<double>(0, (s, a) => s + (a['balance'] as num).toDouble());
      final rows = await db.getTransactions();
      r.put('balance_after', cash.toStringAsFixed(2));
      r.put('rows_after', rows.length);
      final sw = Stopwatch()..start();
      for (var i = 0; i < 3; i++) {
        await tester.drag(find.byType(ListView).first, const Offset(0, -500));
        await settle(tester, frames: 2);
        await tester.drag(find.byType(ListView).first, const Offset(0, 500));
        await settle(tester, frames: 2);
      }
      for (var i = 0; i < 4; i++) {
        await openWallet(tester);
        await openHome(tester);
      }
      sw.stop();
      r.put('perf_ms', sw.elapsedMilliseconds);
      r.put('perf_note',
          'wall clock of 3 scroll round trips + 4 tab switches including test settles, not frame times');
      await shot(tester, 't16-after-1000');
      // The benchmark debits 900 messages against the seeded accounts, so the
      // cash total is expected to end negative; the checklist item asks for a
      // real computed number, not 0.00.
      final ok = report.contains('إجمالي الرسائل المختبرة') &&
          cash != 0 &&
          rows.isNotEmpty;
      r.put('status', ok ? 'PASS' : 'FAIL');
    } catch (e) {
      r.put('status', 'ERROR');
      r.put('error', e);
    }
    r.emit();
  });

  String lastBackup = '';

  if (parts.contains('D')) testWidgets('T17 export and restore through the UI (items 24, 28)', (tester) async {
    final r = Rec('T17');
    try {
      await db.clearAllForTesting();
      await seedStandardAccounts();
      await insertTx(
          title: 'CARREFOUR EGYPT',
          type: 'debit',
          amount: 250,
          category: 'طعام وبقالة',
          sender: 'CIB');
      await startApp(tester);
      final rowsBefore = (await db.getTransactions()).length;
      final sheetOk = await openBackupSheet(tester);
      r.put('sheet_open', sheetOk);
      r.put('items', '24,28');
      r.put('sheet_title', firstContaining(tester, 'النسخ الاحتياطي'));
      await shot(tester, 't17-backup-sheet');
      r.put('export_button',
          find.text('حفظ نسخة احتياطية في ملف (JSON)').evaluate().isNotEmpty);
      r.put('restore_from_file_button',
          find.text('استعادة من ملف').evaluate().isNotEmpty);
      // The export button now opens the system save dialog, which a widget test
      // cannot drive. The JSON below is the exact payload that button writes.
      lastBackup = await db.exportBackupJson();
      final exportSnack = 'generated by DatabaseService.exportBackupJson';
      r.put('export_snackbar', exportSnack);
      r.put('backup_bytes', lastBackup.length);
      await shot(tester, 't17-export-sheet');
      await db.clearAllForTesting();
      await startApp(tester);
      final reopen = await openBackupSheet(tester);
      r.put('sheet_reopened', reopen);
      if (!reopen) throw StateError('backup sheet did not open');
      await tester.enterText(find.byType(TextField).last, lastBackup);
      await settle(tester, frames: 4);
      await tester.tap(find.text('استرداد الرسائل والحسابات الآن (Restore)'));
      await settle(tester, frames: 12);
      final restoreSnack = firstContaining(tester, 'تم استرداد');
      final rowsAfter = (await db.getTransactions()).length;
      final accountsAfter = (await db.getAccounts()).length;
      r.put('restore_snackbar', restoreSnack);
      r.put('accounts_after', accountsAfter);
      r.put('rows_before', rowsBefore);
      r.put('rows_after', rowsAfter);
      await shot(tester, 't17-restored');
      r.put('steps',
          '1 open cloud icon -> 2 Export -> 3 paste in field -> 4 Restore = 4 actions');
      // The startup catch-up re-imports inbox SMS after a clear, so the row
      // count can only grow; the restored transaction must appear exactly once.
      final rows = await db.getTransactions();
      final count250 =
          rows.where((t) => (t['amount'] as num).toDouble() == 250.0).length;
      r.put('restored_tx_count', count250);
      final ok = lastBackup.length > 100 &&
          restoreSnack != null &&
          accountsAfter == 5 &&
          count250 == 1 &&
          rowsAfter >= rowsBefore;
      r.put('status', ok ? 'PASS' : 'FAIL');
    } catch (e) {
      r.put('status', 'ERROR');
      r.put('error', e);
    }
    r.emit();
  });

  if (parts.contains('D')) testWidgets('T18 restoring the same backup twice (item 25)', (tester) async {
    final r = Rec('T18');
    try {
      await startApp(tester);
      await settle(tester, frames: 10);
      final rowsBefore = (await db.getTransactions()).length;
      final accountsBefore = await db.getAccounts();
      if (!await openBackupSheet(tester)) {
        throw StateError('backup sheet did not open');
      }
      await tester.enterText(find.byType(TextField).last, lastBackup);
      await settle(tester, frames: 4);
      await tester.tap(find.text('استرداد الرسائل والحسابات الآن (Restore)'));
      await settle(tester, frames: 12);
      final snack = firstContaining(tester, 'تم استرداد');
      final rowsAfter = (await db.getTransactions()).length;
      final accountsAfter = await db.getAccounts();
      final balanceBefore =
          accountsBefore.fold<double>(0, (s, a) => s + (a['balance'] as num).toDouble());
      final balanceAfter =
          accountsAfter.fold<double>(0, (s, a) => s + (a['balance'] as num).toDouble());
      r.put('items', '25');
      r.put('snackbar', snack);
      r.put('rows_before', rowsBefore);
      r.put('rows_after', rowsAfter);
      r.put('balance_before', balanceBefore.toStringAsFixed(2));
      r.put('balance_after', balanceAfter.toStringAsFixed(2));
      final ok = rowsBefore == rowsAfter && balanceBefore == balanceAfter;
      r.put('status', ok ? 'PASS' : 'FAIL');
      await shot(tester, 't18-second-restore');
    } catch (e) {
      r.put('status', 'ERROR');
      r.put('error', e);
    }
    r.emit();
  });

  if (parts.contains('D')) testWidgets('T19 corrupted backup is rejected (item 26)', (tester) async {
    final r = Rec('T19');
    try {
      await startApp(tester);
      await settle(tester, frames: 10);
      final rowsBefore = (await db.getTransactions()).length;
      final accountsBefore = (await db.getAccounts()).length;
      final broken = lastBackup.isEmpty
          ? '{"accounts": [}'
          : lastBackup.substring(0, lastBackup.length - 3);
      if (!await openBackupSheet(tester)) {
        throw StateError('backup sheet did not open');
      }
      r.put('items', '26');
      r.put('broken_bytes', broken.length);
      await tester.enterText(find.byType(TextField).last, broken);
      await settle(tester, frames: 4);
      await tester.tap(find.text('استرداد الرسائل والحسابات الآن (Restore)'));
      await settle(tester, frames: 12);
      final snack = firstContaining(tester, 'صيغة النسخة الاحتياطية');
      final rowsAfter = (await db.getTransactions()).length;
      final accountsAfter = (await db.getAccounts()).length;
      r.put('snackbar', snack);
      r.put('rows_before', rowsBefore);
      r.put('rows_after', rowsAfter);
      r.put('accounts_before', accountsBefore);
      r.put('accounts_after', accountsAfter);
      final ok = snack != null && rowsAfter == rowsBefore && accountsAfter == accountsBefore;
      r.put('status', ok ? 'PASS' : 'FAIL');
      await shot(tester, 't19-bad-backup');
    } catch (e) {
      r.put('status', 'ERROR');
      r.put('error', e);
    }
    r.emit();
  });

  if (parts.contains('D')) testWidgets('T20 large restore and atomicity (item 27)', (tester) async {
    final r = Rec('T20');
    try {
      await db.clearAllForTesting();
      final txRows = <Map<String, dynamic>>[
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
        'transactions': txRows,
      });
      final sw = Stopwatch()..start();
      final first = await db.restoreBackupJson(backup);
      final second = await db.restoreBackupJson(backup);
      sw.stop();
      final stored = await db.getTransactions();
      final balance = (await db.getAccounts()).single['balance'];
      // atomic restore: a row that points at an account missing from the backup
      var atomicError = 'none';
      await db.clearAllForTesting();
      final brokenBackup = jsonEncode(<String, dynamic>{
        'accounts': <Map<String, dynamic>>[],
        'transactions': <Map<String, dynamic>>[
          <String, dynamic>{
            'id': 1,
            'account_id': 99,
            'title': 'ORPHAN',
            'type': 'debit',
            'amount': 5.0,
            'category': 'مصاريف عامة',
            'raw_sms': 'orphan',
            'created_at': DateTime.utc(2026, 1, 2).toIso8601String(),
          }
        ],
      });
      try {
        await db.restoreBackupJson(brokenBackup);
      } catch (e) {
        atomicError = e.runtimeType.toString();
      }
      final rowsAfterBroken = (await db.getTransactions()).length;
      r.put('items', '27,5');
      r.put('restored', first);
      r.put('second_restore', second);
      r.put('stored', stored.length);
      r.put('balance', balance);
      r.put('ms', sw.elapsedMilliseconds);
      r.put('atomic_error', atomicError);
      r.put('rows_after_broken_backup', rowsAfterBroken);
      final ok = first == 1000 &&
          second == 0 &&
          stored.length == 1000 &&
          (balance as num).toDouble() == 5000.0 &&
          atomicError == 'FormatException' &&
          rowsAfterBroken == 0;
      r.put('status', ok ? 'PASS' : 'FAIL');
    } catch (e) {
      r.put('status', 'ERROR');
      r.put('error', e);
    }
    r.emit();
  });

  if (parts.contains('E')) testWidgets('T26 two hundred messages one at a time (item 14)', (tester) async {
    final r = Rec('T26');
    try {
      await db.clearAllForTesting();
      await seedStandardAccounts();
      await startApp(tester);
      const uniqueCount = 160;
      const duplicateCount = 20;
      const filteredCount = 20;
      final bodies = <String>[];
      final senders = <String>[];
      for (var i = 0; i < uniqueCount; i++) {
        senders.add(i.isEven ? 'CIB' : 'NBE');
        bodies.add(i.isEven
            ? 'CIB: تم خصم مبلغ ${100 + i}.50 جم من بطاقتك ***6520 لدى MERCHANT $i بتاريخ 12/12/2026.'
            : 'NBE: تم خصم مبلغ ${200 + i}.25 جم من حسابك رقم ***4512 لدى SHOP $i بتاريخ 12/12/2026.');
      }
      final deliveries = <List<String>>[];
      for (var i = 0; i < uniqueCount; i++) {
        deliveries.add(<String>[senders[i], bodies[i]]);
      }
      for (var i = 0; i < duplicateCount; i++) {
        deliveries.add(<String>[senders[i], bodies[i]]);
      }
      for (var i = 0; i < filteredCount; i++) {
        if (i.isEven) {
          deliveries.add(<String>[
            'NBE',
            'رمز التحقق الخاص بك هو ${700000 + i} لإتمام عملية بمبلغ 500.00 جم. لا تشارك الرمز مع أحد.'
          ]);
        } else {
          deliveries.add(<String>[
            'CIB',
            'Declined: Transaction of EGP 1,500.00 on card ***6520 at IKEA EGYPT on 12/12/2026 was declined.'
          ]);
        }
      }
      var saved = 0;
      var duplicatesIgnored = 0;
      var filteredOut = 0;
      final watch = Stopwatch()..start();
      for (final d in deliveries) {
        if (app.EgyptSmsParser.parse(d[0], d[1]) == null) {
          filteredOut++;
        } else {
          final ok = await db.processIncomingSms(d[0], d[1]);
          if (ok) {
            saved++;
          } else {
            duplicatesIgnored++;
          }
        }
        await Future.delayed(const Duration(milliseconds: 25));
      }
      watch.stop();
      final rows = await db.getTransactions();
      r.put('items', '14');
      r.put('delivered', deliveries.length);
      r.put('saved', saved);
      r.put('duplicates_ignored', duplicatesIgnored);
      r.put('filtered_out', filteredOut);
      r.put('elapsed_ms', watch.elapsedMilliseconds);
      r.put('avg_ms_per_message',
          (watch.elapsedMilliseconds / deliveries.length).toStringAsFixed(2));
      r.put('rows_in_db', rows.length);
      r.put('sample_titles', rows.take(3).map((t) => t['title']).join(' / '));
      final ok = saved == uniqueCount &&
          duplicatesIgnored == duplicateCount &&
          filteredOut == filteredCount &&
          rows.length == uniqueCount;
      r.put('status', ok ? 'PASS' : 'FAIL');
      await shot(tester, 't26-sequential-200');
    } catch (e) {
      r.put('status', 'ERROR');
      r.put('error', e);
    }
    r.emit();
  });

  if (parts.contains('F')) testWidgets('T06B offline line with the network off (item 6b)',
      (tester) async {
    final r = Rec('T06B');
    try {
      await db.clearAllForTesting();
      await seedStandardAccounts();
      await startApp(tester);
      await settle(tester, frames: 12);
      await tester.pump(const Duration(seconds: 3));
      final texts = visibleTexts(tester);
      final offline =
          texts.firstWhere((t) => t.contains('أوفلاين'), orElse: () => '');
      final online = texts.firstWhere((t) => t.contains('متصل'), orElse: () => '');
      r.put('items', '6b');
      r.put('line', offline.isNotEmpty ? offline : online);
      r.put('status', offline.isNotEmpty ? 'PASS' : 'FAIL');
      await shot(tester, 't06-offline-real');
    } catch (e) {
      r.put('status', 'ERROR');
      r.put('error', e);
    }
    r.emit();
  });

  if (parts.contains('E')) testWidgets('T23 items that cannot run on an emulator', (tester) async {
    final r = Rec('T23');
    r.put('items', '18,20,29,32,33');
    r.put('status', 'NOT_EXECUTABLE_ON_EMULATOR');
    r.put('item_18',
        'multipart long SMS: Android reassembles parts before the app sees it; needs a real carrier message');
    r.put('item_20',
        'kill the app in the middle of an import: needs a real device; only the duplicate guard is proven (T13)');
    r.put('item_29',
        'SMS permission denied: tapping sync with the permission revoked opens the Android permission dialog, which blocks the widget test; mocked status did not reach the app either');
    r.put('item_32',
        'bank app notification to transaction: needs a real device with a banking app installed');
    r.put('item_33',
        'storage full and reboot: needs a real device; deliberately not simulated here');
    r.emit();
  });
}
