// رقم المحفظة الكامل: بيتحفظ من شيت الإضافة وشيت التعديل، والمطابقة بتستخدمه
// بدل آخر أربع أرقام لما يكون موجود — لأن أربع أرقام مش هوية.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/account_variants.dart';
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

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(isolateTestDatabases);
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  group('مفتاح الرقم', () {
    test('نفس الرقم بأشكاله المختلفة مفتاح واحد', () {
      expect(walletNumberKey('01012345678'), '1012345678');
      expect(walletNumberKey('+201012345678'), '1012345678');
      expect(walletNumberKey('00201012345678'), '1012345678');
      expect(walletNumberKey('٠١٠١٢٣٤٥٦٧٨'), '1012345678');
      expect(walletNumberKey('0101 234 5678'), '1012345678');
      expect(walletNumberKey(''), '');
    });

    test('أرقام الرسالة بتتطلّع بمفاتيحها', () {
      expect(walletNumberKeysIn('تم تحويل 100 جنيه لرقم 01012345678'),
          <String>['1012345678']);
      expect(walletNumberKeysIn('Transfer to +201012345678 done'),
          <String>['1012345678']);
      // رقم قصير مش رقم محفظة.
      expect(walletNumberKeysIn('كود 1234'), isEmpty);
    });
  });

  group('المطابقة', () {
    // محفظة برقم + حساب بنكي بنفس آخر أربع على نفس المحفظة: الرقم الكامل
    // بيحسم، والذيل لوحده غموض.
    Future<void> seedTwoWithSameTail() async {
      final app.DatabaseService db = app.DatabaseService.instance;
      await db.clearAllForTesting();
      await db.addAccount(
          bankName: 'فودافون كاش',
          accountType: 'wallet',
          last4: '5678',
          initialBalance: 500,
          walletNumber: '01012345678');
      await db.addAccount(
          bankName: 'فودافون كاش',
          accountType: 'bank_current',
          last4: '5678',
          initialBalance: 900);
    }

    test('الرقم الكامل بيحسم بين حسابين بنفس آخر أربع', () async {
      await seedTwoWithSameTail();
      final Map<String, dynamic>? matched =
          await app.DatabaseService.matchAccountForSms(
              'VodafoneCash', 'تم تحويل 100 جنيه إلى محفظة 01012345678');
      expect(matched, isNotNull);
      expect(matched!['account_type'], 'wallet',
          reason: 'الرقم الكامل بيرجّح المحفظة مش الحساب اللي بنفس الذيل');
    });

    // الذيل بيكفي لما يوجّه لحساب واحد بالظبط — وإلا كانت رسايل رصيد
    // المحفظة كلها هتروح المراجعة، والمستخدم هو اللي يفضّلها بإيده.
    test('رسالة بالذيل بس بتربط لما يكون فيه حساب واحد مطابق', () async {
      final app.DatabaseService db = app.DatabaseService.instance;
      await db.clearAllForTesting();
      await db.addAccount(
          bankName: 'فودافون كاش',
          accountType: 'wallet',
          last4: '5678',
          initialBalance: 500,
          walletNumber: '01012345678');

      final Map<String, dynamic>? matched =
          await app.DatabaseService.matchAccountForSms(
              'VodafoneCash', 'تم خصم 100 جنيه من محفظتك المنتهية بـ5678');
      expect(matched, isNotNull, reason: 'حساب واحد مطابق = ربط');
      expect(matched!['last4'], '5678');
    });

    test('رسالة بالذيل بس مابتتربطش لما يكون فيه اتنين مطابقين', () async {
      await seedTwoWithSameTail();
      final List<Map<String, dynamic>> all =
          await app.DatabaseService.matchingAccountsForSms(
              'VodafoneCash', 'تم خصم 100 جنيه من محفظتك المنتهية بـ5678');
      expect(all, hasLength(2), reason: 'الذيل لوحده بيطابق الاتنين');
      final Map<String, dynamic>? matched =
          await app.DatabaseService.matchAccountForSms(
              'VodafoneCash', 'تم خصم 100 جنيه من محفظتك المنتهية بـ5678');
      expect(matched, isNull, reason: 'اتنين مطابقين = غموض يروح المراجعة');
    });

    // رقم الطرف التاني مش هوية حسابنا: رسالة فيها رقم محفظة حد تاني، وذيلها
    // بيطابق اتنين، مابتتربطش بالرقم ده — الغموض بيفضل غموض.
    test('رقم مش بتاعنا مايحسمش الغموض', () async {
      await seedTwoWithSameTail();
      final Map<String, dynamic>? matched =
          await app.DatabaseService.matchAccountForSms('VodafoneCash',
              'تم تحويل 100 جنيه إلى محفظة 01055555678 من محفظتك 5678');
      expect(matched, isNull, reason: 'الرقم مش بتاعنا، والذيل بيطابق اتنين');
    });
  });

  group('شيت التعديل', () {
    Future<void> openApp(WidgetTester tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 2.625;
      addTearDown(tester.view.reset);
      for (final String name in _mockedChannels) {
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(
                MethodChannel(name), (MethodCall call) async => null);
      }
      await tester.pumpWidget(const app.SmartBankTrackerApp());
      for (var i = 0; i < 8; i++) {
        await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 300)));
        await tester.pump(const Duration(milliseconds: 150));
        drainPlatformExceptions(tester);
      }
      await pumpRealTime(tester, rounds: 4);
    }

    Future<void> openEdit(WidgetTester tester, int id) async {
      final Finder edit = find.byKey(Key('account-edit-$id'));
      await tester.scrollUntilVisible(edit, 300,
          scrollable: find
              .descendant(
                  of: find.byKey(const Key('home-list')),
                  matching: find.byType(Scrollable))
              .first);
      await tester.pumpAndSettle();
      expect(edit, findsOneWidget, reason: 'زرار تعديل الحساب مش على الشاشة');
      await tester.tap(edit);
      for (var i = 0; i < 6; i++) {
        await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 200)));
        await tester.pump(const Duration(milliseconds: 150));
        drainPlatformExceptions(tester);
      }
    }

    testWidgets('خانة الرقم بتظهر للمحفظة بقيمتها المخزّنة، وبنتحفظ',
        (WidgetTester tester) async {
      final app.DatabaseService db = app.DatabaseService.instance;
      late int id;
      await tester.runAsync(() async {
        await db.clearAllForTesting();
        await db.addAccount(
            bankName: 'فودافون كاش',
            accountType: 'wallet',
            last4: '5678',
            initialBalance: 500,
            walletNumber: '01012345678');
        id = (await db.getAccounts()).single['id'] as int;
      });
      await openApp(tester);
      await openEdit(tester, id);

      final Finder field = find.byKey(const Key('edit-account-wallet-number'));
      expect(field, findsOneWidget, reason: 'خانة رقم المحفظة مش في الشيت');
      expect(tester.widget<TextField>(field).controller!.text, '01012345678',
          reason: 'القيمة المخزّنة لازم تبان عشان تتصلّح');

      await tester.enterText(field, '01098765678');
      await tester.tap(find.byKey(const Key('edit-account-save')));
      for (var i = 0; i < 6; i++) {
        await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 200)));
        await tester.pump(const Duration(milliseconds: 150));
        drainPlatformExceptions(tester);
      }
      final List<Map<String, dynamic>> accounts =
          await tester.runAsync(() => db.getAccounts()) ??
              <Map<String, dynamic>>[];
      expect(accounts.single['wallet_number'], '01098765678');
    });

    testWidgets('الحساب البنكي مالوش خانة رقم محفظة',
        (WidgetTester tester) async {
      final app.DatabaseService db = app.DatabaseService.instance;
      late int id;
      await tester.runAsync(() async {
        await db.clearAllForTesting();
        await db.addAccount(
            bankName: 'البنك الأهلي المصري - NBE',
            accountType: 'bank_current',
            last4: '4512',
            initialBalance: 1000);
        id = (await db.getAccounts()).single['id'] as int;
      });
      await openApp(tester);
      await openEdit(tester, id);

      expect(find.byKey(const Key('edit-account-wallet-number')), findsNothing);
      expect(find.byKey(const Key('edit-account-last4')), findsOneWidget);
    });
  });

  test('الحفظ بيصلّح الرقم المخزّن', () async {
    final app.DatabaseService db = app.DatabaseService.instance;
    await db.clearAllForTesting();
    await db.addAccount(
        bankName: 'فودافون كاش',
        accountType: 'wallet',
        last4: '5678',
        initialBalance: 500,
        walletNumber: '01012345678');
    final int id = (await db.getAccounts()).single['id'] as int;

    await db.saveAccountWalletNumber(id, '01098765678');
    expect((await db.getAccounts()).single['wallet_number'], '01098765678');

    // الفاضي معناه «مفيش رقم»، مش نص فاضي.
    await db.saveAccountWalletNumber(id, '  ');
    expect((await db.getAccounts()).single['wallet_number'], isNull);
  });
}
