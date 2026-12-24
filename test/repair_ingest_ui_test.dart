// اللي المستخدم بيشوفه من مسار الاستقبال: رسالة بنك حقيقية بتظهر في قايمة
// التطبيق، وإذن مرفوض بيبان على كل عرض شاشة من التلاتة المعتمدة.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:smart_bank_tracker_egypt/main.dart' as app;
import 'package:smart_bank_tracker_egypt/review_queue.dart';
import 'package:smart_bank_tracker_egypt/sms_inbox.dart';
import 'package:smart_bank_tracker_egypt/sms_permission.dart';
import 'package:smart_bank_tracker_egypt/review_queue_page.dart';
import 'package:smart_bank_tracker_egypt/transactions_page.dart';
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
  'smart_wallet/sms_inbox',
  'smart_wallet/sms_inbox_events',
];

/// رسالة بنك بالشكل اللي بيوصل فعلاً: مبلغ، آخر ٤ أرقام، متجر، ورصيد.
const String _realBankSms =
    'تم خصم مبلغ 100.00 جم من بطاقتك ***4512 لدى CARREFOUR. رصيدك الحالي 900.00 جم';


/// السحب الحقيقي في القائمة لحد ما مركز العنصر يدخل الشاشة ويبقى قابلًا
/// للمس. `ensureVisible` ما بيحرّكش القائمة هنا لأن العنصر مبني أصلًا
/// في منطقة الـcacheExtent تحت الطية.
Future<void> _reveal(WidgetTester tester, Finder target, String listKey) async {
  // تمرير محسوب لموضع العنصر نفسه: السحب اليدوي بزخمه كان بيعدّي العنصر
  // وبيكمّل حركة بعد الفحص، فاللمسة بتقع بره الشاشة.
  for (int i = 0; i < 10; i++) {
    final Finder scrollable = find.descendant(
      of: find.byKey(Key(listKey)),
      matching: find.byType(Scrollable),
    );
    if (scrollable.evaluate().isEmpty) return;
    final ScrollPosition position =
        tester.state<ScrollableState>(scrollable.first).position;
    if (target.evaluate().isEmpty) {
      position.jumpTo((position.pixels + 500)
          .clamp(position.minScrollExtent, position.maxScrollExtent));
      await tester.pumpAndSettle();
      continue;
    }
    final Size view = tester.view.physicalSize / tester.view.devicePixelRatio;
    final Offset center = tester.getCenter(target.first);
    if (center.dy > 60 && center.dy < view.height - 60 &&
        target.hitTestable().evaluate().isNotEmpty) {
      return;
    }
    final double next = (position.pixels + center.dy - view.height / 2)
        .clamp(position.minScrollExtent, position.maxScrollExtent);
    if ((next - position.pixels).abs() < 1) return;
    position.jumpTo(next);
    await tester.pumpAndSettle();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(isolateTestDatabases);
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  setUp(() {
    for (final String name in _mockedChannels) {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(
              MethodChannel(name), (MethodCall call) async => null);
    }
  });

  tearDown(SmsAccessGateway.reset);

  Future<void> settle(WidgetTester tester, {int rounds = 14}) async {
    for (var i = 0; i < rounds; i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 120)));
      await tester.pump(const Duration(milliseconds: 100));
      drainPlatformExceptions(tester);
    }
  }

  testWidgets('a refused SMS permission says so on 320, 360 and 411 dp',
      (WidgetTester tester) async {
    // المستخدم رفض الإذن قبل كده: الصف هو اللي بيقول الحقيقة، ومفيش حوار
    // بيتكرر في كل فتح.
    SmsAccessGateway.status = () async => PermissionStatus.denied;
    // خط التطبيق الحقيقي: من غيره النصوص بتتقاس بخط احتياطي، والعرض اللي
    // بيتقاس مش هو اللي المستخدم بيشوفه.
    await loadAlexandria();

    for (final Size size in <Size>[
      const Size(320, 568),
      const Size(360, 640),
      const Size(411, 891),
    ]) {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.runAsync(() async {
        await app.DatabaseService.useInMemoryDatabaseForTesting();
        await app.DatabaseService.instance.writeMeta(kSmsAccessAskedKey, '1');
      });

      await tester.pumpWidget(const app.SmartBankTrackerApp());
      await settle(tester);

      final String at = '${size.width.toInt()}dp';
      await _reveal(tester, find.byKey(const Key('sms-access-row')), 'home-list');
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('sms-access-row')), findsOneWidget,
          reason: 'the row has to be reachable at $at');
      expect(find.text(SmsAccessText.rowTitleDenied), findsOneWidget,
          reason: 'the row has to say the messages are not being read at $at');
      expect(find.text(SmsAccessText.trackingPaused), findsOneWidget,
          reason: 'the tracking chip has to be honest at $at');
      expect(tester.takeException(), isNull,
          reason: 'nothing overflows at $at');

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
    }
  });

  testWidgets('a possible duplicate is shown with its label and its two choices',
      (WidgetTester tester) async {
    late app.DatabaseService db;
    const String body = 'تم خصم مبلغ 40.00 جم من بطاقتك ***4512 لدى COSTA';
    await tester.runAsync(() async {
      db = app.DatabaseService.instance;
      await app.DatabaseService.useInMemoryDatabaseForTesting();
      await db.addAccount(
        bankName: 'NBE',
        accountType: 'bank_account',
        last4: '4512',
        initialBalance: 1000,
      );
      expect(
          await db.importSms('NBE', body,
              receivedAt: DateTime(2026, 12, 14, 15, 0, 45)),
          InboxImportOutcome.saved);
      // ٣٠ ثانية بعدها: جوّه النافذة، فبتتحفظ «ممكن تكون مكررة».
      expect(
          await db.importSms('NBE', body,
              receivedAt: DateTime(2026, 12, 14, 15, 1, 15)),
          InboxImportOutcome.duplicate);
    });

    tester.view.physicalSize = const Size(411, 891);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      theme: harnessTheme(Brightness.dark),
      home: ReviewQueuePage(
        load: db.pendingReviewMessages,
        loadIgnored: db.ignoredReviewMessages,
        loadPossibleDuplicates: db.possibleDuplicateReviewMessages,
        loadDuplicateLabels: db.possibleDuplicateLabels,
        dismiss: db.dismissReviewMessage,
        createTransaction: (ReviewTransactionDraft draft) async => 0,
        createTransactionOnAccounts: (ReviewTransactionDraft draft) async => 0,
        loadAccounts: db.getAccounts,
        matchAccounts: (String sender, String body) async =>
            <Map<String, dynamic>>[],
      ),
    ));
    await settle(tester, rounds: 8);

    expect(find.byKey(const Key('review-duplicate-header')), findsOneWidget);
    expect(find.textContaining('ممكن تكون مكررة'), findsWidgets);
    expect(find.textContaining('COSTA'), findsWidgets);
    expect(find.textContaining('مش متحسبة في أي مجموع'), findsOneWidget);
    expect(find.textContaining('ممكن تكون مكررة لـ'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the review page says how many kept-but-ignored messages exist',
      (WidgetTester tester) async {
    late app.DatabaseService db;
    await tester.runAsync(() async {
      db = app.DatabaseService.instance;
      await app.DatabaseService.useInMemoryDatabaseForTesting();
      // رسالة رفضها المحلّل وكلمة «رمز التحقق» بتمنعها: بتتحفظ بحالة ignored،
      // ومش بتظهر في القايمة اللي بيشتغل عليها.
      expect(
        await db.quarantineRejectedMessages(<InboxSms>[
          InboxSms(
            sender: 'NBE',
            body: 'رمز التحقق 123456 لخصم مبلغ 100.00 جم لدى CARREFOUR',
            receivedAt: '2026-12-14T20:00:00.000',
            parts: 1,
            source: 'sms_receiver',
          ),
        ]),
        1,
      );
    });
    expect(await tester.runAsync(() => db.pendingReviewCount()), 0);

    tester.view.physicalSize = const Size(411, 891);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      theme: harnessTheme(Brightness.dark),
      home: ReviewQueuePage(
        load: db.pendingReviewMessages,
        loadIgnored: db.ignoredReviewMessages,
        dismiss: db.dismissReviewMessage,
        createTransaction: (ReviewTransactionDraft draft) async => 0,
        createTransactionOnAccounts: (ReviewTransactionDraft draft) async => 0,
        loadAccounts: db.getAccounts,
        matchAccounts: (String sender, String body) async =>
            <Map<String, dynamic>>[],
      ),
    ));
    await settle(tester, rounds: 8);

    expect(find.byKey(const Key('review-ignored-section')), findsOneWidget,
        reason: 'the kept copy has to be findable without querying the database');
    expect(find.textContaining('1 رسالة محفوظة'), findsOneWidget);

    await tester.tap(find.textContaining('1 رسالة محفوظة'));
    await settle(tester, rounds: 4);
    expect(find.textContaining('رمز التحقق'), findsOneWidget,
        reason: 'opening the section shows the message itself');
    expect(tester.takeException(), isNull);
  });

  testWidgets('a real bank message is read and shows in the app list',
      (WidgetTester tester) async {
    late app.DatabaseService db;
    await tester.runAsync(() async {
      db = app.DatabaseService.instance;
      await app.DatabaseService.useInMemoryDatabaseForTesting();
      await db.addAccount(
        bankName: 'NBE',
        accountType: 'bank_account',
        last4: '4512',
        initialBalance: 1000,
      );
      // نفس الدالة اللي مسار الاستقبال بينادي عليها، بنفس وقت الرسالة.
      expect(
        await db.importSms('NBE', _realBankSms,
            receivedAt: DateTime(2026, 12, 14, 20, 0)),
        InboxImportOutcome.saved,
      );
    });

    final List<Map<String, dynamic>> accounts =
        await tester.runAsync(() => db.getAccounts()) ?? <Map<String, dynamic>>[];
    await tester.pumpWidget(MaterialApp(
      theme: harnessTheme(Brightness.dark),
      home: Directionality(
        textDirection: TextDirection.rtl,
        child: TransactionsPage(
          load: (TransactionsFilter filter, int limit, int offset) =>
              db.transactionsSearch(
            query: filter.query,
            type: filter.type,
            month: filter.month,
            billsOnly: filter.billsOnly,
            unlinkedOnly: filter.unlinkedOnly,
            sort: filter.sort,
            limit: limit,
            offset: offset,
          ),
          count: (TransactionsFilter filter) => db.transactionsSearchCount(
            query: filter.query,
            type: filter.type,
            month: filter.month,
            billsOnly: filter.billsOnly,
            unlinkedOnly: filter.unlinkedOnly,
          ),
          totals: (TransactionsFilter filter) => db.transactionsSearchTotals(
            query: filter.query,
            type: filter.type,
            month: filter.month,
            billsOnly: filter.billsOnly,
            unlinkedOnly: filter.unlinkedOnly,
          ),
          months: () => db.transactionMonths(),
          accounts: accounts,
          onOpen: (Map<String, dynamic> _) {},
        ),
      ),
    ));
    await settle(tester, rounds: 8);

    // المتجر والمبلغ من نص الرسالة نفسها، مش من صف مزروع في القاعدة.
    expect(find.textContaining('CARREFOUR'), findsWidgets);
    expect(find.textContaining('100'), findsWidgets);
    expect(tester.takeException(), isNull);
  });
}
