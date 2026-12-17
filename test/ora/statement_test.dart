// كشف الحساب — البند 62: «لما ادوس علي الحساب أو الكارت يجيلي كشف حساب بالدخل
// والمصروف والتاريخ».
//
// مجموعتين:
// ١) الكشف على قاعدة حقيقية، برسايل بنك حقيقية بتتدخل من نفس مسار الاستيراد
//    اللي التطبيق بيستخدمه (`processIncomingSms`)، فالأرقام والترتيب بيتأكدوا
//    من غير أي صفوف مزيّفة.
// ٢) الشاشة بدالة تحميل محقونة: الإجماليات، وترتيب الأيام، والفلتر، والفاضي.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/main.dart';
import 'package:smart_bank_tracker_egypt/money_format.dart';
import 'package:smart_bank_tracker_egypt/ora/statement/account_statement.dart';
import 'package:smart_bank_tracker_egypt/ora/statement/account_statement_screen.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../db_isolation.dart';

// رسايل حقيقية من عيّنة الـ500 رسالة (test/fixtures/benchmark_500_messages.json):
// نفس النص اللي بيوصل على الموبايل، عشان التحليل والمطابقة يتجرّبوا زي ما هما.
const String kCibIncome =
    'تم إضافة تحويل لحظي لحسابكم رقم 6520 بمبلغ 5,564.74 جم من MOHAMED SAMIR '
    'رقم مرجعي 22E325E3 بتاريخ 13/10/2026';
const String kCibAmazon =
    'تم خصم مبلغ 2,153.10 جم من بطاقتك الائتمانية المنتهية بـ 6520 لدى '
    'AMAZON.EG بتاريخ 29/07/2026 10:46. الحد المتاح 6,733.45 جم';
const String kCibNetflix =
    'تم خصم مبلغ 98.27 جم من بطاقتك الائتمانية المنتهية بـ 6520 لدى '
    'NETFLIX.COM بتاريخ 25/08/2026 22:14. الحد المتاح -39,320.65 جم';
const String kNbeApple =
    'Dear Customer, your card ending 4512 was used for EGP 1,429.48 at '
    'APPLE.COM/BILL on 16-JUL-2026 14:17. Available balance EGP 64,283.14.';

/// تحويل بين حساباته: الرسالة بتسمّي حسابين، فالمطابقة بتسيبها من غير حساب
/// والمستخدم بيربطها بنفسه.
const String kOwnTransfer =
    'تم تحويل مبلغ 700.00 جم من حسابك رقم ***6520 إلى حسابك الآخر ***4512 '
    'بتاريخ 20/08/2026.';

Map<String, dynamic> tx({
  required int id,
  required String title,
  required double amount,
  required String type,
  required String receivedAt,
  String category = 'food',
  String raw = '',
}) =>
    <String, dynamic>{
      'id': id,
      'title': title,
      'type': type,
      'amount': amount,
      'category': category,
      'received_at': receivedAt,
      'created_at': receivedAt,
      'raw_sms': raw,
    };

AccountStatement statementOf({
  List<Map<String, dynamic>> rows = const <Map<String, dynamic>>[],
  List<StatementMonth> months = const <StatementMonth>[],
  StatementMonth? month,
  double balance = 0,
  String accountType = 'credit_card',
}) =>
    AccountStatement(
      account: <String, dynamic>{
        'id': 1,
        'bank_name': 'البنك التجاري الدولي - CIB',
        'account_type': accountType,
        'last4': '6520',
        'balance': balance,
      },
      month: month,
      rows: rows,
      months: months,
    );

Future<void> pumpStatement(
  WidgetTester tester,
  Future<AccountStatement> Function(StatementMonth? month) load,
) async {
  await tester.pumpWidget(MaterialApp(home: AccountStatementScreen(load: load)));
  await tester.pumpAndSettle();
}

