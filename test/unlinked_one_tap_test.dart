// الربط بلمسة واحدة من الورقة: صف من غير حساب، والذيل بيطابق حساب واحد مفتوح،
// فالمستخدم بيربطه بلمسة — والتطبيق ما بيربطش لوحده.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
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

const String _incoming =
    'You have received an Instant Transfer of EGP 3,000.00 from '
    'sara.m@instapay to your account **4512 on 10/12/2026. Ref: 610948990.';

void _drain(WidgetTester tester) => drainPlatformExceptions(tester);

Future<void> _settle(WidgetTester tester, {int frames = 8}) async {
  for (var i = 0; i < frames; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 300)),
    );
    await tester.pump(const Duration(milliseconds: 150));
    _drain(tester);
  }
}

Future<void> _scrollToTransactions(WidgetTester tester) async {
  // الرئيسية قايمة بتبني اللي حوالين الشاشة بس، وسحب بعدد محسوب بقى بيتوقف
  // على طول اللي فوق المعاملات — والبلوك الجديد في أول الشاشة غيّره. بنسحب
  // لحد ما الهدف يبان فعلًا، مش لحد ما يتبني.
  await tester.scrollUntilVisible(
    find.textContaining('sara.m@instapay'),
    240,
    scrollable: find
        .descendant(
          of: find.byType(ListView).first,
          matching: find.byType(Scrollable),
        )
        .first,
  );
  await tester.pump(const Duration(milliseconds: 200));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(isolateTestDatabases);
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  setUpAll(() {
    for (final String name in _mockedChannels) {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(
            MethodChannel(name),
            (MethodCall call) async => null,
          );
    }
  });

  testWidgets('صف من غير حساب بيتربط بلمسة من الورقة وبيفضل مربوط', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.reset);

    final db = app.DatabaseService.instance;
    await tester.runAsync(() async {
      await db.clearAllForTesting();
      await db.addAccount(
        bankName: 'NBE',
        accountType: 'debit_card',
        last4: '4512',
        initialBalance: 10000,
      );
      // المرسل مش معروف للتطبيق، فالربط التلقائي ما بيحصلش — وده المقصود.
      await db.importSms('QNB', _incoming);
      final Map<String, dynamic> row = (await db.getTransactions()).single;
      expect(row['account_id'], isNull, reason: 'ما اتربطش لوحده');
    });

    await tester.pumpWidget(const app.SmartBankTrackerApp());
    await _settle(tester);
    await _scrollToTransactions(tester);

    await tester.tap(find.textContaining('sara.m@instapay'));
    await tester.pumpAndSettle();
    expect(find.text('تفاصيل المعاملة'), findsOneWidget);
    expect(find.textContaining('مش مرتبط بحساب'), findsOneWidget);

    final Finder suggest = find.byKey(const Key('tx-suggest-account'));
    expect(suggest, findsOneWidget, reason: 'الذيل بيطابق حساب واحد');
    await tester.tap(suggest);
    await tester.pumpAndSettle();

    final Map<String, dynamic> linked = (await tester.runAsync(
      () => db.getTransactions(),
    ))!.single;
    final Map<String, dynamic> account = (await tester.runAsync(
      () => db.getAccounts(),
    ))!.single;
    expect(linked['account_id'], account['id']);
    expect(
      linked['manual_account_choice'],
      1,
      reason: 'ربط بإيد المستخدم، فمزامنة الحسابات ما بتمسحهوش',
    );
    expect(
      (account['balance'] as num).toDouble(),
      13000,
      reason: 'الرصيد اتحرك مع الربط',
    );

    // نفس الرسالة لو اتقرت تاني (إعادة استيراد) الربط بيفضل زي ما هو.
    await tester.runAsync(() => db.importSms('QNB', _incoming));
    final List<Map<String, dynamic>> after = (await tester.runAsync(
      () => db.getTransactions(),
    ))!;
    expect(after.single['account_id'], account['id']);
    expect(after.single['manual_account_choice'], 1);
    expect(
      (await tester.runAsync(() => db.getAccounts()))!.single['balance'],
      13000,
    );
    await tester.pump(const Duration(seconds: 5));
  });
}
