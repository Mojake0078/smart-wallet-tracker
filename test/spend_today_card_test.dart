// واجهة «تقدر تصرف النهاردة»: البلوك، والشيت اللي بيشرح الرقم، وحوار يوم
// المرتب، وصف الإعدادات.
//
// الحساب نفسه متختبر في money_truth_test.dart. اللي بيتّختبر هنا إن الشاشة
// بتعرض الرقم اللي الحساب طلعه، وبال كلامه، وإنها بتقول «مش عارف» بدل رقم لما
// الداتا ناقصة.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/app_theme.dart';
import 'package:smart_bank_tracker_egypt/instalments.dart';
import 'package:smart_bank_tracker_egypt/money_truth.dart';
import 'package:smart_bank_tracker_egypt/payday_dialog.dart';
import 'package:smart_bank_tracker_egypt/settings_page.dart';
import 'package:smart_bank_tracker_egypt/spend_today_card.dart';

Map<String, dynamic> _account({
  int id = 1,
  String type = 'bank_current',
  double balance = 10000,
}) =>
    <String, dynamic>{
      'id': id,
      'bank_name': 'CIB',
      'account_type': type,
      'last4': '1234',
      'balance': balance,
      'closed_at': null,
    };

Map<String, dynamic> _tx({double amount = 30, required String at}) =>
    <String, dynamic>{
      'title': 'CARREFOUR',
      'type': 'debit',
      'amount': amount,
      'received_at': at,
      'created_at': at,
      'category': 'food',
    };

/// نفس داتا الاختبارات: ١٢٬٠٠٠ كاش، ٣٠ جنيه صرف في اليوم، والتزامات ٧٥٠.
SpendToday _fullData() => spendToday(
      accounts: <Map<String, dynamic>>[
        _account(balance: 10000),
        _account(id: 2, type: 'wallet', balance: 2000),
      ],
      transactions: <Map<String, dynamic>>[
        for (int i = 29; i >= 0; i--)
          _tx(
            at: DateTime(2026, 12, 17)
                .subtract(Duration(days: i))
                .toIso8601String(),
          ),
      ],
      plans: <InstalmentPlan>[
        InstalmentPlan(
          id: 1,
          providerName: 'فاليو',
          providerMark: 'V',
          monthlyAmount: 500,
          instalmentCount: 12,
          paidCount: 11,
          startDate: DateTime(2026, 1, 20),
        ),
      ],
      subscriptions: <Map<String, dynamic>>[
        <String, dynamic>{
          'id': 1,
          'label': 'NETFLIX',
          'amount': 250,
          'next_due_at': null,
          'billing_day': 20,
          'cadence_days': 30,
          'enabled': 1,
          'merchant_key': 'netflix',
        },
      ],
      paydayDay: 25,
      now: DateTime(2026, 12, 17),
    );

