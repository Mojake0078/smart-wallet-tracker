// الشاشات التلاتة: اللي بتعرضه، والحالتين اللي لازم يبانوا صح — مفيش بيانات،
// ومفيش حسابات. الصفر لازم يبقى صفر باين، مش شاشة فاضية بتقول «استنى».
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/analytics_tools.dart';
import 'package:smart_bank_tracker_egypt/commitments.dart';
import 'package:smart_bank_tracker_egypt/instalments.dart';
import 'package:smart_bank_tracker_egypt/money_format.dart';

final DateTime _now = DateTime(2026, 12, 14);

InstalmentPlan _plan({
  int id = 1,
  String name = 'فاليو — أجهزة منزلية',
  double monthly = 1250,
  int count = 18,
  int paid = 6,
  DateTime? start,
}) => InstalmentPlan(
  id: id,
  providerName: name,
  providerMark: 'V',
  monthlyAmount: monthly,
  instalmentCount: count,
  paidCount: paid,
  startDate: start ?? DateTime(2026, 6, 10),
  purchasePrice: monthly * count,
);

Map<String, dynamic> _sub({int id = 1, String label = 'NETFLIX'}) =>
    <String, dynamic>{
      'id': id,
      'label': label,
      'amount': 250.0,
      'next_due_at': '2026-12-20T00:00:00.000',
      'billing_day': 20,
      'cadence_days': 30,
      'enabled': 1,
      'merchant_key': label,
    };

List<Map<String, dynamic>> _accounts() => <Map<String, dynamic>>[
  <String, dynamic>{'id': 1, 'balance': 10000.0, 'closed_at': null},
];

List<Map<String, dynamic>> _txs() => <Map<String, dynamic>>[
  <String, dynamic>{
    'title': 'CARREFOUR',
    'type': 'debit',
    'amount': 300.0,
    'received_at': '2026-12-09T10:00:00.000',
    'created_at': '2026-12-09T10:00:00.000',
    'category': 'food',
  },
];

Widget _wrap(Widget child, {bool dark = true}) => MaterialApp(
  theme: dark ? ThemeData.dark() : ThemeData.light(),
  home: child,
);

void _phone(WidgetTester tester) {
  tester.view.physicalSize = const Size(1080, 2400);
  tester.view.devicePixelRatio = 2.0;
  addTearDown(tester.view.reset);
}

