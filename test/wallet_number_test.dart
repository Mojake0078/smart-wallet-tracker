// رقم المحفظة بقى هوية: بيتاخد كامل من الشيت، بيتوحّد قبل المقارنة، والربط
// بيفرّق بيه بين محفظتين لنفس المحفظة.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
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

String _walletSms(String toNumber) =>
    'تم تحويل مبلغ 500.00 جنيه لرقم $toNumber بنجاح، مصاريف الخدمة 1 جنيه. '
    'رصيدك الحالي في فودافون كاش هو 2,699.00 جنيه.';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(isolateTestDatabases);
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  test('الشكل الموحّد للرقم: كود الدولة والصفر والمسافات والشرط والأرقام العربية',
      () {
    for (final String raw in <String>[
      '01012345678',
      '+201012345678',
      '00201012345678',
      '0101 234 5678',
      '0101-234-5678',
      '٠١٠١٢٣٤٥٦٧٨',
      '1012345678',
    ]) {
      expect(normalizeWalletNumber(raw), '1012345678', reason: raw);
    }
    expect(normalizeWalletNumber(''), '');
    // والذيل بيتحسب من آخر أربع أرقام في كل شكل.
    expect(trailingLast4('01012345678'), '5678');
    expect(trailingLast4('+20 101 234 5678'), '5678');
    expect(trailingLast4('٠١٠١٢٣٤٥٦٧٨'), '5678');
    expect(trailingLast4('0101-234-5678'), '5678');
  });

  test('محفظتين لنفس المحفظة: الرقم هو اللي بيحدد، والقاعدة القديمة كانت هتسيبها', () async {
    final app.DatabaseService db = app.DatabaseService.instance;
    await db.clearAllForTesting();
    await db.addAccount(
        bankName: 'فودافون كاش',
        accountType: 'wallet',
        last4: '1111',
        initialBalance: 0,
        walletNumber: '01011111111');
    await db.addAccount(
        bankName: 'فودافون كاش',
        accountType: 'wallet',
        last4: '2222',
        initialBalance: 0,
        walletNumber: '01022222222');
    await db.importSms('VF-CASH', _walletSms('01022222222'),
        receivedAt: DateTime(2026, 12, 10, 21, 0));
    final int seeded = (await db.getTransactions()).length;
    final Map<String, dynamic> row = (await db.getTransactions()).single;
    final List<Map<String, dynamic>> accounts = await db.getAccounts();
    final int second =
        accounts.singleWhere((a) => a['last4'] == '2222')['id'] as int;
    // ignore: avoid_print
    print('W1 seeded=$seeded linkedAtImport=${row['account_id']} expected=$second');
    expect(seeded, 1);
    expect(row['account_id'], second,
        reason: 'الرسالة بتروح للمحفظة اللي رقمها هو اللي في الرسالة');
  });

  test('محفظة من غير رقم متسجل بتتربط زي ما كانت بالظبط', () async {
    final app.DatabaseService db = app.DatabaseService.instance;
    await db.clearAllForTesting();
    await db.addAccount(
        bankName: 'فودافون كاش',
        accountType: 'wallet',
        last4: '0101',
        initialBalance: 0);
    await db.importSms('VF-CASH', _walletSms('01099998888'),
        receivedAt: DateTime(2026, 12, 10, 21, 30));
    final Map<String, dynamic> row = (await db.getTransactions()).single;
    final int id = (await db.getAccounts()).single['id'] as int;
    // ignore: avoid_print
    print('W2 linkedAtImport=${row['account_id']} expected=$id');
    expect(row['account_id'], id);
  });

  testWidgets('خمس أشكال للرقم بتتكتب في خانة المحفظة وبتتحفظ كاملة وذيلها آخر أربعة',
      (WidgetTester tester) async {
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

    const Map<String, String> shapes = <String, String>{
      '01012345678': '5678',
      '+20109876543': '6543',
      '00201011112222': '2222',
      '٠١٠٩٩٩٨٨٨٧': '8887',
      '010 5555 4444': '4444',
    };

    for (final MapEntry<String, String> shape in shapes.entries) {
      await tester.tap(find.text('إضافة حساب أو بطاقة بنكية'));
      await tester.pump(const Duration(milliseconds: 300));

      // النوع خمسة شيبان مفاتيحها account-type-<value>، مش قائمة منسدلة.
      final Finder walletChip = find.byKey(const Key('account-type-wallet'));
      await tester.ensureVisible(walletChip);
      await tester.pump(const Duration(milliseconds: 100));
      await tester.tap(walletChip);
      await tester.pump(const Duration(milliseconds: 300));

      final Finder number = find.byKey(const Key('account-wallet-number'));
      expect(number, findsOneWidget, reason: 'المحفظة بتاخد الرقم كامل');
      await tester.ensureVisible(number);
      await tester.pump(const Duration(milliseconds: 100));
      await tester.enterText(number, shape.key);
      await tester.pump();
      expect(find.text('هيتحفظ: ${shape.value}'), findsOneWidget,
          reason: shape.key);

      final Finder save = find.text('حفظ وتفعيل الربط التلقائي');
      await tester.ensureVisible(save);
      await tester.pump(const Duration(milliseconds: 200));
      await tester.tap(save);
      // الحفظ بينادي _refreshData، وده بيلطق استعلامات قاعدة كل واحدة فيها مؤقت
      // عشرة ثواني؛ بنمشي الزمن الحقيقي والوهمي مع بعض عشان تخلص.
      await pumpRealTime(tester, rounds: 8, stepMs: 250);
    }

    final List<Map<String, dynamic>> accounts =
        (await tester.runAsync(() => db.getAccounts()))!;
    // ignore: avoid_print
    print('W3 saved=${accounts.map((Map<String, dynamic> a) => '${a['wallet_number']}|${a['last4']}').toList()}');
    expect(accounts.length, shapes.length);
    for (final MapEntry<String, String> shape in shapes.entries) {
      final Map<String, dynamic> row = accounts
          .singleWhere((Map<String, dynamic> a) => a['last4'] == shape.value);
      expect(row['wallet_number'], shape.key.trim());
      expect(row['account_type'], 'wallet');
    }
  });
}