String moneyOf(WidgetTester tester, String key) =>
    tester.widget<MoneyText>(find.byKey(Key(key))).data;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(isolateTestDatabases);
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  group('الكشف على قاعدة حقيقية', () {
    late DatabaseService db;
    late int cib;
    late int nbe;

    setUp(() async {
      db = await DatabaseService.openForTesting();
      await db.createAccount(
        bankName: 'البنك التجاري الدولي - CIB',
        accountType: 'credit_card',
        last4: '6520',
        initialBalance: 0,
      );
      await db.createAccount(
        bankName: 'البنك الأهلي المصري - NBE',
        accountType: 'bank_account',
        last4: '4512',
        initialBalance: 0,
      );
      final List<Map<String, dynamic>> accounts = await db.getAccounts();
      cib = accounts.firstWhere((Map<String, dynamic> a) =>
          a['bank_name'].toString().contains('CIB'))['id'] as int;
      nbe = accounts.firstWhere((Map<String, dynamic> a) =>
          a['bank_name'].toString().contains('NBE'))['id'] as int;

      await db.processIncomingSms('CIB', kCibIncome,
          receivedAt: DateTime(2026, 10, 13, 10, 42));
      await db.processIncomingSms('CIB', kCibNetflix,
          receivedAt: DateTime(2026, 8, 25, 22, 14));
      await db.processIncomingSms('CIB', kCibAmazon,
          receivedAt: DateTime(2026, 7, 29, 10, 46));
      await db.processIncomingSms('NBE', kNbeApple,
          receivedAt: DateTime(2026, 7, 16, 14, 17));
    });

    tearDown(() async {
      await db.closeForTesting();
    });

    Future<AccountStatement> load({StatementMonth? month}) async =>
        loadAccountStatement(await db.database, accountId: cib, month: month);

    test('الكشف بياخد حركات الحساب بس، والدخل والمصروف صح', () async {
      final AccountStatement statement = await load();

      expect(statement.count, 3, reason: 'رسالة الأهلي مش على حساب CIB');
      expect(statement.income, closeTo(5564.74, 0.001));
      expect(statement.expense, closeTo(2153.10 + 98.27, 0.001));
      expect(statement.net, closeTo(5564.74 - 2251.37, 0.001));
      expect(
        statement.rows.map((Map<String, dynamic> r) => r['account_id']),
        everyElement(cib),
      );
      // الرصيد في الرأس هو رصيد الحساب المخزّن نفسه، مش مجموع الحركات:
      // كارت الائتمان رقمه مديونية، ومجموع الحركات رقم تاني خالص.
      final List<Map<String, dynamic>> accounts = await db.getAccounts();
      final double stored = (accounts.firstWhere(
              (Map<String, dynamic> a) => a['id'] == cib)['balance'] as num)
          .toDouble();
      expect(statement.balance, closeTo(stored, 0.001));
      expect(statement.balanceLabel, 'رصيد دائن على الكارت',
          reason: 'رصيد الكارت بقى سالب، يعني له فلوس على البنك — والكارت في '
              'الرئيسية بيسمّي الحالة دي بنفس الاسم');
      expect(statement.balance, isNot(closeTo(statement.net, 0.001)),
          reason: 'مجموع الحركات مش رصيد الحساب');
      expect(nbe, isNot(cib));
    });

    test('الحركات مرتبة بالأحدث الأول، وكل يوم في قسمه', () async {
      final AccountStatement statement = await load();
      final List<DateTime?> dates = statement.rows
          .map((Map<String, dynamic> r) => statementRowDay(r))
          .toList();

      expect(dates, <DateTime>[
        DateTime(2026, 10, 13),
        DateTime(2026, 8, 25),
        DateTime(2026, 7, 29),
      ]);
      expect(statement.days.length, 3);
      expect(statement.days.first.day, DateTime(2026, 10, 13));
      expect(statement.days.last.day, DateTime(2026, 7, 29));
      expect(statement.days.first.income, closeTo(5564.74, 0.001));
      expect(statement.days.first.expense, 0);
      expect(statement.days[1].expense, closeTo(98.27, 0.001));
    });

    test('فلتر الشهر بيفلتر في القاعدة، والشهور المتاحة للحساب بس', () async {
      final AccountStatement july = await load(month: const StatementMonth(2026, 7));

      expect(july.count, 1);
      expect(july.income, 0);
      expect(july.expense, closeTo(2153.10, 0.001));
      expect(july.days.single.day, DateTime(2026, 7, 29));

      final AccountStatement all = await load();
      expect(all.months, <StatementMonth>[
        const StatementMonth(2026, 10),
        const StatementMonth(2026, 8),
        const StatementMonth(2026, 7),
      ]);
      expect(all.months.map((StatementMonth m) => m.label).toList(),
          <String>['أكتوبر 2026', 'أغسطس 2026', 'يوليو 2026']);
    });

    test('حساب لسه مالهوش حركات: كشف فاضي بأصفار، ومفيش شهور', () async {
      await db.createAccount(
        bankName: 'بنك قطر الوطني الأهلي - QNB',
        accountType: 'bank_account',
        last4: '3321',
        initialBalance: 500,
      );
      final Map<String, dynamic> qnb = (await db.getAccounts()).firstWhere(
          (Map<String, dynamic> a) => a['last4'] == '3321');
      final AccountStatement empty = await loadAccountStatement(
          await db.database,
          accountId: qnb['id'] as int);

      expect(empty.isEmpty, isTrue);
      expect(empty.count, 0);
      expect(empty.income, 0);
      expect(empty.expense, 0);
      expect(empty.net, 0);
      expect(empty.months, isEmpty);
      expect(empty.balance, 500, reason: 'رصيد البداية اللي المستخدم دخّله');
    });

    test('معاملة اتربطت بالحساب بعدين بتظهر في كشفه', () async {
      await db.processIncomingSms('CIB', kOwnTransfer,
          receivedAt: DateTime(2026, 8, 20, 12));
      final Map<String, dynamic> stored = (await db.getTransactions()).firstWhere(
          (Map<String, dynamic> t) =>
              (t['raw_sms'] ?? '').toString().contains('حسابك الآخر'));
      expect(stored['account_id'], isNull,
          reason: 'الرسالة بتسمّي حسابين، فالمطابقة بتسيبها للمستخدم');

      await db.updateTransactionFields(stored['id'] as int, accountId: cib);

      final AccountStatement statement = await load();
      expect(statement.count, 4);
      // التحويل بين حساباته مش دخل ولا مصروف، مهما كان نوع الصف.
      expect(statement.income, closeTo(5564.74, 0.001));
      expect(statement.expense, closeTo(2251.37, 0.001));
      expect(statement.transferCount, 1);
      expect(statement.transferTotal, closeTo(700, 0.001));
    });
  });

  group('شاشة الكشف', () {
    test('اسم رقم الرأس بيتبع نوع الحساب زي الكارت في الرئيسية', () {
      expect(statementOf(balance: 1000).balanceLabel, 'المستحق على الكارت');
      expect(statementOf(balance: -50).balanceLabel, 'رصيد دائن على الكارت');
      expect(statementOf(balance: 1000, accountType: 'bank_account').balanceLabel,
          'رصيد الحساب');
      expect(statementOf(balance: 1000, accountType: 'wallet').balanceLabel,
          'رصيد الحساب');
      expect(
        AccountStatement(
          account: <String, dynamic>{
            'id': 1,
            'bank_name': 'CIB',
            'account_type': 'credit_card',
            'last4': '6520',
            'balance': 48000,
            'legacy_available': 1,
          },
          month: null,
          rows: const <Map<String, dynamic>>[],
          months: const <StatementMonth>[],
        ).balanceLabel,
        'الحد الائتماني المتاح',
        reason: 'كارت جاي من إصدار قديم رقمه حد متاح مش مديونية',
      );
    });
    testWidgets('بتعرض الدخل والمصروف والصافي والأيام بالترتيب', (
      WidgetTester tester,
    ) async {
      final AccountStatement statement = statementOf(
        balance: 3313.37,
        months: const <StatementMonth>[
          StatementMonth(2026, 10),
          StatementMonth(2026, 8),
          StatementMonth(2026, 7),
        ],
        rows: <Map<String, dynamic>>[
          tx(
              id: 3,
              title: 'إيداع من MOHAMED SAMIR',
              amount: 5564.74,
              type: 'credit',
              category: 'salary',
              receivedAt: '2026-10-13T10:42:32+0200'),
          tx(
              id: 2,
              title: 'NETFLIX.COM',
              amount: 98.27,
              type: 'debit',
              receivedAt: '2026-08-25T22:14:29+0200'),
          tx(
              id: 1,
              title: 'AMAZON.EG',
              amount: 2153.10,
              type: 'debit',
              receivedAt: '2026-07-29T10:46:49+0200'),
        ],
      );
      await pumpStatement(tester, (StatementMonth? month) async => statement);

      expect(moneyOf(tester, 'statement-income'), '5,564.74 ج.م');
      expect(moneyOf(tester, 'statement-expense'), '2,251.37 ج.م');
      expect(moneyOf(tester, 'statement-net'), '+3,313.37 ج.م');
      expect(moneyOf(tester, 'statement-balance'), '3,313.37 ج.م');
      // عنوان اليوم بيكتب مبلغه بنفس عُرف الصف اللي تحته: + للدخل و- للمصروف،
      // والمبلغ نص LTR لوحده عشان «ج.م» ما تسبقش الرقم.
      expect(find.text('+5,564.74 ج.م'), findsNWidgets(2),
          reason: 'صف الإيداع وعنوان يومه');
      expect(find.text('-2,153.10 ج.م'), findsNWidgets(2));
      expect(find.byKey(const Key('statement-reconcile-note')), findsOneWidget);
      expect(find.text('13 أكتوبر 2026'), findsOneWidget);
      expect(find.text('25 أغسطس 2026'), findsOneWidget);
      expect(find.text('29 يوليو 2026'), findsOneWidget);

      final double october = tester
          .getTopLeft(find.byKey(const Key('statement-day-2026-10-13')))
          .dy;
      final double august = tester
          .getTopLeft(find.byKey(const Key('statement-day-2026-08-25')))
          .dy;
      final double july = tester
          .getTopLeft(find.byKey(const Key('statement-day-2026-07-29')))
          .dy;
      expect(october, lessThan(august));
      expect(august, lessThan(july));
    });

    testWidgets('الفلتر بالشهر بينادي التحميل بالشهر وبس', (
      WidgetTester tester,
    ) async {
      final AccountStatement all = statementOf(
        months: const <StatementMonth>[
          StatementMonth(2026, 10),
          StatementMonth(2026, 8),
        ],
        rows: <Map<String, dynamic>>[
          tx(
              id: 2,
              title: 'NETFLIX.COM',
              amount: 98.27,
              type: 'debit',
              receivedAt: '2026-08-25T22:14:29+0200'),
          tx(
              id: 1,
              title: 'إيداع',
              amount: 5564.74,
              type: 'credit',
              receivedAt: '2026-10-13T10:42:32+0200'),
        ],
      );
      final AccountStatement august = statementOf(
        month: const StatementMonth(2026, 8),
        months: all.months,
        rows: <Map<String, dynamic>>[all.rows[0]],
      );
      final List<StatementMonth?> requested = <StatementMonth?>[];
      await pumpStatement(tester, (StatementMonth? month) async {
        requested.add(month);
        return month == null ? all : august;
      });

      expect(requested, <StatementMonth?>[null]);
      await tester.tap(find.byKey(const Key('statement-month-2026-08')));
      await tester.pumpAndSettle();

      expect(requested.last, const StatementMonth(2026, 8));
      expect(moneyOf(tester, 'statement-income'), '0.00 ج.م');
      expect(moneyOf(tester, 'statement-expense'), '98.27 ج.م');
      expect(find.text('13 أكتوبر 2026'), findsNothing);
    });

    testWidgets('شريط الشهور بيتزحلق: المختار كامل من أول فتحة، والباقي بيسحب', (
      WidgetTester tester,
    ) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      final AccountStatement statement = statementOf(
        months: const <StatementMonth>[
          StatementMonth(2026, 12),
          StatementMonth(2026, 10),
          StatementMonth(2026, 9),
          StatementMonth(2026, 8),
          StatementMonth(2026, 7),
        ],
      );
      await pumpStatement(tester, (StatementMonth? month) async => statement);

      final double width = tester.view.physicalSize.width /
          tester.view.devicePixelRatio;
      final Rect selected =
          tester.getRect(find.byKey(const Key('statement-month-all')));
      expect(selected.left, greaterThanOrEqualTo(-0.5),
          reason: 'المختار كامل من أول فتحة، مش مقصوص على الحد');
      expect(selected.right, lessThanOrEqualTo(width + 0.5));

      final Finder last = find.byKey(const Key('statement-month-2026-07'));
      expect(tester.getRect(last).right, lessThan(0),
          reason: 'الشهور الأقدم بره الشاشة، والشريط بيتزحلق ليها');
      final ScrollableState strip = tester.state<ScrollableState>(find
          .ancestor(
              of: find.byKey(const Key('statement-month-all')),
              matching: find.byType(Scrollable))
          .first);
      expect(strip.position.maxScrollExtent, greaterThan(0),
          reason: 'الشريط أطول من الشاشة، فهو بيتزحلق مش مقصوص وخلاص');
      strip.position.jumpTo(strip.position.maxScrollExtent);
      await tester.pumpAndSettle();
      expect(tester.getRect(last).right, greaterThan(0),
          reason: 'آخر الشهور بتوصل له بالسحب');
    });

    testWidgets('حساب مالهوش حركات: بيقول إنه لسه، ومش بيوعد بحركة', (
      WidgetTester tester,
    ) async {
      await pumpStatement(tester, (StatementMonth? month) async => statementOf());

      expect(find.text('مفيش حركات على الحساب ده لسه'), findsOneWidget);
      expect(find.byKey(const Key('statement-month-all')), findsNothing,
          reason: 'مفيش شهور يختار منها');
      expect(moneyOf(tester, 'statement-income'), '0.00 ج.م');
      expect(moneyOf(tester, 'statement-expense'), '0.00 ج.م');
    });

    testWidgets('شهر فاضي وحركات في شهر تاني: زرار يرجّع لكل الشهور', (
      WidgetTester tester,
    ) async {
      final AccountStatement emptyMonth = statementOf(
        month: const StatementMonth(2026, 9),
        months: const <StatementMonth>[StatementMonth(2026, 8)],
      );
      final AccountStatement all = statementOf(
        months: const <StatementMonth>[StatementMonth(2026, 8)],
        rows: <Map<String, dynamic>>[
          tx(
              id: 1,
              title: 'NETFLIX.COM',
              amount: 98.27,
              type: 'debit',
              receivedAt: '2026-08-25T22:14:29+0200'),
        ],
      );
      await pumpStatement(
          tester, (StatementMonth? month) async => month == null ? all : emptyMonth);
      await tester.tap(find.byKey(const Key('statement-month-2026-08')));
      await tester.pumpAndSettle();

      expect(find.text('مفيش حركات في سبتمبر 2026'), findsOneWidget);
      expect(find.byKey(const Key('statement-empty')), findsOneWidget);

      await tester.tap(find.byKey(const Key('statement-empty-show-all')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('statement-empty')), findsNothing);
      expect(find.text('NETFLIX.COM'), findsOneWidget);
    });

    testWidgets('التحويل بين حساباته بيتعدّ ومش بيدخل في الدخل ولا المصروف', (
      WidgetTester tester,
    ) async {
      final AccountStatement statement = statementOf(
        rows: <Map<String, dynamic>>[
          tx(
              id: 2,
              title: 'تحويل إلى حسابك الآخر',
              amount: 700,
              type: 'transfer',
              receivedAt: '2026-08-20T12:00:00+0200'),
          tx(
              id: 1,
              title: 'AMAZON.EG',
              amount: 2153.10,
              type: 'debit',
              receivedAt: '2026-07-29T10:46:49+0200'),
        ],
      );
      await pumpStatement(tester, (StatementMonth? month) async => statement);

      expect(moneyOf(tester, 'statement-income'), '0.00 ج.م');
      expect(moneyOf(tester, 'statement-expense'), '2,153.10 ج.م');
      expect(find.byKey(const Key('statement-transfer-note')), findsOneWidget);
      expect(find.text('تحويل بين حساباتك'), findsOneWidget);
    });
  });
}
