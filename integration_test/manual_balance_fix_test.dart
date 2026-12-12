// The balance fix, tried on the running app through its own screens.
//
// Five scenarios, each photographed before and after:
//   1  a bank message whose account number is printed masked (101XX58XXX01):
//      does the row land, and does the balance move?
//   2  a message that matches no account: link it by hand from the details
//      sheet, then unlink it, watching the balance both ways.
//   3  edit an account balance typing Arabic-Indic digits with the Arabic
//      thousands separator: ١٢٬٣٤٥.
//   4  the same message three times, with two app restarts in between: one
//      transaction, one balance movement.
//   5  four banks' formats in one batch: each row on its own account, the ones
//      with no match left unlinked, and the total equal to the sum.
//
// Messages are real: the CI script injects them with `adb emu sms send` while
// the app is running, so the app's own receiver, durable queue and importer do
// the work. Each scenario prints one RESULT_<id> line so the run can be judged
// from the CI log even when a step throws.
import 'package:flutter/material.dart';
import 'package:flutter_sms_inbox/flutter_sms_inbox.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:smart_bank_tracker_egypt/main.dart' as app;

late IntegrationTestWidgetsFlutterBinding binding;
bool _surfaceConverted = false;
final db = app.DatabaseService.instance;
const String kScenario = String.fromEnvironment('SCENARIO', defaultValue: 's2');

const String kEdbMsg =
    'بنك الإمارات دبي الوطني: تم خصم مبلغ 10,000.00 جنيه من حسابك 101XX58XXX01 بتحويل صادر بتاريخ 12/12/2026.';
const String kCibMsg =
    'CIB: تم خصم مبلغ 1,000.00 EGP من بطاقتك المنتهية بـ 6520 لدى CARREFOUR بتاريخ 12/12/2026.';
const String kBmMsg =
    'BM: تم خصم مبلغ 640.00 جنيه مصري من حسابك 1234XXXXXXX3091 سداد فاتورة كهرباء بتاريخ 12/12/2026.';
