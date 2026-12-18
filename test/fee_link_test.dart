// ربط رسوم التحويل بالتحويل: القاعدة واللي بيظهر على الشاشة.
//
// اللي بيتحاسب: الربط بيحصل على دليل (نفس الحركة، وقت قريب، رسوم صغيرة
// ومميزة، ومفيش مرشح تاني)، وبيتوقف لما يبقى فيه شك. والإجمالي فوق بيفضل
// مجموع الصفوف زي ما هي — البطاقة بتجمع العرض مش الحساب.
import 'package:smart_bank_tracker_egypt/money_storage.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/fee_link.dart';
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
    await tester
        .runAsync(() => Future<void>.delayed(const Duration(milliseconds: 300)));
    await tester.pump(const Duration(milliseconds: 150));
    _drain(tester);
  }
}

Map<String, dynamic> _transfer({
  int id = 1,
  double amount = 750.75,
  int? accountId,
  DateTime? at,
  String title = 'ahmed.ali@instapay',
}) =>
    <String, dynamic>{
      'id': id,
      'type': 'debit',
      'category': 'تحويلات',
      'amount': amount,
      'account_id': accountId,
      'source_sender': 'instapay',
      'title': title,
      'raw_sms': 'تم تنفيذ معاملة تحويل لحظي بمبلغ $amount جم إلى $title بنجاح.',
      'received_at': (at ?? DateTime(2026, 12, 14, 11, 5)).toIso8601String(),
    };

Map<String, dynamic> _fee({
  int id = 2,
  double amount = 0.75,
  int? accountId,
  DateTime? at,
  String text = 'رسوم تحويل',
}) =>
    <String, dynamic>{
      'id': id,
      'type': 'debit',
      'category': 'رسوم بنكية',
      'amount': amount,
      'account_id': accountId,
      'source_sender': 'cib',
      'title': 'خصم من الحساب',
      'raw_sms': 'تم خصم مبلغ $amount جم من حسابك رقم ***5207 $text.',
      'received_at': (at ?? DateTime(2026, 12, 14, 11, 6)).toIso8601String(),
    };

Future<void> _insertTx(
  app.DatabaseService db, {
  required String title,
  required String type,
  required double amount,
  required String category,
  required DateTime at,
  int? accountId,
  String sender = 'CIB',
  String raw = '',
}) async {
  final Database rawDb = await db.database;
  await rawDb.insertPounds('transactions', <String, Object?>{
    'account_id': accountId,
    'title': title,
    'type': type,
    'amount': amount,
    'category': category,
    'raw_sms': raw.isEmpty ? 'رسالة تجريبية: $title' : raw,
    'source_sender': sender,
    'received_at': at.toIso8601String(),
    'dedupe_key': 'fee-$title-${at.toIso8601String()}',
    'created_at': at.toIso8601String(),
  });
}

