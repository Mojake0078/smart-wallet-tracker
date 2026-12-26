// تذكير الدخل: التخطيط، والنطاق اللي ما بيتقاطعش مع تذكير الاشتراكات، والرد
// اللي بيوصل للمستخدم لما الإذن مرفوض.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/app_theme.dart';
import 'package:smart_bank_tracker_egypt/income_reminders.dart';
import 'package:smart_bank_tracker_egypt/instalments.dart';
import 'package:smart_bank_tracker_egypt/money_truth.dart';
import 'package:smart_bank_tracker_egypt/recurring_income.dart';
import 'package:smart_bank_tracker_egypt/renewal_notifications.dart';
import 'package:smart_bank_tracker_egypt/renewal_reminders.dart';
import 'package:smart_bank_tracker_egypt/balance_path_page.dart';

RecurringIncome _income({
  DateTime? next,
  String label = 'SALARY',
  double amount = 18000,
}) => RecurringIncome(
  key: label.toLowerCase(),
  label: label,
  occurrences: const <IncomeOccurrence>[],
  amount: amount,
  cadenceDays: 30,
  nextExpected: next ?? DateTime(2027, 1, 25),
  confidence: 0.62,
);

/// جدولة وهمية: بتسجّل اللي اتطلب منها وترجّع اللي الاختبار عايزه.
class _FakeScheduler implements IncomeReminderScheduler {
  _FakeScheduler({
    this.permission = ReminderToggleResult.granted,
    this.ok = true,
  });

  final ReminderToggleResult permission;
  final bool ok;
  List<PlannedIncomeReminder> scheduled = <PlannedIncomeReminder>[];
  int permissionCalls = 0;

  @override
  Future<ReminderToggleResult> ensurePermission() async {
    permissionCalls++;
    return permission;
  }

  @override
  Future<bool> scheduleAll(List<PlannedIncomeReminder> plan) async {
    scheduled = plan;
    return ok;
  }

  @override
  Future<void> cancelAll(Iterable<int> ids) async {}
}

void main() {
  group('تخطيط التذكيرات', () {
    test('تذكير قبل اليوم المتوقع بيومين، الساعة ٩ الصبح', () {
      final List<PlannedIncomeReminder> plan = planIncomeReminders(
        <RecurringIncome>[_income()],
        now: DateTime(2026, 12, 26),
      );
      expect(plan.length, 1);
      expect(plan.single.at, DateTime(2027, 1, 23, 9));
      expect(plan.single.id, incomeReminderId(0));
      expect(plan.single.body, contains('18,000.00'));
      expect(plan.single.body, contains('مش رصيد في حسابك'));
    });

    test('اليوم اللي فات أو اللي هو النهاردة ما بيتجدولش', () {
      expect(
        planIncomeReminders(<RecurringIncome>[
          _income(next: DateTime(2027, 1, 3)),
        ], now: DateTime(2027, 1, 1)),
        isEmpty,
        reason: 'التذكير كان يوم ١ يناير — النهاردة',
      );
      expect(
        planIncomeReminders(<RecurringIncome>[
          _income(next: DateTime(2026, 12, 1)),
        ], now: DateTime(2026, 12, 26)),
        isEmpty,
        reason: 'دخل فات معاده',
      );
    });

    test('نطاق المعرّفات ما بيتقاطعش مع نطاق الاشتراكات', () {
      // 73000+ للاشتراكات. أعلى معرّف اشتراك واقعي أقل بكتير من 76000،
      // وأول معرّف دخل 76000 — الفرق ده هو اللي بيمنع أي تصادم.
      expect(incomeReminderId(0), 76000);
      expect(incomeReminderId(0), greaterThan(subscriptionReminderId(1000)));
      expect(kIncomeReminderIdBase, greaterThan(73000));
    });
  });

  group('الدوسة في الشاشة', () {
    Future<void> pump(WidgetTester tester, _FakeScheduler scheduler) async {
      final BalancePath path = balancePath(
        accounts: <Map<String, dynamic>>[
          <String, dynamic>{
            'id': 1,
            'account_type': 'bank_current',
            'balance': 5000.0,
            'closed_at': null,
          },
        ],
        transactions: <Map<String, dynamic>>[
          <String, dynamic>{
            'title': 'SALARY',
            'type': 'credit',
            'amount': 18000.0,
            'received_at': '2026-11-25T00:00:00.000',
            'created_at': '2026-11-25T00:00:00.000',
          },
          <String, dynamic>{
            'title': 'SALARY',
            'type': 'credit',
            'amount': 18000.0,
            'received_at': '2026-12-25T00:00:00.000',
            'created_at': '2026-12-25T00:00:00.000',
          },
          <String, dynamic>{
            'title': 'CARREFOUR',
            'type': 'debit',
            'amount': 30.0,
            'received_at': '2026-12-24T00:00:00.000',
            'created_at': '2026-12-24T00:00:00.000',
          },
        ],
        plans: const <InstalmentPlan>[],
        subscriptions: const <Map<String, dynamic>>[],
        now: DateTime(2026, 12, 26),
      );
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: Directionality(
            textDirection: TextDirection.rtl,
            child: BalancePathPage(
              path: path,
              monthEnd: monthEndProjection(
                accounts: <Map<String, dynamic>>[
                  <String, dynamic>{
                    'id': 1,
                    'account_type': 'bank_current',
                    'balance': 5000.0,
                    'closed_at': null,
                  },
                ],
                transactions: const <Map<String, dynamic>>[],
                plans: const <InstalmentPlan>[],
                subscriptions: const <Map<String, dynamic>>[],
                now: DateTime(2026, 12, 26),
              ),
              incomeReminders: scheduler,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('الإذن موجود: بيتظبط تذكير، والرسالة بتقول كده', (
      WidgetTester tester,
    ) async {
      final _FakeScheduler scheduler = _FakeScheduler();
      await pump(tester, scheduler);
      expect(find.byKey(const Key('expected-income-card')), findsOneWidget);
      await tester.ensureVisible(
        find.byKey(const Key('expected-income-reminder')),
      );
      await tester.tap(find.byKey(const Key('expected-income-reminder')));
      await tester.pumpAndSettle();
      expect(scheduler.permissionCalls, 1);
      expect(scheduler.scheduled.length, 1);
      expect(find.textContaining('اتظبط'), findsOneWidget);
    });

    testWidgets('الإذن مرفوض: مفيش جدولة، والرسالة بتقول إنه مش هيوصلك', (
      WidgetTester tester,
    ) async {
      final _FakeScheduler scheduler = _FakeScheduler(
        permission: ReminderToggleResult.denied,
      );
      await pump(tester, scheduler);
      await tester.ensureVisible(
        find.byKey(const Key('expected-income-reminder')),
      );
      await tester.tap(find.byKey(const Key('expected-income-reminder')));
      await tester.pumpAndSettle();
      expect(scheduler.scheduled, isEmpty);
      expect(find.textContaining('مفيش تذكير هيوصلك'), findsOneWidget);
    });
  });
}
