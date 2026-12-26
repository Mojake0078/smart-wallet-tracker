// قواعد الالتزامات والتوقع: أرقام بس، من غير واجهة.
//
// اللي بيتّختبر هنا هو اللي الشاشات بتعتمد عليه: مين مستحق وإمتى، ومبلغ آخر
// قسط، والمتأخر، ومتوسط الصرف، والرصيد المتوقع. أي رقم في الشاشة جاي من هنا،
// فلو الحساب غلط الشاشة هتكدب بثقة.
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/commitments.dart';
import 'package:smart_bank_tracker_egypt/instalments.dart';
import 'package:smart_bank_tracker_egypt/merchant_rules.dart';

InstalmentPlan _plan({
  int id = 1,
  String name = 'فاليو — أجهزة منزلية',
  double monthly = 1000,
  int count = 12,
  int paid = 5,
  DateTime? start,
  double? total,
  PlanStatus status = PlanStatus.active,
}) => InstalmentPlan(
  id: id,
  providerName: name,
  providerMark: 'V',
  monthlyAmount: monthly,
  instalmentCount: count,
  paidCount: paid,
  startDate: start ?? DateTime(2026, 6, 10),
  purchasePrice: total,
  status: status,
);

Map<String, dynamic> _sub({
  int id = 1,
  String label = 'NETFLIX',
  double amount = 250,
  String? next,
  int day = 20,
  int cadence = 30,
  bool enabled = true,
}) => <String, dynamic>{
  'id': id,
  'label': label,
  'amount': amount,
  'next_due_at': next,
  'billing_day': day,
  'cadence_days': cadence,
  'enabled': enabled ? 1 : 0,
  'merchant_key': ruleKeyFor(label) ?? label,
};

Map<String, dynamic> _tx({
  String title = 'CARREFOUR',
  String type = 'debit',
  double amount = 100,
  String at = '2026-12-09T10:00:00.000',
}) => <String, dynamic>{
  'title': title,
  'type': type,
  'amount': amount,
  'received_at': at,
  'created_at': at,
  'category': 'food',
};

