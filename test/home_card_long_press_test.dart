// الضغط المطوّل على بطاقة الحساب في الرئيسية بيفتح تأكيد الحذف — نفس الشيت
// اللي أيقونة الحذف في قائمة الحسابات بتفتحه.
//
// التلميح اللي تحت الكاروسيل بيقول للمستخدم إن الضغط المطوّل بيحذف، فالتلميح
// والسلوك لازم يفضلوا مع بعض: أي واحد فيهم من غير التاني بيبقى كدبة على الشاشة.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/account_delete_dialog.dart';
import 'package:smart_bank_tracker_egypt/main.dart' as app;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'db_isolation.dart';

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

/// بيمشي الزمن الحقيقي شوية كل دورة: قراءات القاعدة (عدد المعاملات قبل الشيت)
/// بتحصل في زمن حقيقي، وpump لوحده بيقدّم الساعة الوهمية بس.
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
  setUpAll(isolateTestDatabases);
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  final app.DatabaseService db = app.DatabaseService.instance;

  setUp(() async {
    await db.clearAllForTesting();
  });

  setUpAll(() {
    for (final String name in _mockedChannels) {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(
              MethodChannel(name), (MethodCall call) async => null);
    }
  });

  /// بطاقتين: CIB (اللي قدام، عليها معاملتين) وNBE (وراها).
  Future<void> seed() async {
    await db.addAccount(
        bankName: 'البنك التجاري الدولي - CIB',
        accountType: 'credit_card',
        last4: '6520',
        initialBalance: 47700);
    await db.addAccount(
        bankName: 'البنك الأهلي المصري - NBE',
        accountType: 'debit_card',
        last4: '4512',
        initialBalance: 20000);
    // رسالتين مختلفتين: نفس النص مرتين بيتحسب تكرار ومش بيتسجّل تاني.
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
            'Your Credit Card ending with 6520 was used for EGP 87.25 at '
                'TALABAT on 11-DEC-2026 13:05. Available credit limit is EGP '
                '48,672.25.'),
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

  Finder frontCard() => find.text('****  ****  ****  6520');

  Future<void> scrollToCard(WidgetTester tester) async {
    await tester.scrollUntilVisible(frontCard(), 300,
        scrollable: find
            .descendant(
                of: find.byKey(const Key('home-list')),
                matching: find.byType(Scrollable))
            .first);
    await _settle(tester);
  }

  testWidgets('long press on the home card opens the delete confirm',
      (WidgetTester tester) async {
    await openHome(tester);
    await scrollToCard(tester);
    expect(frontCard(), findsOneWidget,
        reason: 'البطاقة اللي قدام المفروض تكون CIB 6520');
    await tester.longPress(frontCard());
    await _settle(tester);

    expect(find.byType(AccountDeleteDialog), findsOneWidget,
        reason: 'الضغط المطوّل على البطاقة لازم يفتح تأكيد الحذف');
    final Text body =
        tester.widget<Text>(find.byKey(const Key('account-delete-body')));
    expect(body.data, contains('البنك التجاري الدولي'));
    expect(body.data, contains('6520'));
    expect(body.data, contains('2 معاملتان'),
        reason: 'الشيت بيقول عدد المعاملات اللي هتفضل من غير حساب');
  });

  testWidgets('the hint under the carousel promises what the card does',
      (WidgetTester tester) async {
    await openHome(tester);
    await tester.scrollUntilVisible(
        find.byKey(const Key('home-card-hint')), 300,
        scrollable: find
            .descendant(
                of: find.byKey(const Key('home-list')),
                matching: find.byType(Scrollable))
            .first);
    await _settle(tester);
    expect(
        find.text(
            'اضغط مطوّل على البطاقة لحذفها، أو على أيقونة الحذف في قائمة الحسابات.'),
        findsOneWidget,
        reason: 'التلميح هو الوعد اللي الضغط المطوّل لازم يوفيه');
  });

  testWidgets('cancel leaves the account alone', (WidgetTester tester) async {
    await openHome(tester);

    await scrollToCard(tester);
    await tester.longPress(frontCard());
    await _settle(tester);
    await tester.tap(find.text('إلغاء'));
    await _settle(tester);

    expect(find.byType(AccountDeleteDialog), findsNothing);
    // قراءات القاعدة في testWidgets لازم تتنفّذ في زمن حقيقي، وإلا الساعة
    // الوهمية بتستنى نتيجة عمرها ما هتيجي.
    final List<Map<String, dynamic>> accounts =
        (await tester.runAsync(db.getAccounts))!;
    expect(accounts.length, 2, reason: 'إلغاء مش بيحذف');
  });

  testWidgets('confirm from the card deletes the account and keeps its messages',
      (WidgetTester tester) async {
    await openHome(tester);

    await scrollToCard(tester);
    await tester.longPress(frontCard());
    await _settle(tester);
    await tester.tap(find.text('حذف'));
    await _settle(tester, rounds: 14);

    final List<Map<String, dynamic>> accounts =
        (await tester.runAsync(db.getAccounts))!;
    expect(accounts.length, 1);
    expect(accounts.single['last4'], '4512');
    final List<Map<String, dynamic>> txs =
        (await tester.runAsync(db.getTransactions))!;
    expect(txs.length, 2,
        reason: 'رسايل الحساب المحذوف بتفضل موجودة، مش بتتمسح معاه');
    expect(txs.every((t) => t['account_id'] == null), isTrue,
        reason: 'وبتفصل عن الحساب، تبقى «من غير حساب»');
  });

  testWidgets('swiping still moves to the next card', (WidgetTester tester) async {
    await openHome(tester);

    await scrollToCard(tester);
    await tester.fling(frontCard(), const Offset(-260, 0), 1200);
    await _settle(tester);

    expect(find.text('****  ****  ****  4512'), findsOneWidget,
        reason: 'السحب الأفقي لسه بيغيّر البطاقة زي ما كان');
  });
}
