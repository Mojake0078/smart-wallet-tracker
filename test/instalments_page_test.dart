// الشاشات: اللي المواصفة بتقوله صريح بس — الأرقام المشتقة، والمعاينة،
// والحالتين اللي سايباهم مفتوحين (٨.٦ و٨.٧) بيتعرضوا زي ما هما.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/instalments.dart';
import 'package:smart_bank_tracker_egypt/instalments_page.dart';

InstalmentPlan _plan({
  int id = 1,
  String name = 'فاليو — أجهزة منزلية',
  double monthly = 1250,
  int count = 18,
  int paid = 7,
}) => InstalmentPlan(
  id: id,
  providerName: name,
  providerMark: 'V',
  monthlyAmount: monthly,
  instalmentCount: count,
  paidCount: paid,
  startDate: DateTime(2026, 6, 10),
  purchasePrice: 22500,
  downPayment: 2500,
  colorIndex: id - 1,
);

Widget _wrap(Widget child) => MaterialApp(home: child, theme: ThemeData.dark());

/// شاشة بحجم تليفون حقيقي: صفحة التفاصيل أطول من مقاس الاختبار الافتراضي،
/// وقسم سجل الدفعات كان بره الشاشة فمابيتشيّدش أصلاً.
void _phoneSize(WidgetTester tester) {
  tester.view.physicalSize = const Size(1600, 2400);
  tester.view.devicePixelRatio = 2.0;
  addTearDown(tester.view.reset);
}

Widget _page(List<InstalmentPlan> plans) => _wrap(
  InstalmentsPage(
    plans: plans,
    subscriptions: const <InstSubscription>[],
    onReload: () async => plans,
    onRecordPayment: (int id) async => true,
    onSetPlanReminder: (int id, bool enabled) async {},
    onSetSubscriptionEnabled: (int id, bool enabled) async {},
    onAddPlan: (NewPlanRequest request) async {},
    loadPayments: (int id) async => <Map<String, dynamic>>[],
  ),
);