void main() {
  group('الأقساط', () {
    test(
      'القسط الجاي هو يوم البداية بعد المدفوع، والمتأخر بيفضل في القايمة',
      () {
        final List<Commitment> items = instalmentCommitments(
          <InstalmentPlan>[_plan()],
          from: DateTime(2026, 12, 1),
          to: DateTime(2026, 12, 31),
        );
        // البداية 10/6 ومدفوع 5 → القسط السادس 10/11 (فات)، والسابع 10/12.
        expect(items.map((Commitment c) => c.dueDate).toList(), <DateTime>[
          DateTime(2026, 11, 10),
          DateTime(2026, 12, 10),
        ]);
        expect(items.first.isLate(DateTime(2026, 12, 1)), isTrue);
        expect(items.last.isLate(DateTime(2026, 12, 1)), isFalse);
        expect(items.map((Commitment c) => c.instalmentIndex).toList(), <int>[
          6,
          7,
        ]);
        expect(items.first.instalmentsTotal, 12);
      },
    );

    test('آخر قسط بياخد فرق القرش مش القسط الشهري', () {
      // 12500 على 12 قسط: 11 قسط × 1000، والباقي 1500.
      final List<Commitment> items = instalmentCommitments(
        <InstalmentPlan>[_plan(total: 12500, paid: 11)],
        from: DateTime(2027, 5, 1),
        to: DateTime(2027, 5, 31),
      );
      expect(items, hasLength(1));
      expect(items.single.isLastInstalment, isTrue);
      expect(items.single.amount, 1500);
    });

    test('الشهر القصير مابيزوّدش يوم للشهر اللي بعده', () {
      final List<Commitment> items = instalmentCommitments(
        <InstalmentPlan>[
          _plan(start: DateTime(2027, 1, 31), count: 4, paid: 0, monthly: 500),
        ],
        from: DateTime(2027, 1, 1),
        to: DateTime(2027, 12, 31),
      );
      expect(items.map((Commitment c) => c.dueDate).toList(), <DateTime>[
        DateTime(2027, 1, 31),
        DateTime(2027, 2, 28),
        DateTime(2027, 3, 31),
        DateTime(2027, 4, 30),
      ]);
    });

    test('الخطة الخلصانة مالهاش أقساط جاية', () {
      final List<Commitment> items = instalmentCommitments(
        <InstalmentPlan>[_plan(paid: 12)],
        from: DateTime(2026, 12, 1),
        to: DateTime(2027, 12, 31),
      );
      expect(items, isEmpty);
    });

    test('المتأخر الأقدم من ٦٠ يوم مابيتعلقش للأبد', () {
      final List<Commitment> items = instalmentCommitments(
        <InstalmentPlan>[
          _plan(start: DateTime(2026, 1, 10), paid: 0, count: 12),
        ],
        from: DateTime(2026, 12, 14),
        to: DateTime(2026, 12, 31),
      );
      // 10/1 و10/2 أقدم من ٦٠ يوم من 14/12، فمش جزء من الحساب.
      expect(items.map((Commitment c) => c.dueDate).toList(), <DateTime>[
        DateTime(2026, 11, 10),
        DateTime(2026, 12, 10),
      ]);
    });
  });

  group('الاشتراكات', () {
    test('الاشتراك بيتكرر شهري بنفس يوم الخصم', () {
      final List<Commitment> items = subscriptionCommitments(
        <Map<String, dynamic>>[_sub(next: '2026-12-20T00:00:00.000')],
        from: DateTime(2026, 12, 14),
        to: DateTime(2027, 2, 13),
      );
      expect(
        items.map((Commitment c) => c.dueDate).toList(),
        <DateTime>[
          DateTime(2026, 12, 20),
          DateTime(2027, 1, 20),
          DateTime(2027, 2, 20),
        ].take(2).toList(),
      );
      expect(
        items.every((Commitment c) => c.kind == CommitmentKind.subscription),
        isTrue,
      );
    });

    test('الاشتراك الموقوف مابيدخلش في أي مجموع', () {
      final List<Commitment> items = subscriptionCommitments(
        <Map<String, dynamic>>[_sub(enabled: false)],
        from: DateTime(2026, 12, 14),
        to: DateTime(2027, 1, 13),
      );
      expect(items, isEmpty);
    });

    test('من غير تاريخ مخزّن، يوم الخصم هو اللي بيحدد أول خصم', () {
      final List<Commitment> items = subscriptionCommitments(
        <Map<String, dynamic>>[_sub(day: 20)],
        from: DateTime(2026, 12, 14),
        to: DateTime(2026, 12, 31),
      );
      expect(items.single.dueDate, DateTime(2026, 12, 20));
      // لو اليوم عدّى، الأول هو الشهر الجاي.
      final List<Commitment> after = subscriptionCommitments(
        <Map<String, dynamic>>[_sub(day: 5)],
        from: DateTime(2026, 12, 14),
        to: DateTime(2027, 1, 10),
      );
      expect(after.single.dueDate, DateTime(2027, 1, 5));
    });
  });

  test('الالتزامات بتتجمع في قايمة واحدة بالتاريخ', () {
    final List<Commitment> items = upcomingCommitments(
      plans: <InstalmentPlan>[_plan()],
      subscriptions: <Map<String, dynamic>>[
        _sub(next: '2026-12-05T00:00:00.000'),
      ],
      from: DateTime(2026, 12, 1),
      to: DateTime(2026, 12, 31),
    );
    expect(
      items.map((Commitment c) => c.dueDate).toList(),
      <DateTime>[
        DateTime(2026, 12, 5),
        DateTime(2026, 12, 10),
        DateTime(2026, 11, 10),
      ]..sort(),
    );
  });

  test('الالتزام الشهري = أقساط الخطط النشطة + الاشتراكات المفعّلة', () {
    expect(
      monthlyCommitments(
        plans: <InstalmentPlan>[_plan(), _plan(id: 2, monthly: 500, paid: 12)],
        subscriptions: <Map<String, dynamic>>[
          _sub(amount: 250),
          _sub(id: 2, label: 'SPOTIFY', amount: 100, enabled: false),
        ],
      ),
      1250,
    );
  });

  group('توقع الرصيد', () {
    test('بيرجع كل رقم استخدمه، والحساب بيطابق الأرقام دي', () {
      final BalanceForecast f = forecastBalance(
        accounts: <Map<String, dynamic>>[
          <String, dynamic>{'id': 1, 'balance': 10000.0, 'closed_at': null},
          <String, dynamic>{
            'id': 2,
            'balance': 5000.0,
            'closed_at': '2026-01-01T00:00:00.000',
          },
        ],
        transactions: <Map<String, dynamic>>[
          _tx(),
          _tx(amount: 100),
          _tx(amount: 100),
          // اشتراك مثبت: بيتشال من المتوسط عشان ما يتخصمش مرتين.
          _tx(title: 'NETFLIX', amount: 250),
          // دخل مش صرف.
          _tx(title: 'SALARY', type: 'credit', amount: 9000),
        ],
        plans: <InstalmentPlan>[],
        subscriptions: <Map<String, dynamic>>[
          _sub(next: '2026-12-20T00:00:00.000'),
        ],
        now: DateTime(2026, 12, 14),
      );
      expect(f.openAccounts, 1);
      expect(f.startBalance, 10000);
      expect(f.hasSpendingHistory, isTrue);
      // أول صرف 9/12 → العيّنة 6 أيام، والصرف المتوسط 300/6 = 50 في اليوم.
      expect(f.sampleDays, 6);
      expect(f.averageDailySpend, 50);
      expect(f.committedTotal, 250);
      expect(f.variableSpend, 1500);
      expect(f.projected, 10000 - 250 - 1500);
      expect(f.withoutVariableSpend, 9750);
    });

    test('من غير سجل صرف: المتوسط صفر والفرق بينه وبين «مفيش بيانات» باين', () {
      final BalanceForecast f = forecastBalance(
        accounts: <Map<String, dynamic>>[
          <String, dynamic>{'id': 1, 'balance': 1000.0, 'closed_at': null},
        ],
        transactions: const <Map<String, dynamic>>[],
        plans: const <InstalmentPlan>[],
        subscriptions: const <Map<String, dynamic>>[],
        now: DateTime(2026, 12, 14),
      );
      expect(f.hasSpendingHistory, isFalse);
      expect(f.sampleDays, 0);
      expect(f.averageDailySpend, 0);
      expect(f.projected, 1000);
    });

    test('من غير حسابات: صفر حساب، ومفيش رصيد نبدأ منه', () {
      final BalanceForecast f = forecastBalance(
        accounts: const <Map<String, dynamic>>[],
        transactions: const <Map<String, dynamic>>[],
        plans: const <InstalmentPlan>[],
        subscriptions: const <Map<String, dynamic>>[],
        now: DateTime(2026, 12, 14),
      );
      expect(f.openAccounts, 0);
      expect(f.startBalance, 0);
      expect(f.projected, 0);
    });

    test('التوقع بيتخصم منه قسط الخطة كمان', () {
      final BalanceForecast f = forecastBalance(
        accounts: <Map<String, dynamic>>[
          <String, dynamic>{'id': 1, 'balance': 2000.0, 'closed_at': null},
        ],
        transactions: const <Map<String, dynamic>>[],
        plans: <InstalmentPlan>[_plan()],
        subscriptions: const <Map<String, dynamic>>[],
        now: DateTime(2026, 12, 14),
      );
      // قسط 10/11 و10/12 فاتوا (متأخرين) و10/1 جوه المدى: التلاتة لسه عليهم.
      expect(f.commitments, hasLength(3));
      expect(f.projected, 2000 - 3000);
    });
  });

  group('التقويم', () {
    test('خلايا الشهر مضاعف ٧ وبتوصل لأيام الشهر كلها', () {
      final List<DateTime?> cells = calendarCells(DateTime(2027, 2));
      expect(cells.length % 7, 0);
      expect(cells.whereType<DateTime>().length, 28);
      expect(cells.whereType<DateTime>().first, DateTime(2027, 2, 1));
    });

    test('الأسبوع بيبدأ السبت', () {
      // 1/2/2027 يوم اتنين: قبله السبت والحد فاضيين.
      final List<DateTime?> cells = calendarCells(DateTime(2027, 2));
      expect(kWeekStartWeekday, DateTime.saturday);
      expect(cells.take(2).every((DateTime? d) => d == null), isTrue);
      expect(cells[2], DateTime(2027, 2, 1));
    });

    test('شهر بشهر: الالتزامات بتتفلتر على الشهر المطلوب', () {
      final List<Commitment> all = <Commitment>[
        Commitment(
          kind: CommitmentKind.subscription,
          name: 'NETFLIX',
          mark: 'NE',
          amount: 250,
          dueDate: DateTime(2026, 12, 20),
          sourceId: 1,
        ),
        Commitment(
          kind: CommitmentKind.subscription,
          name: 'NETFLIX',
          mark: 'NE',
          amount: 250,
          dueDate: DateTime(2027, 1, 20),
          sourceId: 1,
        ),
      ];
      expect(commitmentsInMonth(all, DateTime(2026, 12)), hasLength(1));
      expect(commitmentsInMonth(all, DateTime(2027, 1)), hasLength(1));
      expect(commitmentsInMonth(all, DateTime(2027, 2)), isEmpty);
    });
  });
}
