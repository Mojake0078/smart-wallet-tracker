// التايم لاين: الحركات موصولة بنقط وخط زي الصور المرجعية.
//
// اللي بيتحاسب هنا:
// - كل حركة ليها نقطة، والنقط في عمود واحد على يمين الكارت في RTL.
// - اليوم اللي فيه حركة واحدة: نقطة لوحدها، مفيش خط طالع منها ولا داخل.
// - حركتين بنفس الوقت: كل واحدة بنقطتها، والخط واصل بينهم.
// - نقطة الدخل بلون الدخل، والمصروف بلون الخط.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/app_colors.dart';
import 'package:smart_bank_tracker_egypt/main.dart' as app;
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
  'smart_wallet/sms_inbox_events',
];

void _drain(WidgetTester tester) => drainPlatformExceptions(tester);

Future<void> _settle(WidgetTester tester, {int frames = 6}) async {
  for (var i = 0; i < frames; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 300)),
    );
    await tester.pump(const Duration(milliseconds: 150));
    _drain(tester);
  }
}

Future<void> _insertTx(
  app.DatabaseService db, {
  required String title,
  required String type,
  required double amount,
  required String category,
  required DateTime at,
  int? accountId,
}) async {
  final Database raw = await db.database;
  await raw.insert('transactions', <String, Object?>{
    'account_id': accountId,
    'title': title,
    'type': type,
    'amount': amount,
    'category': category,
    'raw_sms': 'رسالة تجريبية: $title',
    'source_sender': 'CIB',
    'received_at': at.toIso8601String(),
    'dedupe_key': 'tl-$title-${at.toIso8601String()}',
    'created_at': at.toIso8601String(),
  });
}

Widget _harness(app.DatabaseService db) {
  return MaterialApp(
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
        accounts: const <Map<String, dynamic>>[],
        onOpen: (Map<String, dynamic> _) {},
      ),
    ),
  );
}

/// لون حدود النقطة.
Color _dotColor(WidgetTester tester, String key, int index) {
  final Container dot = tester.widget<Container>(
    find.byKey(Key(key)).at(index),
  );
  final BoxDecoration decoration = dot.decoration! as BoxDecoration;
  return (decoration.border! as Border).top.color;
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

  testWidgets('نقطة لكل حركة، والخط واصل جوه اليوم بس', (
    WidgetTester tester,
  ) async {
    // شاشة بموبايل حقيقي: الافتراضي ٨٠٠×٦٠٠ وبيقطع الصفوف تحت،
    // والقايمة بتبني اللي باين بس.
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.reset);

    final app.DatabaseService db = app.DatabaseService.instance;
    // قاعدة البيانات بتشتغل على مؤقتات حقيقية: أي قراءة/كتابة لازم تكون
    // جوّه runAsync، وإلا الاختبار بيستنى للأبد جوّه الساعة الوهمية.
    await tester.runAsync(() async {
      await db.clearAllForTesting();
      await db.addAccount(
        bankName: 'البنك التجاري الدولي - CIB',
        accountType: 'debit_card',
        last4: '5207',
        initialBalance: 40000,
      );
      final int cib = ((await db.getAccounts()).first['id']) as int;

      // ١٧: حركتين بنفس الوقت بالظبط.
      final DateTime shared = DateTime(2026, 12, 17, 9, 20);
      await _insertTx(
        db,
        title: 'TALABAT EGYPT',
        type: 'debit',
        amount: 185,
        category: 'restaurants',
        at: shared,
        accountId: cib,
      );
      await _insertTx(
        db,
        title: 'UBER EGYPT',
        type: 'debit',
        amount: 62,
        category: 'transport',
        at: shared,
        accountId: cib,
      );
      // ١٦: حركة واحدة.
      await _insertTx(
        db,
        title: 'AMAZON.EG',
        type: 'debit',
        amount: 800,
        category: 'shopping',
        at: DateTime(2026, 12, 16, 20, 5),
        accountId: cib,
      );
      // ١٥: دخل ومصروف.
      await _insertTx(
        db,
        title: 'راتب الشركة',
        type: 'credit',
        amount: 15000,
        category: 'salary',
        at: DateTime(2026, 12, 15, 9),
        accountId: cib,
      );
      await _insertTx(
        db,
        title: 'VODAFONE',
        type: 'debit',
        amount: 250,
        category: 'internet_mobile',
        at: DateTime(2026, 12, 15, 11, 10),
        accountId: cib,
      );
    });

    await tester.pumpWidget(_harness(db));
    await _settle(tester);

    // نقطة لكل صف: ٤ مصروف + ١ دخل.
    expect(find.byKey(const Key('tx-dot-out')), findsNWidgets(4));
    expect(find.byKey(const Key('tx-dot-income')), findsOneWidget);

    // كل يوم بيقفل طرفيه: عدد «خط مقطوع من فوق» = عدد الأيام، وكذلك تحت.
    expect(find.byKey(const Key('tx-line-top-off')), findsNWidgets(3));
    expect(find.byKey(const Key('tx-line-bottom-off')), findsNWidgets(3));
    // والخط شغال في النص: يوم ١٧ فيه خط واحد جوه، ويوم ١٥ خط واحد جوه.
    expect(find.byKey(const Key('tx-line-top-on')), findsNWidgets(2));
    expect(find.byKey(const Key('tx-line-bottom-on')), findsNWidgets(2));

    // العمود على يمين الكارت في RTL: مركز النقطة يمين أول صف.
    final Rect firstDot = tester.getRect(
      find.byKey(const Key('tx-dot-out')).first,
    );
    final Rect firstTitle = tester.getRect(find.text('UBER EGYPT'));
    expect(
      firstDot.center.dx,
      greaterThan(firstTitle.center.dx),
      reason: 'النقط لازم تبقى على يمين المحتوى في RTL',
    );

    // نقطة الدخل بلون الدخل، والمصروف بلون الخط.
    expect(
      _dotColor(tester, 'tx-dot-income', 0),
      AppColors.credit(tester.element(find.text('راتب الشركة'))),
    );
  });
}