void main() {
  testWidgets('قسم التحليلات بيعرض التلات أدوات بأرقامها', (
    WidgetTester tester,
  ) async {
    _phone(tester);
    int opened = 0;
    await tester.pumpWidget(
      _wrap(
        Directionality(
          textDirection: TextDirection.rtl,
          child: Scaffold(
            body: ListView(
              children: <Widget>[
                CommitmentsSection(
                  plans: <InstalmentPlan>[_plan()],
                  subscriptions: <Map<String, dynamic>>[_sub()],
                  accounts: _accounts(),
                  transactions: _txs(),
                  now: _now,
                  onOpenBills: () => opened++,
                  onOpenForecast: () => opened++,
                  onOpenCalendar: () => opened++,
                ),
              ],
            ),
          ),
        ),
      ),
    );

    expect(find.byKey(const Key('commitments-section')), findsOneWidget);
    expect(find.text('الفواتير والاشتراكات'), findsOneWidget);
    expect(find.text('توقع رصيدك'), findsOneWidget);
    expect(find.text('تقويم الالتزامات'), findsOneWidget);
    // الالتزام الجاي: قسط 10/12 (متأخر) و10/1، واشتراك 20/12 → ٣ استحقاقات.
    expect(find.textContaining('3 استحقاقات'), findsOneWidget);
    // الرصيد 10,000 − (1250×2 + 250) − (300/6 في اليوم × 30) = 5,750.
    expect(find.textContaining('5,750'), findsOneWidget);

    await tester.tap(find.byKey(const Key('open-bills')));
    await tester.pump();
    expect(opened, 1);
  });

  testWidgets('صفحة الفواتير: الإجمالي الشهري والقايمة', (
    WidgetTester tester,
  ) async {
    _phone(tester);
    await tester.pumpWidget(
      _wrap(
        BillsPage(
          plans: <InstalmentPlan>[_plan()],
          subscriptions: <Map<String, dynamic>>[_sub()],
          onOpenSubscriptions: () {},
          now: _now,
        ),
      ),
    );

    expect(find.text('الفواتير والاشتراكات'), findsOneWidget);
    expect(find.text(formatMoney(1500, decimals: false)), findsOneWidget);
    expect(find.byKey(const Key('bills-list')), findsOneWidget);
    expect(find.textContaining('فاليو'), findsWidgets);
    expect(find.textContaining('متأخر'), findsWidgets);
  });

  testWidgets('صفحة الفواتير: مفيش التزامات = رسالة، مش شاشة فاضية', (
    WidgetTester tester,
  ) async {
    _phone(tester);
    await tester.pumpWidget(
      _wrap(
        BillsPage(
          plans: const <InstalmentPlan>[],
          subscriptions: const <Map<String, dynamic>>[],
          onOpenSubscriptions: () {},
          now: _now,
        ),
      ),
    );
    expect(find.byKey(const Key('bills-empty')), findsOneWidget);
    expect(find.byKey(const Key('bills-list')), findsNothing);
    expect(find.text(formatMoney(0, decimals: false)), findsWidgets);
  });

  testWidgets('صفحة التوقع: الرقم وتحته كل أساسه', (WidgetTester tester) async {
    _phone(tester);
    await tester.pumpWidget(
      _wrap(
        BalanceForecastPage(
          accounts: _accounts(),
          transactions: _txs(),
          plans: <InstalmentPlan>[_plan()],
          subscriptions: <Map<String, dynamic>>[_sub()],
          now: _now,
        ),
      ),
    );

    final BalanceForecast f = forecastBalance(
      accounts: _accounts(),
      transactions: _txs(),
      plans: <InstalmentPlan>[_plan()],
      subscriptions: <Map<String, dynamic>>[_sub()],
      now: _now,
    );
    expect(find.byKey(const Key('forecast-projected')), findsOneWidget);
    expect(
      find.text(formatMoney(f.projected, decimals: false)),
      findsOneWidget,
    );
    expect(find.byKey(const Key('forecast-basis-balance')), findsOneWidget);
    expect(find.byKey(const Key('forecast-basis-commitments')), findsOneWidget);
    expect(find.byKey(const Key('forecast-basis-variable')), findsOneWidget);
    expect(find.byKey(const Key('forecast-basis-income')), findsOneWidget);
    // الافتراضات مكتوبة، مش مخبّية: الأساس في سطر واحد لكل رقم.
    expect(find.textContaining('في اليوم × 30 يوم'), findsOneWidget);
    expect(find.byKey(const Key('forecast-caveat')), findsOneWidget);
  });

  testWidgets('صفحة التوقع: من غير حسابات بتقول كده بدل ما تطلع رقم', (
    WidgetTester tester,
  ) async {
    _phone(tester);
    await tester.pumpWidget(
      _wrap(
        BalanceForecastPage(
          accounts: const <Map<String, dynamic>>[],
          transactions: _txs(),
          plans: const <InstalmentPlan>[],
          subscriptions: const <Map<String, dynamic>>[],
          now: _now,
        ),
      ),
    );
    expect(find.byKey(const Key('forecast-no-accounts')), findsOneWidget);
    expect(find.text('—'), findsOneWidget);
  });

  testWidgets(
    'صفحة التوقع: من غير صرف مسجّل بتقول إن المتوسط صفر لغياب البيانات',
    (WidgetTester tester) async {
      _phone(tester);
      await tester.pumpWidget(
        _wrap(
          BalanceForecastPage(
            accounts: _accounts(),
            transactions: const <Map<String, dynamic>>[],
            plans: const <InstalmentPlan>[],
            subscriptions: const <Map<String, dynamic>>[],
            now: _now,
          ),
        ),
      );
      expect(find.byKey(const Key('forecast-no-history')), findsOneWidget);
      expect(
        find.byKey(const Key('forecast-without-variable')),
        findsOneWidget,
      );
    },
  );

  testWidgets('التقويم: الشهر، واليوم اللي عليه استحقاق، والتنقّل', (
    WidgetTester tester,
  ) async {
    _phone(tester);
    await tester.pumpWidget(
      _wrap(
        CommitmentsCalendarPage(
          plans: <InstalmentPlan>[_plan()],
          subscriptions: <Map<String, dynamic>>[_sub()],
          now: _now,
        ),
      ),
    );

    expect(find.byKey(const Key('calendar-month-label')), findsOneWidget);
    expect(find.text('ديسمبر 2026'), findsOneWidget);
    // مفتاح الألوان مكتوب، والمتأخر مذكور بسطر أحمر.
    expect(find.byKey(const Key('calendar-legend')), findsOneWidget);
    expect(find.textContaining('الأحمر: متأخر'), findsOneWidget);
    expect(find.byKey(const Key('calendar-late-note')), findsOneWidget);
    // 10/12 قسط و20/12 اشتراك.
    expect(find.byKey(const Key('calendar-day-2026-12-10')), findsOneWidget);
    expect(find.byKey(const Key('calendar-day-2026-12-20')), findsOneWidget);
    expect(find.textContaining('استحقاقين'), findsOneWidget);

    await tester.tap(find.byKey(const Key('calendar-day-2026-12-20')));
    await tester.pump();
    expect(find.text('استحقاقات 20/12/2026'), findsOneWidget);
    expect(find.textContaining('NETFLIX'), findsOneWidget);
    expect(find.textContaining('فاليو'), findsNothing);

    await tester.tap(find.byKey(const Key('calendar-next')));
    await tester.pump();
    expect(find.text('يناير 2027'), findsOneWidget);
    // يناير فيه قسط واحد (10/1) واشتراك واحد (20/1) → استحقاقين.
    expect(find.textContaining('استحقاقين'), findsOneWidget);
  });

  testWidgets('التقويم: المتأخر من شهر فات بيبان على خلية النهاردة', (
    WidgetTester tester,
  ) async {
    _phone(tester);
    // خطة بدأت 5/11 ومدفعتش حاجة: قسط 5/11 متأخر وفي شهر فات، وقسط 5/12 جاي.
    await tester.pumpWidget(
      _wrap(
        CommitmentsCalendarPage(
          plans: <InstalmentPlan>[
            _plan(
              start: DateTime(2026, 11, 5),
              paid: 0,
              count: 12,
              monthly: 900,
            ),
          ],
          subscriptions: const <Map<String, dynamic>>[],
          now: _now,
        ),
      ),
    );

    // الشهر المعروض ديسمبر: القسط الجاي 5/12 بس، والمتأخر مذكور في سطر أحمر.
    expect(find.textContaining('استحقاق واحد'), findsOneWidget);
    expect(find.byKey(const Key('calendar-late-note')), findsOneWidget);
    expect(find.textContaining('900'), findsWidgets);

    // وخلية النهاردة (14) شايلة علامته، والضغط عليها بيعرضه بتأخيره.
    await tester.tap(find.byKey(const Key('calendar-day-2026-12-14')));
    await tester.pump();
    expect(find.text('استحقاقات 14/12/2026'), findsOneWidget);
    expect(find.textContaining('متأخر'), findsWidgets);
    // قسط 5/11 وقسط 5/12 الاتنين فاتوا قبل النهاردة، فالاتنين على خلية النهاردة.
    expect(find.textContaining('فاليو'), findsNWidgets(2));
  });

  testWidgets('التقويم: شهر مفيهوش استحقاق بيقول صفر، مش بيحمّل', (
    WidgetTester tester,
  ) async {
    _phone(tester);
    await tester.pumpWidget(
      _wrap(
        CommitmentsCalendarPage(
          plans: const <InstalmentPlan>[],
          subscriptions: const <Map<String, dynamic>>[],
          now: _now,
        ),
      ),
    );
    expect(find.byKey(const Key('calendar-empty')), findsOneWidget);
    expect(find.textContaining('مفيش استحقاق في الشهر ده'), findsOneWidget);
    // مفيش متأخر، فالسطر الأحمر مش موجود ومفتاح الألوان بيشرح اللونين بس.
    expect(find.byKey(const Key('calendar-late-note')), findsNothing);
    expect(find.textContaining('الأحمر'), findsNothing);
  });
}