Widget _host(Widget child, {bool dark = false}) => MaterialApp(
      theme: dark ? AppTheme.dark() : AppTheme.light(),
      home: Directionality(
        textDirection: TextDirection.rtl,
        child: Scaffold(body: SingleChildScrollView(child: child)),
      ),
    );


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
  group('بلوك الرئيسية', () {
    testWidgets('بيعرض الرقم، وباقي الأيام، واللي اتصرف من المعتاد',
        (WidgetTester tester) async {
      final SpendToday data = _fullData();
      await tester.pumpWidget(_host(SpendTodayCard(
        data: data,
        onExplain: () {},
      )));

      expect(find.text('تقدر تصرف النهاردة'), findsOneWidget);
      expect(find.text('1,380.00 ج.م'), findsOneWidget);
      expect(find.text('باقي 8 أيام'), findsOneWidget);
      expect(find.byKey(const Key('spend-today-bar')), findsOneWidget);
      expect(find.textContaining('اتصرف 690 ج.م من 900 ج.م معتاد'), findsOneWidget);
      expect(find.byKey(const Key('spend-today-gap')), findsNothing);
    });

    testWidgets('من غير يوم مرتب: العدّاد بيقول «لآخر الشهر»',
        (WidgetTester tester) async {
      final SpendToday data = spendToday(
        accounts: <Map<String, dynamic>>[_account()],
        transactions: <Map<String, dynamic>>[
          for (int i = 29; i >= 0; i--)
            _tx(
              at: DateTime(2026, 12, 17)
                  .subtract(Duration(days: i))
                  .toIso8601String(),
            ),
        ],
        plans: const <InstalmentPlan>[],
        subscriptions: const <Map<String, dynamic>>[],
        now: DateTime(2026, 12, 17),
      );
      await tester.pumpWidget(_host(SpendTodayCard(
        data: data,
        onExplain: () {},
      )));
      expect(find.text('باقي 15 يوم لآخر الشهر'), findsOneWidget);
    });

    testWidgets('داتا ناقصة: مفيش رقم، والسبب مكتوب',
        (WidgetTester tester) async {
      final SpendToday data = spendToday(
        accounts: const <Map<String, dynamic>>[],
        transactions: const <Map<String, dynamic>>[],
        plans: const <InstalmentPlan>[],
        subscriptions: const <Map<String, dynamic>>[],
        now: DateTime(2026, 12, 17),
      );
      await tester.pumpWidget(_host(SpendTodayCard(
        data: data,
        onExplain: () {},
      )));
      expect(find.byKey(const Key('spend-today-amount')), findsNothing);
      expect(find.byKey(const Key('spend-today-gap')), findsOneWidget);
      expect(find.textContaining('مفيش حساب مفتوح'), findsOneWidget);
      expect(find.textContaining('مفيش صرف مسجّل'), findsOneWidget);
    });

    testWidgets('الدوسة بتفتح الشيت', (WidgetTester tester) async {
      final SpendToday data = _fullData();
      await tester.pumpWidget(MaterialApp(
        theme: AppTheme.light(),
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: Scaffold(
            body: Builder(
              builder: (BuildContext context) => SpendTodayCard(
                data: data,
                monthEnd: monthEndProjection(
                  accounts: <Map<String, dynamic>>[_account()],
                  transactions: const <Map<String, dynamic>>[],
                  plans: const <InstalmentPlan>[],
                  subscriptions: const <Map<String, dynamic>>[],
                  now: DateTime(2026, 12, 17),
                ),
                onExplain: () => showSpendTodaySheet(
                  context,
                  data: data,
                  monthEnd: monthEndProjection(
                    accounts: <Map<String, dynamic>>[
                      _account(balance: 10000),
                      _account(id: 2, type: 'wallet', balance: 2000),
                    ],
                    transactions: const <Map<String, dynamic>>[],
                    plans: const <InstalmentPlan>[],
                    subscriptions: const <Map<String, dynamic>>[],
                    now: DateTime(2026, 12, 17),
                  ),
                ),
              ),
            ),
          ),
        ),
      ));
      await tester.tap(find.byKey(const Key('spend-today-card')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('spend-sheet')), findsOneWidget);
      expect(find.text('الرقم ده جاي منين'), findsOneWidget);
      expect(find.text('الكاش اللي في الحسابات'), findsOneWidget);
      expect(find.text('الالتزامات قبل المرتب'), findsOneWidget);
      expect(find.text('اللي فاضل من صرفك المعتاد'), findsOneWidget);
      expect(find.text('الفاضي للتوزيع'), findsOneWidget);
    });
  });

  group('شيت الشرح', () {
    testWidgets('كل مكوّن ظاهر، والقاعدة مكتوبة', (WidgetTester tester) async {
      final SpendToday data = _fullData();
      await tester.pumpWidget(_host(SpendTodaySheet(data: data)));
      await tester.pumpAndSettle();

      expect(find.text('12,000.00 ج.م'), findsOneWidget);
      expect(find.text('−750.00 ج.م'), findsOneWidget);
      expect(find.text('−210.00 ج.م'), findsOneWidget);
      expect(find.text('11,040.00 ج.م'), findsOneWidget);
      expect(find.byKey(const Key('spend-sheet-per-day')), findsOneWidget);
      expect(find.text('1,380.00 ج.م'), findsOneWidget);
      // الالتزامات بأسمائها.
      expect(find.textContaining('فاليو'), findsOneWidget);
      expect(find.textContaining('NETFLIX'), findsOneWidget);
    });

    testWidgets('لما الفاضي سالب: بيقول كده، والرقم صفر',
        (WidgetTester tester) async {
      final SpendToday data = spendToday(
        accounts: <Map<String, dynamic>>[_account(balance: 500)],
        transactions: <Map<String, dynamic>>[
          for (int i = 29; i >= 0; i--)
            _tx(
              at: DateTime(2026, 12, 17)
                  .subtract(Duration(days: i))
                  .toIso8601String(),
            ),
        ],
        plans: <InstalmentPlan>[
          InstalmentPlan(
            id: 1,
            providerName: 'فاليو',
            providerMark: 'V',
            monthlyAmount: 500,
            instalmentCount: 12,
            paidCount: 11,
            startDate: DateTime(2026, 1, 20),
          ),
        ],
        subscriptions: const <Map<String, dynamic>>[],
        paydayDay: 25,
        now: DateTime(2026, 12, 17),
      );
      await tester.pumpWidget(_host(SpendTodaySheet(data: data)));
      await tester.pumpAndSettle();
      expect(data.isShort, isTrue);
      expect(find.textContaining('أكبر من اللي في حسابك'), findsOneWidget);
    });
  });

  group('حوار يوم المرتب', () {
    Future<int?> open(WidgetTester tester, {int? initial}) async {
      int? result;
      await tester.pumpWidget(MaterialApp(
        theme: AppTheme.light(),
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: Builder(
            builder: (BuildContext context) => Scaffold(
              body: Center(
                child: ElevatedButton(
                  onPressed: () async {
                    result = await showDialog<int>(
                      context: context,
                      builder: (_) => PaydayDialog(initialDay: initial),
                    );
                  },
                  child: const Text('افتح'),
                ),
              ),
            ),
          ),
        ),
      ));
      await tester.tap(find.text('افتح'));
      await tester.pumpAndSettle();
      return result;
    }

    testWidgets('بيحفظ يوم من ١ لـ٣١', (WidgetTester tester) async {
      int? result;
      await tester.pumpWidget(MaterialApp(
        theme: AppTheme.light(),
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: Builder(
            builder: (BuildContext context) => Scaffold(
              body: Center(
                child: ElevatedButton(
                  onPressed: () async {
                    result = await showDialog<int>(
                      context: context,
                      builder: (_) => const PaydayDialog(initialDay: null),
                    );
                  },
                  child: const Text('افتح'),
                ),
              ),
            ),
          ),
        ),
      ));
      await tester.tap(find.text('افتح'));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('payday-dialog')), findsOneWidget);
      await tester.enterText(find.byKey(const Key('payday-field')), '25');
      await tester.tap(find.byKey(const Key('payday-save')));
      await tester.pumpAndSettle();
      expect(result, 25);
    });

    testWidgets('رقم برّه المدى ما بيتحفظش، والحوار بيقول ليه',
        (WidgetTester tester) async {
      await tester.pumpWidget(MaterialApp(
        theme: AppTheme.light(),
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: Builder(
            builder: (BuildContext context) => Scaffold(
              body: Center(
                child: ElevatedButton(
                  onPressed: () => showDialog<int>(
                    context: context,
                    builder: (_) => const PaydayDialog(initialDay: null),
                  ),
                  child: const Text('افتح'),
                ),
              ),
            ),
          ),
        ),
      ));
      await tester.tap(find.text('افتح'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const Key('payday-field')), '40');
      await tester.tap(find.byKey(const Key('payday-save')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('payday-dialog')), findsOneWidget);
      expect(find.textContaining('من ١ لـ٣١'), findsOneWidget);
    });

    testWidgets('مسح بيرجّع صفر = مفيش يوم محدد', (WidgetTester tester) async {
      int? result;
      await tester.pumpWidget(MaterialApp(
        theme: AppTheme.light(),
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: Builder(
            builder: (BuildContext context) => Scaffold(
              body: Center(
                child: ElevatedButton(
                  onPressed: () async {
                    result = await showDialog<int>(
                      context: context,
                      builder: (_) => const PaydayDialog(initialDay: 25),
                    );
                  },
                  child: const Text('افتح'),
                ),
              ),
            ),
          ),
        ),
      ));
      await tester.tap(find.text('افتح'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('payday-clear')));
      await tester.pumpAndSettle();
      expect(result, 0);
    });
  });

  group('صف الإعدادات', () {
    Widget settings({int? paydayDay}) => MaterialApp(
          theme: AppTheme.light(),
          home: Directionality(
            textDirection: TextDirection.rtl,
            child: SettingsPage(
              isDarkMode: false,
              onToggleTheme: () {},
              onBackupRestore: () {},
              onImportOldSms: () {},
              onSyncAccounts: () {},
              onContact: () {},
              onCrashLog: () {},
              paydayDay: paydayDay,
              onEditPayday: () {},
            ),
          ),
        );

    testWidgets('من غير يوم مرتب: الصف بيقول «مش محدد»',
        (WidgetTester tester) async {
      await tester.pumpWidget(settings());
      await tester.pumpAndSettle();
      final Finder row = find.byKey(const Key('settings-payday'));
      await _reveal(tester, row, 'settings-list');
      await tester.pumpAndSettle();
      expect(row, findsOneWidget);
      expect(
        find.text('مش محدد — الرقم بيتحسب على الشهر'),
        findsOneWidget,
      );
    });

    testWidgets('بيوم مرتب: الصف بيعرضه', (WidgetTester tester) async {
      await tester.pumpWidget(settings(paydayDay: 25));
      await tester.pumpAndSettle();
      await _reveal(tester, find.byKey(const Key('settings-payday')), 'settings-list');
      await tester.pumpAndSettle();
      expect(find.text('25 من كل شهر'), findsOneWidget);
    });
  });
}
