// The balance fix, tried on the running app through its own screens.
//
// Three scenarios, each with a screenshot before and after:
//   seed/s1  a bank message whose account number is printed masked
//            (101XX58XXX01) - does the row land and does the balance move?
//   s2       a message that matches no account - link it by hand from the
//            details sheet, then unlink it, watching the balance both ways.
//   s3       edit an account balance typing Arabic-Indic digits with the
//            Arabic thousands separator: ١٢٬٣٤٥.
//
// One RESULT_<id> line per scenario so the run can be judged from the CI log
// even when a step throws.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:smart_bank_tracker_egypt/main.dart' as app;

late IntegrationTestWidgetsFlutterBinding binding;
bool _surfaceConverted = false;
final db = app.DatabaseService.instance;
const String kScenario = String.fromEnvironment('SCENARIO', defaultValue: 's2');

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

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  binding = IntegrationTestWidgetsFlutterBinding.instance;

  // ---------- seed: the account the masked message belongs to ----------
  if (kScenario == 'seed') {
    testWidgets('seed the account and photograph the home page', (tester) async {
      final r = Rec('S1_SEED');
      try {
        await db.clearAllForTesting();
        // The masked number 101XX58XXX01 carries only seven digits: 101, 58,
        // 01. The app stores the last four digits, so 5801 is what it holds.
        await db.addAccount(
            bankName: 'بنك الإمارات دبي الوطني - EDB',
            accountType: 'bank_account',
            last4: '5801',
            initialBalance: 50000.00);
        await startApp(tester);
        await settle(tester, frames: 12);
        r.put('accounts', await balances());
        r.put('home_total', firstContaining(tester, '50,000'));
        await shot(tester, 's1-before');
        r.put('status', 'SEEDED');
      } catch (e) {
        r.put('status', 'ERROR');
        r.put('error', e);
      }
      r.emit();
    });
  }

  // ---------- s1: the masked message arrives while the app is closed ----------
  if (kScenario == 's1') {
    testWidgets('masked account number: row and balance on a cold start',
        (tester) async {
      final r = Rec('S1');
      try {
        r.put('accounts_before', await balances());
        await startApp(tester);
        // The startup catch-up reads the system inbox; the message was
        // injected while the app was force-stopped.
        await settle(tester, frames: 24);
        final rows = await db.getTransactions();
        r.put('rows', rows.length);
        r.put('all_rows',
            rows.map((t) => '${t['amount']}@${t['account_id']}').join(' , '));
        // Identify the masked message's row by its amount, not by position:
        // the inbox can hold other messages from earlier steps.
        final masked = rows.where((t) => (t['amount'] as num) == 10000.0).toList();
        r.put('masked_rows', masked.length);
        if (masked.isNotEmpty) {
          final t = masked.first;
          r.put('row',
              'title=${t['title']} | amount=${t['amount']} | type=${t['type']} | account_id=${t['account_id']}');
        }
        r.put('accounts_after', await balances());
        r.put('home_total',
            firstContaining(tester, '50,000') ?? firstContaining(tester, '40,000'));
        r.put('row_on_screen',
            firstContaining(tester, '10,000') ?? firstContaining(tester, '10.000'));
        await shot(tester, 's1-after');
        final acc = await db.getAccounts();
        final moved = acc.isNotEmpty && (acc.first['balance'] as num) != 50000;
        r.put('balance_moved', moved);
        r.put('status',
            masked.isEmpty ? 'NO_ROW' : (moved ? 'PASS' : 'ROW_ONLY_BALANCE_STILL'));
      } catch (e) {
        r.put('status', 'ERROR');
        r.put('error', e);
      }
      r.emit();
    });
  }

  // ---------- s2: link by hand, then unlink ----------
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
        r.put('row_account_before', before.isEmpty ? 'none' : before.first['account_id']);
        r.put('balance_before', await firstBalance());
        r.put('screen_before', firstContaining(tester, '50,000'));
        await shot(tester, 's2-before');

        // Open the row's details sheet.
        await tester.tap(find.textContaining('300').first);
        await settle(tester, frames: 12);
        r.put('sheet_open', find.text('تفاصيل المعاملة').evaluate().isNotEmpty);
        await shot(tester, 's2-sheet');

        final accId = (await db.getAccounts()).first['id'] as int;
        await tester.tap(find.byKey(const Key('tx-account-row')));
        await settle(tester, frames: 10);
        r.put('picker_open', find.text('اربط المعاملة بحساب').evaluate().isNotEmpty);
        await shot(tester, 's2-picker');

        await tester.tap(find.byKey(Key('tx-account-$accId')));
        await settle(tester, frames: 14);
        final linked = await db.getTransactions();
        r.put('row_account_linked', linked.isEmpty ? 'none' : linked.first['account_id']);
        r.put('balance_linked', await firstBalance());
        await shot(tester, 's2-linked');

        // Close the sheet so the home page shows the moved balance.
        await tester.tapAt(const Offset(20, 60));
        await settle(tester, frames: 10);
        r.put('sheet_closed', find.text('تفاصيل المعاملة').evaluate().isEmpty);
        r.put('screen_linked', firstContaining(tester, '49,700'));
        await shot(tester, 's2-home-linked');

        // Unlink: open the row again and pick «من غير حساب».
        await tester.tap(find.textContaining('300').first);
        await settle(tester, frames: 12);
        await tester.tap(find.byKey(const Key('tx-account-row')));
        await settle(tester, frames: 10);
        await tester.tap(find.byKey(const Key('tx-account-none')));
        await settle(tester, frames: 14);
        final unlinked = await db.getTransactions();
        r.put('row_account_unlinked',
            unlinked.isEmpty ? 'none' : unlinked.first['account_id']);
        r.put('balance_unlinked', await firstBalance());
        await tester.tapAt(const Offset(20, 60));
        await settle(tester, frames: 10);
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

  // ---------- s3: the balance field with Arabic-Indic digits ----------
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
}
