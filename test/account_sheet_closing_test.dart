// آخر حاجتين في شاشة الحساب: تنبيه الحد الائتماني على الكارت، وكتابات الحساب
// في شاشة التعديل.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/account_types.dart';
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

Future<void> _waitForAccountSave(WidgetTester tester) async {
  // The dialog closes before SQLite writes and dashboard refresh complete.
  // This confirmation is shown only after both have finished.
  final Finder saved = find.byKey(const Key('edit-account-result'));
  final Stopwatch elapsed = Stopwatch()..start();
  while (saved.evaluate().isEmpty &&
      elapsed.elapsed < const Duration(seconds: 10)) {
    // Yield to the SQLite worker, then pump its callbacks in the test zone.
    await tester.runAsync(() => Future<void>(() {}));
    await tester.pump();
  }
  expect(saved, findsOneWidget,
      reason: 'The account write and dashboard refresh must finish.');
}


Future<void> _scrollHomeTo(WidgetTester tester, Finder finder) async {
  await tester.scrollUntilVisible(finder, 300,
      scrollable: find
          .descendant(
              of: find.byKey(const Key('home-list')),
              matching: find.byType(Scrollable))
          .first);
  await tester.pumpAndSettle();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(isolateTestDatabases);
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  test('الحد الائتماني بيتحفظ وبينزّل علامة «محتاج حد»', () async {
    final app.DatabaseService db = app.DatabaseService.instance;
    await db.clearAllForTesting();
    await db.addAccount(
        bankName: 'البنك التجاري الدولي - CIB',
        accountType: 'credit_card',
        last4: '6520',
        initialBalance: 1200);
    Map<String, dynamic> card = (await db.getAccounts()).single;
    expect(needsCreditLimit(card), isTrue);

    await db.saveAccountCreditLimit(card['id'] as int, 30000);
    card = (await db.getAccounts()).single;
    expect(needsCreditLimit(card), isFalse);
    expect((card['credit_limit'] as num).toDouble(), 30000);
  });

  test('الكتابات: بتتوحّد، والأساسي بيفضل في last4', () async {
    final app.DatabaseService db = app.DatabaseService.instance;
    await db.clearAllForTesting();
    await db.addAccount(
        bankName: 'البنك الأهلي المصري - NBE',
        accountType: 'debit_card',
        last4: '4512',
        initialBalance: 1000);
    final int id = (await db.getAccounts()).single['id'] as int;

    await db.saveAccountWritings(id, <String>['4512', 'x512', '*4512']);
    final List<String> writings = await db.accountWritings(id);
    expect(writings.first, '4512', reason: 'الأساسي أول واحد');
    expect(writings, contains('X512'));
    // مفيش تكرار للشكل المتوحّد.
    expect(writings.where((String w) => w == 'X4512').length, 1);

    final Map<String, dynamic> account = (await db.getAccounts()).single;
    expect(account['last4'], '4512', reason: 'last4 ما اتغيّرش');
  });

  test('شيل كتابة بيسيب رسايلها على الحساب وبيعدّها', () async {
    final app.DatabaseService db = app.DatabaseService.instance;
    await db.clearAllForTesting();
    await db.addAccount(
        bankName: 'البنك الأهلي المصري - NBE',
        accountType: 'debit_card',
        last4: '4512',
        initialBalance: 1000);
    final int id = (await db.getAccounts()).single['id'] as int;
    await db.saveAccountWritings(id, <String>['4512', 'X512']);
    await db.importSms('NBE',
        'Purchase of EGP 120.00 on card ***4512 at UBER EGYPT on 10/12/2026 22:10.',
        receivedAt: DateTime(2026, 12, 10, 22, 0));
    expect(await db.messagesMatchedByWriting(id, '4512'), 1);

    // شيل الكتابة التانية بس: الرسايل مابتتلمسش.
    await db.saveAccountWritings(id, <String>['4512']);
    expect((await db.accountWritings(id)), <String>['4512']);
    expect((await db.getTransactions()).length, 1);
    expect((await db.getTransactions()).single['account_id'], id);
  });

  testWidgets('كارت من غير حد بيوري السطر، وبيختفي بعد ما يتحفظ',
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
    await tester.runAsync(() async {
      await db.clearAllForTesting();
      await db.addAccount(
          bankName: 'البنك التجاري الدولي - CIB',
          accountType: 'credit_card',
          last4: '6520',
          initialBalance: 1200);
    });
    await tester.pumpWidget(const app.SmartBankTrackerApp());
    Future<void> settle([int frames = 9]) async {
      for (var i = 0; i < frames; i++) {
        await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 300)));
        await tester.pump(const Duration(milliseconds: 150));
        drainPlatformExceptions(tester);
      }
    }

    await settle();
    await _scrollHomeTo(tester, find.byKey(const Key('card-needs-limit')));
    expect(find.byKey(const Key('card-needs-limit')), findsOneWidget);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('card-needs-limit')));
    await settle(4);
    expect(find.byKey(const Key('edit-account-dialog')), findsOneWidget);
    expect(find.byKey(const Key('edit-account-credit-limit')), findsOneWidget);
    await tester.enterText(
        find.byKey(const Key('edit-account-credit-limit')), '30000');
    await tester.tap(find.byKey(const Key('edit-account-save')));
    await _waitForAccountSave(tester);
    await tester.pumpAndSettle();

    await _scrollHomeTo(tester, find.byKey(const Key('home-card-front')));
    expect(find.byKey(const Key('card-needs-limit')), findsNothing);
    final List<Map<String, dynamic>> accounts =
        (await tester.runAsync(() => db.getAccounts()))!;
    expect((accounts.single['credit_limit'] as num).toDouble(), 30000);
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('الكارت والتنبيه مابيتناقضوش', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.reset);
    for (final String name in _mockedChannels) {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(
              MethodChannel(name), (MethodCall call) async => null);
    }
    final app.DatabaseService db = app.DatabaseService.instance;
    await tester.runAsync(() async {
      await db.clearAllForTesting();
      await db.addAccount(
          bankName: 'البنك التجاري الدولي - CIB',
          accountType: 'credit_card',
          last4: '6520',
          initialBalance: 12480);
    });
    await tester.pumpWidget(const app.SmartBankTrackerApp());
    Future<void> settle([int frames = 9]) async {
      for (var i = 0; i < frames; i++) {
        await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 300)));
        await tester.pump(const Duration(milliseconds: 150));
        drainPlatformExceptions(tester);
      }
    }

    await settle();
    await _scrollHomeTo(tester, find.byKey(const Key('card-needs-limit')));
    // من غير حد: الكارت مابيسمّيش الرقم حد ائتماني، والتنبيه موجود.
    expect(find.byKey(const Key('card-needs-limit')), findsOneWidget);
    expect(find.text('الحد الائتماني المتاح'), findsNothing,
        reason: 'الرقم على الكارت هو الرصيد مش الحد');
    expect(find.text('المستحق على الكارت'), findsOneWidget);
    expect(find.byKey(const Key('card-credit-limit-line')), findsNothing);

  });

  test('الرصيد على الكارت مديونية: الحد ناقص المتاح', () async {
    // ده اللي بيحدد معنى العمود: الاستيراد بيكتب limit − available في
    // accounts.balance، ولما الحد مايكونش معروف مابيكتبش رقم خالص.
    final app.DatabaseService db = app.DatabaseService.instance;
    await db.clearAllForTesting();
    await db.addAccount(
        bankName: 'البنك التجاري الدولي - CIB',
        accountType: 'credit_card',
        last4: '6520',
        initialBalance: 0);
    final int id = (await db.getAccounts()).single['id'] as int;
    await db.saveAccountCreditLimit(id, 60000);
    await db.importSms('CIB',
        'Your Credit Card ending with 6520 was used for EGP 12,300.00 at CARREFOUR EGYPT on 10-DEC-2026 18:20. Available credit limit is EGP 47,700.00.',
        receivedAt: DateTime(2026, 12, 10, 18, 20));
    final Map<String, dynamic> card = (await db.getAccounts()).single;
    // 60,000 − 47,700 = 12,300: المديونية، مش المتاح.
    expect((card['balance'] as num).toDouble(), 12300);
    expect((card['balance'] as num).toDouble(), isNot(47700));
  });

  testWidgets('نفس الشيت بيضيف كتابة ويتحقق من التكرار', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.reset);
    for (final String name in _mockedChannels) {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(
              MethodChannel(name), (MethodCall call) async => null);
    }
    final app.DatabaseService db = app.DatabaseService.instance;
    late int accountId;
    await tester.runAsync(() async {
      await db.clearAllForTesting();
      await db.addAccount(
          bankName: 'البنك التجاري الدولي - CIB',
          accountType: 'credit_card',
          last4: '6520',
          initialBalance: 1200);
      accountId = (await db.getAccounts()).single['id'] as int;
      await db.saveAccountWritings(accountId, <String>['6520', 'X520']);
    });
    await tester.pumpWidget(const app.SmartBankTrackerApp());
    Future<void> settle([int frames = 9]) async {
      for (var i = 0; i < frames; i++) {
        await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 300)));
        await tester.pump(const Duration(milliseconds: 150));
        drainPlatformExceptions(tester);
      }
    }

    await settle();
    // التنبيه على الكارت بيفتح نفس شيت التعديل.
    await _scrollHomeTo(tester, find.byKey(const Key('card-needs-limit')));
    await tester.tap(find.byKey(const Key('card-needs-limit')));
    await settle(4);
    expect(find.byKey(const Key('edit-account-writing-6520')), findsOneWidget);
    expect(find.byKey(const Key('edit-account-writing-X520')), findsOneWidget);

    // كتابة مكررة بعد التوحيد: «6520 » هي الأساسي نفسه.
    await tester.enterText(
        find.byKey(const Key('edit-account-writing-input')), '6520 ');
    await tester.tap(find.byKey(const Key('edit-account-writing-add')));
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.textContaining('مضافة فوق'), findsOneWidget);

    // كتابة جديدة بتتوحّد قبل الحفظ.
    await tester.enterText(
        find.byKey(const Key('edit-account-writing-input')), 'x*20');
    await tester.tap(find.byKey(const Key('edit-account-writing-add')));
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.byKey(const Key('edit-account-writing-XX20')), findsOneWidget);

    await tester.enterText(
        find.byKey(const Key('edit-account-credit-limit')), '30000');
    await tester.tap(find.byKey(const Key('edit-account-save')));
    await settle(6);

    final List<String> writings =
        (await tester.runAsync(() => db.accountWritings(accountId)))!;
    expect(writings.first, '6520');
    expect(writings, containsAll(<String>['X520', 'XX20']));
    await tester.pump(const Duration(seconds: 5));
  });
}