Widget _harness(app.DatabaseService db) => MaterialApp(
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

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(isolateTestDatabases);
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  setUpAll(() {
    for (final String name in _mockedChannels) {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(
              MethodChannel(name), (MethodCall call) async => null);
    }
  });

  group('قاعدة الربط', () {
    test('تحويل إنستاباي ورسومه بعد دقيقة بيتربطوا', () {
      final Map<int, int> links =
          linkTransferFees(<Map<String, dynamic>>[_transfer(), _fee()]);
      expect(links, <int, int>{2: 1});
    });

    test('رسوم بعيدة عن التحويل بأكتر من النافذة مابترتبطش', () {
      final Map<int, int> links = linkTransferFees(<Map<String, dynamic>>[
        _transfer(),
        _fee(at: DateTime(2026, 12, 14, 12, 30)),
      ]);
      expect(links, isEmpty);
    });

    test('رسوم كبيرة بالنسبة للتحويل مابترتبطش', () {
      final Map<int, int> links = linkTransferFees(<Map<String, dynamic>>[
        _transfer(amount: 10),
        _fee(amount: 5),
      ]);
      expect(links, isEmpty, reason: '٥٪ من ١٠ جنيه مش رسوم تحويل');
    });

    test('رسوم مش رسوم تحويل (كشف حساب) مابترتبطش', () {
      final Map<int, int> links = linkTransferFees(<Map<String, dynamic>>[
        _transfer(),
        _fee(text: 'رسوم كشف حساب'),
      ]);
      expect(links, isEmpty);
    });

    test('رسوم واحدة قصاد تحويلين مابترتبطش', () {
      final Map<int, int> links = linkTransferFees(<Map<String, dynamic>>[
        _transfer(id: 1),
        _transfer(id: 3, at: DateTime(2026, 12, 14, 11, 8)),
        _fee(id: 2),
      ]);
      expect(links, isEmpty, reason: 'مش عارفين الرسوم بتاعة مين');
    });

    test('رسوم قصاد تحويل واحد وحسابين مختلفين مابترتبطش', () {
      final Map<int, int> links = linkTransferFees(<Map<String, dynamic>>[
        _transfer(accountId: 1),
        _fee(accountId: 2),
      ]);
      expect(links, isEmpty);
    });

    test('نفس الحساب بيسمح بالربط', () {
      final Map<int, int> links = linkTransferFees(<Map<String, dynamic>>[
        _transfer(accountId: 7),
        _fee(accountId: 7),
      ]);
      expect(links, <int, int>{2: 1});
    });
  });

  group('الشاشة', () {
    late app.DatabaseService db;

    setUp(() async {
      db = app.DatabaseService.instance;
      await db.clearAllForTesting();
    });

    testWidgets('التحويل ورسومه في بطاقة واحدة، والإجمالي مجموعهم',
        (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 2.625;
      addTearDown(tester.view.reset);

      await tester.runAsync(() async {
        await db.addAccount(
            bankName: 'البنك التجاري الدولي - CIB',
            accountType: 'debit_card',
            last4: '5207',
            initialBalance: 40000);
        final int account =
            ((await db.getAccounts()).first['id']) as int;
        await _insertTx(db,
            title: 'ahmed.ali@instapay',
            type: 'debit',
            amount: 750.75,
            category: 'تحويلات',
            at: DateTime(2026, 12, 14, 11, 5),
            sender: 'instapay',
            raw:
                'تم تنفيذ معاملة تحويل لحظي بمبلغ 750.75 جم إلى ahmed.ali@instapay بنجاح. رقم المرجع 610948271.');
        await _insertTx(db,
            title: 'خصم من الحساب',
            type: 'debit',
            amount: 0.75,
            category: 'رسوم بنكية',
            at: DateTime(2026, 12, 14, 11, 6),
            accountId: account,
            raw:
                'تم خصم مبلغ 0.75 جم من حسابك رقم ***5207 رسوم تحويل بتاريخ 14/12/2026.');
      });

      await tester.pumpWidget(_harness(db));
      await _settle(tester);

      // بطاقة واحدة فيها الصفين.
      expect(find.text('إنستاباي'), findsOneWidget);
      expect(find.text('رسوم التحويل'), findsOneWidget);
      // المبالغ زي ما هي، ومجموعهم هو الإجمالي اللي فوق: 750.75 + 0.75.
      expect(find.text('751.50 ج.م'), findsOneWidget);
      expect(find.text('2 معاملتان'), findsOneWidget);
    });

    testWidgets('من غير دليل كافي: صفين عاديين مش بطاقة',
        (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 2.625;
      addTearDown(tester.view.reset);

      await tester.runAsync(() async {
        await _insertTx(db,
            title: 'ahmed.ali@instapay',
            type: 'debit',
            amount: 750.75,
            category: 'تحويلات',
            at: DateTime(2026, 12, 14, 11, 5),
            sender: 'instapay');
        await _insertTx(db,
            title: 'خصم من الحساب',
            type: 'debit',
            amount: 0.75,
            category: 'رسوم بنكية',
            at: DateTime(2026, 12, 14, 15, 30));
      });

      await tester.pumpWidget(_harness(db));
      await _settle(tester);

      expect(find.text('إنستاباي'), findsNothing);
      expect(find.text('رسوم التحويل'), findsNothing);
      expect(find.text('2 معاملتان'), findsOneWidget);
    });
  });
}