void main() {
  testWidgets('the page shows the monthly total, the plan and its next due', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      _page(<InstalmentPlan>[
        _plan(),
        _plan(
          id: 2,
          name: 'CIB — تقسيط مشتريات',
          monthly: 1600,
          count: 12,
          paid: 4,
        ),
      ]),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('inst-total-monthly')), findsOneWidget);
    expect(find.text('2,850'), findsWidgets); // 1,250 + 1,600
    expect(find.text('2 قسطان نشطان'), findsOneWidget);
    expect(find.byKey(const Key('inst-plan-1')), findsOneWidget);
    expect(find.byKey(const Key('inst-plan-2')), findsOneWidget);
    expect(find.text('7 من 18'), findsOneWidget);
    expect(find.byKey(const Key('inst-next-due')), findsOneWidget);
  });

  testWidgets('a plan that has nothing left is shown as the open state (8.3)', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      _page(<InstalmentPlan>[
        _plan(),
        _plan(id: 2, name: 'Sympl — ملابس', monthly: 500, count: 6, paid: 6),
      ]),
    );
    await tester.pumpAndSettle();

    // الإجمالي من الخطة اللي لسه شغالة بس.
    expect(find.text('1,250'), findsWidgets);
    expect(find.text('1 قسط نشط'), findsOneWidget);
    expect(find.byKey(const Key('inst-finished-open')), findsOneWidget);
  });

  testWidgets(
    'the detail page says the history is an open state when empty (8.6)',
    (WidgetTester tester) async {
      _phoneSize(tester);
      await tester.pumpWidget(
        _wrap(
          PlanDetailPage(
            plan: _plan(paid: 0),
            loadPayments: (int id) async => <Map<String, dynamic>>[],
            onRecordPayment: (int id) async => true,
            onSetReminder: (int id, bool enabled) async {},
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('inst-detail-no-payments')), findsOneWidget);
      expect(find.text('سجّل دفعة (1 من 18)'), findsOneWidget);
    },
  );

  testWidgets('the detail page lists a recorded payment', (
    WidgetTester tester,
  ) async {
    _phoneSize(tester);
    await tester.pumpWidget(
      _wrap(
        PlanDetailPage(
          plan: _plan(paid: 1),
          loadPayments: (int id) async => <Map<String, dynamic>>[
            <String, dynamic>{
              'instalment_index': 1,
              'paid_at': DateTime(2026, 6, 10).toIso8601String(),
              'amount': 1250.0,
            },
          ],
          onRecordPayment: (int id) async => true,
          onSetReminder: (int id, bool enabled) async {},
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('inst-detail-no-payments')), findsNothing);
    expect(find.text('1 من 18'), findsOneWidget);
  });

  testWidgets('add plan: the instalment and the months are all it needs', (
    WidgetTester tester,
  ) async {
    _phoneSize(tester);
    await tester.pumpWidget(
      _wrap(AddPlanPage(onSave: (NewPlanRequest request) async {})),
    );
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('inst-add-amount')), '1875');
    await tester.pumpAndSettle();

    expect(find.text('1,875'), findsWidgets);
    expect(find.byKey(const Key('inst-add-total')), findsOneWidget);
    final TextButton save = tester.widget<TextButton>(
      find.byKey(const Key('inst-add-save')),
    );
    expect(save.onPressed, isNotNull);
  });

  testWidgets('add plan: the lit tile follows the tap', (
    WidgetTester tester,
  ) async {
    _phoneSize(tester);
    await tester.pumpWidget(
      _wrap(AddPlanPage(onSave: (NewPlanRequest request) async {})),
    );
    await tester.pumpAndSettle();

    Color? iconColor(String mode) => tester
        .widget<Icon>(
          find.descendant(
            of: find.byKey(Key('inst-mode-$mode')),
            matching: find.byType(Icon),
          ),
        )
        .color;

    // البداية: «القسط والعدد» هي المضاءة.
    expect(iconColor('monthly'), InstTokens.green);
    expect(iconColor('financed'), isNot(InstTokens.green));

    await tester.tap(find.byKey(const Key('inst-mode-financed')));
    await tester.pumpAndSettle();

    // بعد اللمسة: الإضاءة اتنقلت، والنموذج بقى طريقة الفائدة.
    expect(iconColor('financed'), InstTokens.green);
    expect(iconColor('monthly'), isNot(InstTokens.green));
    expect(find.byKey(const Key('inst-add-rate')), findsOneWidget);
  });

  testWidgets('add plan: the monthly mode never talks about a rate', (
    WidgetTester tester,
  ) async {
    _phoneSize(tester);
    await tester.pumpWidget(
      _wrap(AddPlanPage(onSave: (NewPlanRequest request) async {})),
    );
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('inst-add-amount')), '1875');
    await tester.pumpAndSettle();

    // القسط × العدد: مفيش سطر فايدة ومفيش كلام عن نسبة.
    expect(find.byKey(const Key('inst-add-interest')), findsNothing);
    expect(find.byKey(const Key('inst-add-no-rate')), findsNothing);
    expect(find.byKey(const Key('inst-add-total')), findsOneWidget);
  });

  testWidgets('add plan: the financed mode shows interest, total and the last '
      'instalment difference', (WidgetTester tester) async {
    _phoneSize(tester);
    await tester.pumpWidget(
      _wrap(AddPlanPage(onSave: (NewPlanRequest request) async {})),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('inst-mode-financed')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('inst-add-amount')), '10000');
    await tester.enterText(find.byKey(const Key('inst-add-rate')), '12');
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('inst-add-interest')), findsOneWidget);
    expect(find.byKey(const Key('inst-add-total')), findsOneWidget);
    expect(find.byKey(const Key('inst-add-last-diff')), findsOneWidget);
    final TextButton save = tester.widget<TextButton>(
      find.byKey(const Key('inst-add-save')),
    );
    expect(save.onPressed, isNotNull);
  });

  testWidgets('add plan: an empty rate is «مفيش نسبة»، مش ٠٪', (
    WidgetTester tester,
  ) async {
    NewPlanRequest? saved;
    _phoneSize(tester);
    await tester.pumpWidget(
      _wrap(
        AddPlanPage(onSave: (NewPlanRequest request) async => saved = request),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('inst-mode-financed')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('inst-add-amount')), '10000');
    await tester.pumpAndSettle();

    // الخانة فاضية: مفيش سطر فايدة، والتطبيق بيقول إن مفيش نسبة متسجلة.
    expect(find.byKey(const Key('inst-add-interest')), findsNothing);
    expect(find.byKey(const Key('inst-add-no-rate')), findsOneWidget);

    await tester.tap(find.byKey(const Key('inst-add-save')));
    await tester.pumpAndSettle();
    expect(saved, isNotNull);
    expect(saved!.ratePercent, isNull);
    expect(saved!.purchasePrice, 10000.0);
    expect(saved!.monthlyAmount, 833.33);
  });

  testWidgets('add plan: a typed 0% is a rate and it is saved as 0', (
    WidgetTester tester,
  ) async {
    NewPlanRequest? saved;
    _phoneSize(tester);
    await tester.pumpWidget(
      _wrap(
        AddPlanPage(onSave: (NewPlanRequest request) async => saved = request),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('inst-mode-financed')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('inst-add-amount')), '10000');
    await tester.enterText(find.byKey(const Key('inst-add-rate')), '0');
    await tester.pumpAndSettle();

    // الصفر نسبة مكتوبة: سطر الفايدة بيظهر بصفر، والإجمالي = المبلغ.
    expect(find.byKey(const Key('inst-add-interest')), findsOneWidget);
    expect(find.byKey(const Key('inst-add-no-rate')), findsNothing);

    await tester.tap(find.byKey(const Key('inst-add-save')));
    await tester.pumpAndSettle();
    expect(saved, isNotNull);
    expect(saved!.ratePercent, 0.0);
    expect(saved!.purchasePrice, 10000.0);
    expect(saved!.monthlyAmount, 833.33);
  });

  testWidgets('the home card is hidden while there are no plans (8.19)', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      _wrap(
        Scaffold(
          body: InstalmentsHomeCard(
            plans: const <InstalmentPlan>[],
            onTap: () {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('inst-home-card')), findsNothing);
  });

  testWidgets('the home card carries the same totals as the page', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      _wrap(
        Scaffold(
          body: InstalmentsHomeCard(
            plans: <InstalmentPlan>[_plan()],
            onTap: () {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('inst-home-card')), findsOneWidget);
    expect(find.byKey(const Key('inst-home-monthly')), findsOneWidget);
    expect(find.text('متبقي 13,750 ج.م'), findsOneWidget);
  });
}
