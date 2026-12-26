// بند ٥٧ — تقويم الأقساط/الالتزامات.
//
// اللي بيتأكد: قسط مستحق يوم ٢٥/١٢ بيظهر في تقويم ديسمبر — خلية اليوم معلّمة،
// وسطر الشهر بيقول «استحقاق واحد» وبمبلغه — والشهر اللي بعده فاضي.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/analytics_tools.dart';
import 'package:smart_bank_tracker_egypt/commitments.dart';
import 'package:smart_bank_tracker_egypt/instalments.dart';

import '../shot_helper.dart';

InstalmentPlan _plan() => InstalmentPlan(
  id: 7,
  providerName: 'فاليو — أجهزة',
  providerMark: 'V',
  monthlyAmount: 1000,
  instalmentCount: 12,
  paidCount: 6,
  startDate: DateTime(2026, 6, 25),
  purchasePrice: 12000,
  status: PlanStatus.active,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('القسط المستحق يوم ٢٥/١٢ بيقع في ديسمبر، والشهر اللي بعده فاضي', () {
    final List<Commitment> all = upcomingCommitments(
      plans: <InstalmentPlan>[_plan()],
      subscriptions: const <Map<String, dynamic>>[],
      from: DateTime(2026, 12, 20),
      to: DateTime(2029, 12, 20),
    );
    expect(all.length, 12 - 6, reason: '٦ أقساط فاضلة');
    final List<Commitment> december = commitmentsInMonth(
      all,
      DateTime(2026, 12),
    );
    expect(december.length, 1);
    expect(december.single.amount, closeTo(1000, 0.001));
    final List<CommitmentDay> days = commitmentsByDay(december);
    expect(days.single.day, DateTime(2026, 12, 25));

    // ديسمبر ٢٠٢٦: ٣١ يوم في ٥ أسطر، والقسط يوم ٢٥ جوه الخلايا.
    final List<DateTime?> cells = calendarCells(DateTime(2026, 12));
    expect(cells.length, 35);
    expect(cells.whereType<DateTime>().length, 31);
    expect(cells.contains(DateTime(2026, 12, 25)), isTrue);
  });

  testWidgets('شاشة التقويم بتعرض شهر الاستحقاق ومجموعه', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MaterialApp(
        theme: harnessTheme(Brightness.dark),
        home: CommitmentsCalendarPage(
          plans: <InstalmentPlan>[_plan()],
          subscriptions: const <Map<String, dynamic>>[],
          now: DateTime(2026, 12, 20),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      tester.widget<Text>(find.byKey(const Key('calendar-month-label'))).data,
      contains('ديسمبر'),
    );
    final String summary = tester
        .widget<Text>(find.byKey(const Key('calendar-month-summary')))
        .data!;
    expect(summary, contains('استحقاق واحد'));
    expect(summary, contains('1,000'));
    expect(find.byKey(const Key('calendar-grid')), findsOneWidget);
    // يوم الاستحقاق مكتوب في الشبكة.
    expect(
      find.descendant(
        of: find.byKey(const Key('calendar-grid')),
        matching: find.text('25'),
      ),
      findsOneWidget,
    );
  });
}