const String kIpaMsg =
    'InstaPay: You have received an Instant Transfer of EGP 3,000.00 from sara.m@instapay to your account ***4512 on 12/12/2026.';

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
    {Duration timeout = const Duration(seconds: 90)}) async {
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
  _surfaceConverted = false;
  app.main();
  await settle(tester);
  await pumpUntil(
    tester,
    () =>
        find.byTooltip('القائمة').evaluate().isNotEmpty ||
        find.text('الرئيسية').evaluate().isNotEmpty,
    timeout: const Duration(seconds: 120),
  );
  await settle(tester, frames: 10);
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

Future<String> balances() async {
  final rows = await db.getAccounts();
  return rows
      .map((a) => '${a['bank_name']}|${a['last4']}|${a['balance']}')
      .join(' ; ');
}

Future<double> firstBalance() async {
  final rows = await db.getAccounts();
  return (rows.first['balance'] as num).toDouble();
}

/// How many messages in the system inbox carry this exact body.
Future<int> inboxCopies(String body) async {
  try {
    final List<SmsMessage> msgs = await SmsQuery().querySms(
      kinds: const <SmsQueryKind>[SmsQueryKind.inbox],
      count: 80,
    );
    return msgs.where((m) => (m.body ?? '').trim() == body.trim()).length;
  } catch (e) {
    print('INBOX_QUERY_FAILED: $e');
    return -1;
  }
}

Future<int> inboxTotal() async {
  try {
    final List<SmsMessage> msgs = await SmsQuery().querySms(
      kinds: const <SmsQueryKind>[SmsQueryKind.inbox],
      count: 80,
    );
    return msgs.length;
  } catch (e) {
    return -1;
  }
}

/// Waits until the system inbox holds [want] copies of [body].
Future<int> waitCopies(WidgetTester tester, String body, int want,
    {int seconds = 150}) async {
  final end = DateTime.now().add(Duration(seconds: seconds));
  var seen = -1;
  while (DateTime.now().isBefore(end)) {
    seen = await inboxCopies(body);
    if (seen >= want) return seen;
    await tester.pump(const Duration(milliseconds: 700));
  }
  return seen;
}

/// Waits until the app's database holds at least [want] transactions.
Future<bool> waitRows(WidgetTester tester, int want,
    {int seconds = 150}) async {
  final end = DateTime.now().add(Duration(seconds: seconds));
  while (DateTime.now().isBefore(end)) {
    if ((await db.getTransactions()).length >= want) return true;
    await tester.pump(const Duration(milliseconds: 700));
  }
  return false;
}

Future<void> scrollHomeDown(WidgetTester tester, {int times = 3}) async {
  for (var i = 0; i < times; i++) {
    await tester.drag(find.byType(ListView).first, const Offset(0, -420));
    await settle(tester, frames: 3);
  }
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  binding = IntegrationTestWidgetsFlutterBinding.instance;

  // ---------- 1: the masked account number ----------
  if (kScenario == 's1') {
    testWidgets('masked account number 101XX58XXX01', (tester) async {
      final r = Rec('S1');
      try {
        await db.clearAllForTesting();
        // The masked number carries only seven digits - 101, 58, 01 - and the
        // app keeps the last four, so 5801 is what the account holds.
        await db.addAccount(
            bankName: 'بنك الإمارات دبي الوطني - EDB',
            accountType: 'bank_account',
            last4: '5801',
            initialBalance: 50000.00);
        await startApp(tester);
        await settle(tester, frames: 12);
        r.put('accounts_before', await balances());
        r.put('home_before', firstContaining(tester, '50,000'));
        await shot(tester, 's1-before');

        // The CI script injects the bank message into the system inbox.
        final copies = await waitCopies(tester, kEdbMsg, 1);
        r.put('inbox_copies', copies);
        final landed = await waitRows(tester, 1);
        r.put('row_landed', landed);
        await settle(tester, frames: 10);

        final rows = await db.getTransactions();
        r.put('rows', rows.length);
        r.put('rows_detail',
            rows.map((t) => '${t['amount']}@${t['account_id']}').join(' , '));
        final masked =
            rows.where((t) => (t['amount'] as num) == 10000.0).toList();
        r.put('masked_rows', masked.length);
        if (masked.isNotEmpty) {
          final t = masked.first;
          r.put('row',
              'title=${t['title']} | amount=${t['amount']} | type=${t['type']} | account_id=${t['account_id']}');
        }
        r.put('accounts_after', await balances());
        r.put('home_after',
            firstContaining(tester, '50,000') ?? firstContaining(tester, '40,000'));
        await scrollHomeDown(tester, times: 3);
        r.put('row_on_screen', firstContaining(tester, '10,000'));
        await shot(tester, 's1-after');

        final acc = await db.getAccounts();
        final moved = acc.isNotEmpty && (acc.first['balance'] as num) != 50000;
        r.put('balance_moved', moved);
        r.put('status',
            masked.isEmpty ? 'NO_ROW' : (moved ? 'PASS' : 'ROW_ONLY_BALANCE_STILL'));
      } catch (e) {
        r.put('status', 'ERROR');
        r.put('error', e);
        await shot(tester, 's1-error');
      }
      r.emit();
    });
  }

  // ---------- 2: link by hand, then unlink ----------
  if (kScenario == 's2') {
    testWidgets('link a message to an account by hand, then unlink it',
        (tester) async {
      final r = Rec('S2');
      try {
        await db.clearAllForTesting();
        await db.addAccount(
            bankName: 'البنك التجاري الدولي - CIB',
            accountType: 'bank_account',
            last4: '6520',
            initialBalance: 50000.00);
        await startApp(tester);
        await settle(tester, frames: 10);
        // A message the parser cannot attach: no card or account suffix.
        await db.processIncomingSms('CIB',
            'تم خصم مبلغ 300.00 جم مقابل عملية شراء بتاريخ 10/12/2026. رصيدك المتاح 49,700.00 جم.');
        await settle(tester, frames: 12);
        final before = await db.getTransactions();
        r.put('rows_before', before.length);
        r.put('row_account_before',
            before.isEmpty ? 'none' : before.first['account_id']);
        r.put('balance_before', await firstBalance());
        r.put('screen_before', firstContaining(tester, '50,000'));
        await shot(tester, 's2-before');

        // The row sits below the fold; scroll to it before tapping.
        final title = before.isEmpty ? '' : '${before.first['title']}';
        r.put('row_title', title);
        await scrollHomeDown(tester, times: 4);
        var found = find.text(title).evaluate().isNotEmpty;
        if (!found) {
          await scrollHomeDown(tester, times: 3);
          found = find.text(title).evaluate().isNotEmpty;
        }
        r.put('row_visible', found);
        await shot(tester, 's2-row');
        await tester.tap(find.text(title).first);
        await settle(tester, frames: 14);
        r.put('sheet_open', find.text('تفاصيل المعاملة').evaluate().isNotEmpty);
        await shot(tester, 's2-sheet');

        final accId = (await db.getAccounts()).first['id'] as int;
        await tester.tap(find.byKey(const Key('tx-account-row')));
        await settle(tester, frames: 12);
        r.put('picker_open', find.text('اربط المعاملة بحساب').evaluate().isNotEmpty);
        await shot(tester, 's2-picker');

        await tester.tap(find.byKey(Key('tx-account-$accId')));
        await settle(tester, frames: 16);
        final linked = await db.getTransactions();
        r.put('row_account_linked',
            linked.isEmpty ? 'none' : linked.first['account_id']);
        r.put('balance_linked', await firstBalance());
        await shot(tester, 's2-linked');

        // Close the sheet so the home page shows the moved balance.
        await tester.tapAt(const Offset(20, 60));
        await settle(tester, frames: 12);
        r.put('sheet_closed', find.text('تفاصيل المعاملة').evaluate().isEmpty);
        r.put('screen_linked', firstContaining(tester, '49,700'));
        await shot(tester, 's2-home-linked');

        // Unlink: open the row again and pick «من غير حساب».
        var visible = find.text(title).evaluate().isNotEmpty;
        if (!visible) {
          await scrollHomeDown(tester, times: 4);
        }
        await tester.tap(find.text(title).first);
        await settle(tester, frames: 14);
        await tester.tap(find.byKey(const Key('tx-account-row')));
        await settle(tester, frames: 12);
        await tester.tap(find.byKey(const Key('tx-account-none')));
        await settle(tester, frames: 16);
        final unlinked = await db.getTransactions();
        r.put('row_account_unlinked',
            unlinked.isEmpty ? 'none' : unlinked.first['account_id']);
        r.put('balance_unlinked', await firstBalance());
        await tester.tapAt(const Offset(20, 60));
        await settle(tester, frames: 12);
        r.put('screen_unlinked', firstContaining(tester, '50,000'));
        await shot(tester, 's2-unlinked');

        final ok = (await firstBalance()) == 50000.0;
        r.put('status', ok ? 'PASS' : 'FAIL');
      } catch (e) {
        r.put('status', 'ERROR');
        r.put('error', e);
        await shot(tester, 's2-error');
      }
      r.emit();
    });
  }

  // ---------- 3: the balance field with Arabic-Indic digits ----------
  if (kScenario == 's3') {
    testWidgets('edit the balance with Arabic-Indic digits and a separator',
        (tester) async {
      final r = Rec('S3');
      try {
        await db.clearAllForTesting();
        await db.addAccount(
            bankName: 'البنك التجاري الدولي - CIB',
            accountType: 'bank_account',
            last4: '6520',
            initialBalance: 1000.00);
        await startApp(tester);
        await settle(tester, frames: 10);
        r.put('balance_before', await firstBalance());
        await shot(tester, 's3-before');

        await tester.tap(find.byTooltip('تعديل الحساب').first);
        await settle(tester, frames: 12);
        r.put('dialog_open', find.text('تعديل الحساب').evaluate().isNotEmpty);
        await shot(tester, 's3-dialog');

        final fields = find.byType(TextField);
        r.put('fields', fields.evaluate().length);
        await tester.enterText(fields.at(1), '١٢٬٣٤٥');
        await settle(tester, frames: 6);
        r.put('typed', '١٢٬٣٤٥');
        await shot(tester, 's3-typed');

        await tester.tap(find.text('حفظ').last);
        await settle(tester, frames: 16);
        final stored = await firstBalance();
        r.put('balance_after', stored);
        r.put('snackbar', firstContaining(tester, 'اتحدث الحساب') ??
            firstContaining(tester, 'الرصيد لازم يكون رقم'));
        r.put('screen_after', firstContaining(tester, '12,345'));
        await shot(tester, 's3-after');
        r.put('status', stored == 12345.0 ? 'PASS' : 'FAIL');
      } catch (e) {
        r.put('status', 'ERROR');
        r.put('error', e);
        await shot(tester, 's3-error');
      }
      r.emit();
    });
  }

  // ---------- 4: the same message three times, two restarts ----------
  if (kScenario == 's4') {
    testWidgets('the same message three times across two restarts',
        (tester) async {
      final r = Rec('S4');
      try {
        await db.clearAllForTesting();
        await db.addAccount(
            bankName: 'البنك التجاري الدولي - CIB',
            accountType: 'bank_account',
            last4: '6520',
            initialBalance: 50000.00);
        await startApp(tester);
        await settle(tester, frames: 12);
        r.put('balance_before', await firstBalance());
        await shot(tester, 's4-before');

        // Copy 1 and 2 arrive while the app runs: the receiver stores both.
        r.put('inbox_two', await waitCopies(tester, kCibMsg, 2));
        await waitRows(tester, 1);
        await settle(tester, frames: 16);
        var rows = await db.getTransactions();
        r.put('rows_after_two', rows.length);
        r.put('balance_after_two', await firstBalance());
        r.put('rows_detail',
            rows.map((t) => '${t['amount']}@${t['account_id']}').join(' , '));
        await shot(tester, 's4-after-twice');

        // Restart 1: the catch-up rescans the inbox and must not double it.
        await startApp(tester);
        await settle(tester, frames: 20);
        rows = await db.getTransactions();
        r.put('rows_after_restart1', rows.length);
        r.put('balance_after_restart1', await firstBalance());
        await shot(tester, 's4-after-restart1');

        // Copy 3 arrives, then restart 2.
        r.put('inbox_three', await waitCopies(tester, kCibMsg, 3));
        await startApp(tester);
        await settle(tester, frames: 20);
        rows = await db.getTransactions();
        r.put('rows_after_restart2', rows.length);
        r.put('balance_after_restart2', await firstBalance());
        r.put('home_after', firstContaining(tester, '49,000'));
        await scrollHomeDown(tester, times: 3);
        await shot(tester, 's4-after-restart2');

        final ok = rows.length == 1 && (await firstBalance()) == 49000.0;
        r.put('status', ok ? 'PASS' : 'FAIL');
      } catch (e) {
        r.put('status', 'ERROR');
        r.put('error', e);
        await shot(tester, 's4-error');
      }
      r.emit();
    });
  }

  // ---------- 5: four banks' formats in one batch ----------
  if (kScenario == 's5') {
    testWidgets('four messages from four banks, one open', (tester) async {
      final r = Rec('S5');
      try {
        await db.clearAllForTesting();
        await db.addAccount(
            bankName: 'بنك الإمارات دبي الوطني - EDB',
            accountType: 'bank_account',
            last4: '5801',
            initialBalance: 50000.00);
        await db.addAccount(
            bankName: 'بنك مصر - Banque Misr',
            accountType: 'bank_account',
            last4: '3091',
            initialBalance: 14200.00);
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
        await startApp(tester);
        await settle(tester, frames: 12);
        r.put('accounts_before', await balances());
        r.put('home_before', firstContaining(tester, '73,560') ??
            firstContaining(tester, '76,560'));
        await shot(tester, 's5-before');

        r.put('inbox_batch', await waitCopies(tester, kBmMsg, 1));
        final four = await waitRows(tester, 4, seconds: 180);
        r.put('four_rows', four);
        await settle(tester, frames: 20);

        final accounts = await db.getAccounts();
        final names = <int, String>{
          for (final a in accounts)
            a['id'] as int: '${a['bank_name']}|${a['last4']}'
        };
        final rows = await db.getTransactions();
        r.put('rows', rows.length);
        r.put('rows_detail',
            rows
                .map((t) =>
                    '${t['amount']}|${t['type']}|${names[t['account_id']] ?? 'UNLINKED'}|${t['title']}')
                .join(' ; '));
        r.put('accounts_after', await balances());
        var cash = 0.0;
        for (final a in accounts) {
          if (a['account_type'] != 'credit_card') {
            cash += (a['balance'] as num).toDouble();
          }
        }
        r.put('cash_sum', cash.toStringAsFixed(2));
        final shown = visibleTexts(tester)
            .where((t) => RegExp(r'^[\d,]+\.\d{2} ج\.م$').hasMatch(t))
            .toList();
        r.put('total_on_screen', shown.isEmpty ? 'none' : shown.first);
        r.put('screen_amounts', shown.take(6).join(' | '));
        await shot(tester, 's5-after');
        await scrollHomeDown(tester, times: 4);
        await shot(tester, 's5-after-rows');
        r.put('status', rows.length == 4 ? 'PASS_ROWS_4' : 'ROW_COUNT_${rows.length}');
      } catch (e) {
        r.put('status', 'ERROR');
        r.put('error', e);
        await shot(tester, 's5-error');
      }
      r.emit();
    });
  }
}
