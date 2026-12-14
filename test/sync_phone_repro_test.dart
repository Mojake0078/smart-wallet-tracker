// سيناريو المستخدم بالحرف: رسايل بتتحفظ الأول، وبعدين حساب (أو محفظة) بالرقم،
// وبعدين «مزامنة». الاختبار بيطبع الأعداد والأرصدة اللي بيرجّعها الكود نفسه،
// عشان الرد يبقى على أرقام مش على قراءة كود.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/account_sync.dart';
import 'package:smart_bank_tracker_egypt/last4.dart';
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

const String _cibName = 'البنك التجاري الدولي - CIB';

String _debit(int amount) =>
    'تم خصم مبلغ $amount.00 جم من بطاقتك ***6520 لدى CARREFOUR.';

const String _walletSms =
    'تم تحويل مبلغ 500.00 جنيه لرقم 01012345678 بنجاح، مصاريف الخدمة 1 جنيه. '
    'رصيدك الحالي في فودافون كاش هو 2,699.00 جنيه.';

int _linkedCount(List<Map<String, dynamic>> rows) =>
    rows.where((Map<String, dynamic> t) => t['account_id'] != null).length;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(isolateTestDatabases);
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  test('A1 رسايل قبل الحساب + حساب بنفس آخر 4: بيتربط وبيعدّل الرصيد', () async {
    final app.DatabaseService db = app.DatabaseService.instance;
    await db.clearAllForTesting();
    for (final int amount in <int>[250, 100, 40]) {
      await db.importSms('CIB', _debit(amount),
          receivedAt: DateTime(2026, 12, 10, 20, amount % 60));
    }
    await db.addAccount(
        bankName: _cibName,
        accountType: 'debit_card',
        last4: '6520',
        initialBalance: 5000);
    final int seeded = (await db.getTransactions()).length;
    final double before =
        ((await db.getAccounts()).single['balance'] as num).toDouble();
    final AccountSyncPreview plan = await db.previewAccountSync();
    final int linkedBefore = _linkedCount(await db.getTransactions());
    await db.applyAccountSync(plan, AccountSyncMode.linkAndAdjust);
    final double after =
        ((await db.getAccounts()).single['balance'] as num).toDouble();
    final int linkedAfter = _linkedCount(await db.getTransactions());
    // ignore: avoid_print
    print('A1 seeded=$seeded linkedBefore=$linkedBefore '
        'previewLinks=${plan.links.length} linkedAfter=$linkedAfter '
        'balance=$before->$after');
    expect(seeded, 3);
    expect(linkedBefore, 0);
    expect(plan.links.length, 3);
    expect(linkedAfter, 3);
    expect(after, 4610);
  });

  test('A2 حساب بالرقم الكامل مقطوع لأول أربع خانات: صفر ربط', () async {
    final app.DatabaseService db = app.DatabaseService.instance;
    await db.clearAllForTesting();
    for (final int amount in <int>[250, 100, 40]) {
      await db.importSms('CIB', _debit(amount),
          receivedAt: DateTime(2026, 12, 10, 19, amount % 60));
    }
    await db.addAccount(
        bankName: _cibName,
        accountType: 'debit_card',
        last4: '0101',
        initialBalance: 5000);
    final AccountSyncPreview plan = await db.previewAccountSync();
    final double before =
        ((await db.getAccounts()).single['balance'] as num).toDouble();
    await db.applyAccountSync(plan, AccountSyncMode.linkAndAdjust);
    final double after =
        ((await db.getAccounts()).single['balance'] as num).toDouble();
    // ignore: avoid_print
    print('A2 storedLast4=${(await db.getAccounts()).single['last4']} '
        'previewLinks=${plan.links.length} '
        'linked=${_linkedCount(await db.getTransactions())} '
        'balance=$before->$after');
    expect((await db.getAccounts()).single['last4'], '0101');
    expect(plan.links, isEmpty);
    expect(after, before);
  });

  test('A3 محفظة برقم تليفون: الربط بيمشي بهوية المحفظة والرقم مالوش دخل',
      () async {
    final app.DatabaseService db = app.DatabaseService.instance;
    await db.clearAllForTesting();
    await db.importSms('VF-CASH', _walletSms,
        receivedAt: DateTime(2026, 12, 10, 21, 0));
    final int seeded = (await db.getTransactions()).length;
    await db.addAccount(
        bankName: 'فودافون كاش',
        accountType: 'wallet',
        last4: '0101',
        initialBalance: 0,
        walletNumber: '01012345678');
    final Map<String, dynamic> acc = (await db.getAccounts()).single;
    final AccountSyncPreview plan = await db.previewAccountSync();
    await db.applyAccountSync(plan, AccountSyncMode.linkAndAdjust);
    // ignore: avoid_print
    print('A3 seeded=$seeded storedWallet=${acc['wallet_number']} '
        'storedLast4=${acc['last4']} previewLinks=${plan.links.length} '
        'linked=${_linkedCount(await db.getTransactions())} '
        'balance=0->${(await db.getAccounts()).single['balance']}');
    expect(seeded, 1);
    expect(acc['wallet_number'], '01012345678');
    expect(plan.links.length, 1,
        reason: 'المحفظة بتتربط بالمرسل، مش بالرقم اللي اتكتب');
  });

  test('B1 خانة آخر 4 بترفض رقم التليفون بكل أشكاله', () {
    for (final String phone in <String>[
      '01012345678',
      '+201012345678',
      '٠١٠١٢٣٤٥٦٧٨',
      '0101 234 5678',
    ]) {
      expect(isValidLast4(phone), isFalse, reason: phone);
    }
    // أول أربع خانات بعد القص هي اللي بتعدّي — نفس اللي الخانة بتحفظه.
    expect(isValidLast4('0101'), isTrue);
    expect(isValidLast4('+201'), isTrue);
    expect(normalizeLast4('٠١٠١'), '0101');
  });

  testWidgets('B2 الشيت بيقص رقم التليفون لأول أربع خانات ويحفظه', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.reset);
    for (final String name in _mockedChannels) {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(
              MethodChannel(name), (MethodCall call) async => null);
    }
    final app.DatabaseService db = app.DatabaseService.instance;
    await tester.runAsync(() => db.clearAllForTesting());
    await tester.pumpWidget(const app.SmartBankTrackerApp());
    for (var i = 0; i < 9; i++) {
      await tester
          .runAsync(() => Future<void>.delayed(const Duration(milliseconds: 400)));
      await tester.pump(const Duration(milliseconds: 150));
      drainPlatformExceptions(tester);
    }
    await tester.tap(find.text('إضافة حساب أو بطاقة بنكية'));
    await tester.pump(const Duration(milliseconds: 300));
    final Finder tail = find.byWidgetPredicate((Widget w) =>
        w is TextField && (w.decoration?.labelText ?? '').contains('آخر 4'));
    expect(tail, findsOneWidget);
    await tester.enterText(tail, '01012345678');
    await tester.pump();
    final String inField = tester.widget<TextField>(tail).controller!.text;
    // ignore: avoid_print
    print('B2 field after typing 01012345678: "$inField"');
    await captureShot(tester, 'shots/sync-sheet-phone.png');
    expect(inField, '0101', reason: 'الخانة بتاخد أول أربع خانات من الرقم');
    final Finder save = find.text('حفظ وتفعيل الربط التلقائي');
    expect(save, findsOneWidget);
    await tester.ensureVisible(save);
    await tester.pump(const Duration(milliseconds: 200));
    await tester.tap(save);
    await tester
        .runAsync(() => Future<void>.delayed(const Duration(milliseconds: 600)));
    await tester.pump(const Duration(milliseconds: 200));
    final List<Map<String, dynamic>> accounts =
        (await tester.runAsync(() => db.getAccounts()))!;
    // ignore: avoid_print
    print('B2 saved=${accounts.map((Map<String, dynamic> a) => '${a['bank_name']}/${a['last4']}').toList()}');
    expect(accounts.length, 1);
    expect(accounts.single['last4'], '0101');
  });
}
