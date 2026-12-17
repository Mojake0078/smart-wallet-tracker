// الضغط على الكارت أو على صف الحساب في الرئيسية بيفتح كشف حسابه — البند 62.
//
// الاختبار ده بيفتح التطبيق الحقيقي ويدوس زي المستخدم، عشان يثبت الوصلة نفسها:
// لو الشاشة اتعملت والزرار ما اتوصلش، الاختبار بيسقط.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/main.dart' as app;
import 'package:smart_bank_tracker_egypt/ora/statement/account_statement_screen.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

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

Future<void> _settle(WidgetTester tester, {int rounds = 8}) async {
  for (var i = 0; i < rounds; i++) {
    await tester
        .runAsync(() => Future<void>.delayed(const Duration(milliseconds: 150)));
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<void> _waitFor(WidgetTester tester, Finder finder,
    {int rounds = 30}) async {
  for (var i = 0; i < rounds && finder.evaluate().isEmpty; i++) {
    await tester
        .runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
    await tester.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  final app.DatabaseService db = app.DatabaseService.instance;

  setUp(() async {
    await app.DatabaseService.useInMemoryDatabaseForTesting();
    await db.clearAllForTesting();
  });

  setUpAll(() {
    for (final String name in _mockedChannels) {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(
              MethodChannel(name), (MethodCall call) async => null);
    }
  });

  /// كارت CIB عليه دخل ومصروف، ومحفظة فودافون كاش من غير حركات.
  Future<void> seed() async {
    await db.addAccount(
        bankName: 'البنك التجاري الدولي - CIB',
        accountType: 'credit_card',
        last4: '6520',
        initialBalance: 47700);
    await db.addAccount(
        bankName: 'فودافون كاش',
        accountType: 'wallet',
        last4: '5678',
        initialBalance: 300);
    expect(
        await db.processIncomingSms(
            'CIB',
            'Your Credit Card ending with 6520 was used for EGP 1,240.50 at '
                'CARREFOUR EGYPT on 10-DEC-2026 18:20. Available credit limit '
                'is EGP 48,759.50.'),
        isTrue);
    expect(
        await db.processIncomingSms(
            'CIB',
            'تم إضافة تحويل لحظي لحسابكم رقم 6520 بمبلغ 5,564.74 جم من '
                'MOHAMED SAMIR رقم مرجعي 22E325E3 بتاريخ 13/10/2026'),
        isTrue);
  }

  Future<void> openHome(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.reset);
    await tester.runAsync(seed);
    await tester.pumpWidget(const app.SmartBankTrackerApp());
    await _waitFor(tester, find.text('إجمالي الرصيد المتاح'));
  }

  testWidgets('الضغط على الكارت بيفتح كشف حسابه بالدخل والمصروف', (
    WidgetTester tester,
  ) async {
    await openHome(tester);
    final Finder card = find.text('****  ****  ****  6520');
    expect(card, findsOneWidget);

    await tester.ensureVisible(card);
    await _settle(tester);
    await tester.tap(card);
    await _settle(tester, rounds: 12);

    expect(find.byType(AccountStatementScreen), findsOneWidget,
        reason: 'دوسة على الكارت لازم تفتح كشف الحساب');
    expect(find.text('كشف حساب'), findsOneWidget);
    await _waitFor(tester, find.byKey(const Key('statement-income')));
    expect(find.byKey(const Key('statement-income')), findsOneWidget);
    expect(find.text('5,564.74 ج.م'), findsOneWidget);
    expect(find.text('1,240.50 ج.م'), findsOneWidget);
    expect(find.text('13 أكتوبر 2026'), findsOneWidget);
  });

  testWidgets('الضغط على صف المحفظة بيفتح كشفها، وفاضي لأنها مالهاش حركات', (
    WidgetTester tester,
  ) async {
    await openHome(tester);
    final List<Map<String, dynamic>> accounts =
        (await tester.runAsync(db.getAccounts))!;
    final int walletId = accounts
        .firstWhere((Map<String, dynamic> a) => a['account_type'] == 'wallet')['id'] as int;
    final Finder row = find.byKey(Key('account-row-$walletId'));
    // القايمة بتبني اللي في الشاشة بس، وصف المحفظة تحت الكاروسيل.
    await tester.scrollUntilVisible(row, 300,
        scrollable: find.byType(Scrollable).first);
    expect(row, findsOneWidget);

    await tester.ensureVisible(row);
    await _settle(tester);
    await tester.tap(row);
    await _settle(tester, rounds: 12);

    expect(find.byType(AccountStatementScreen), findsOneWidget);
    await _waitFor(tester, find.byKey(const Key('statement-empty')));
    expect(find.text('مفيش حركات على الحساب ده لسه'), findsOneWidget);
  });
}
