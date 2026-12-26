// اختبارات مسار «الفهم والتحليل»: بند 17 (أعلى من المعتاد)، وبند 40 (تحليلات
// الفترة)، وبند 55 (قفل اليوم والسلسلة والدرجة)، وبند 45 (رسالة من مصدر مجهول).
//
// كل اختبار بيبني صفوفه بنفسه: مفيش قاعدة بيانات هنا، والشاشات بتاخد بياناتها
// من دالة تحميل، فالاختبار بيحطّ اللي عايزه ويشوف الشاشة بتقول إيه.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/analytics_range.dart';
import 'package:smart_bank_tracker_egypt/tracks/budgets/budget_rules.dart';
import 'package:smart_bank_tracker_egypt/review_queue.dart';
import 'package:smart_bank_tracker_egypt/tracks/insight/insight_anomaly.dart';
import 'package:smart_bank_tracker_egypt/tracks/insight/insight_anomaly_screen.dart';
import 'package:smart_bank_tracker_egypt/tracks/insight/insight_day_close.dart';
import 'package:smart_bank_tracker_egypt/tracks/insight/insight_day_close_screen.dart';
import 'package:smart_bank_tracker_egypt/tracks/insight/insight_pending.dart';
import 'package:smart_bank_tracker_egypt/tracks/insight/insight_pending_screen.dart';
import 'package:smart_bank_tracker_egypt/tracks/insight/insight_period_report.dart';
import 'package:smart_bank_tracker_egypt/tracks/insight/insight_period_screen.dart';
import 'package:smart_bank_tracker_egypt/tracks/insight/insight_snapshot.dart';
import 'package:smart_bank_tracker_egypt/tracks/insight/insight_source.dart';
import 'package:smart_bank_tracker_egypt/tracks/insight/insight_track.dart';

int _nextId = 1;

Map<String, dynamic> tx({
  String title = 'متجر',
  double amount = 100,
  String type = 'debit',
  String category = 'food',
  required DateTime at,
  String? sender,
  String? tail,
}) => <String, dynamic>{
  'id': _nextId++,
  'title': title,
  'type': type,
  'amount': amount,
  'category': category,
  'source_sender': sender,
  'account_tail': tail,
  'received_at': at.toIso8601String(),
  'created_at': at.toIso8601String(),
};

InsightSnapshot snapshotOf(
  List<Map<String, dynamic>> rows, {
  DateTime? now,
  List<InsightAccount> accounts = const <InsightAccount>[],
  List<BudgetLimit> budgets = const <BudgetLimit>[],
  double commitments = 0,
  List<ReviewMessage> pending = const <ReviewMessage>[],
}) => InsightSnapshot(
  now: now ?? DateTime(2026, 12, 17, 20),
  transactions: rows,
  accounts: accounts,
  budgets: budgets,
  monthlyCommitments: commitments,
  pendingMessages: pending,
);

/// عشرين يوم فيهم مصروف 100 ج.م، ويوم واحد فيهم 200: الوسيط 100.
List<Map<String, dynamic>> _historyDays({double usual = 100}) =>
    <Map<String, dynamic>>[
      for (int day = 1; day <= 20; day++)
        tx(
          title: 'متجر',
          amount: day == 5 ? usual * 2 : usual,
          at: DateTime(2026, 11, day, 12),
        ),
    ];

ReviewMessage pendingMessage({
  required int id,
  required String sender,
  required String body,
  DateTime? at,
  ReviewStatus status = ReviewStatus.pending,
}) => ReviewMessage(
  id: id,
  messageKey: 'key-$id',
  sender: sender,
  body: body,
  receivedAt: at ?? DateTime(2026, 12, 16, 21, 5),
  status: status,
);

Future<void> _pump(WidgetTester tester, Widget screen) async {
  await tester.pumpWidget(MaterialApp(home: screen));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 50));
}

void main() {
  setUp(() => _nextId = 1);

  group('بند 17 — أعلى من المعتاد', () {
    test('من غير تاريخ كفاية: سبب مكتوب، ومفيش أرقام', () {
      final InsightSnapshot snapshot = snapshotOf(<Map<String, dynamic>>[
        tx(at: DateTime(2026, 12, 1, 10)),
        tx(at: DateTime(2026, 12, 2, 10)),
      ]);
      final InsightAnomalyReport report = analyseAnomalies(snapshot);
      expect(report.hasEnoughHistory, isFalse);
      expect(report.items, isEmpty);
      expect(report.reasonAr, contains('14 يوم'));
      expect(report.reasonAr, contains('2 يوم'));
      // الأساس بيتحسب ويبقى جاهز، بس مفيش تنبيه ومفيش رقم بيتعرض.
      expect(report.baseline.daysWithSpending, 2);
    });

    test('اليوم المعتاد وسيط مجموع اليوم، واليوم الغالي بيتنبّه', () {
      final InsightSnapshot snapshot = snapshotOf(<Map<String, dynamic>>[
        ..._historyDays(),
        tx(title: 'CARREFOUR', amount: 900, at: DateTime(2026, 12, 17, 13)),
      ]);
      final InsightAnomalyReport report = analyseAnomalies(snapshot);

      expect(report.hasEnoughHistory, isTrue);
      expect(report.baseline.usualDay, 100);
      expect(report.baseline.daysWithSpending, 20);
      expect(report.items, hasLength(1));

      final InsightAnomaly item = report.items.single;
      expect(item.kind, InsightAnomalyKind.day);
      expect(item.amount, 900);
      expect(item.usual, 100);
      expect(item.titleAr, 'اليوم أعلى من المعتاد');
      // الأساس مكتوب على الشاشة: كام يوم، ومن إمتى لإمتى، ومن كام عملية.
      expect(report.baseline.basisAr, contains('20 يوم'));
      expect(report.baseline.basisAr, contains('20 عملية'));
      // وكل رقم بيرجع لصفوفه.
      expect(
        report.baseline.days.every((InsightDayTotal d) => d.rowIds.isNotEmpty),
        isTrue,
      );
    });

    test('فاتورة التاجر بتتقاس على فواتيره هو', () {
      final List<Map<String, dynamic>> rows = <Map<String, dynamic>>[
        ..._historyDays(),
        for (int day = 5; day <= 7; day++)
          tx(title: 'CARREFOUR', amount: 200, at: DateTime(2026, 11, day, 18)),
        tx(title: 'CARREFOUR', amount: 900, at: DateTime(2026, 12, 17, 13)),
      ];
      final InsightAnomalyReport report = analyseAnomalies(snapshotOf(rows));
      final List<InsightAnomaly> bills = report.items
          .where((InsightAnomaly a) => a.kind == InsightAnomalyKind.bill)
          .toList();

      expect(bills, hasLength(1));
      expect(bills.single.titleAr, 'فاتورة كارفور أعلى من المعتاد');
      expect(bills.single.usual, 200);
      expect(bills.single.amount, 900);
      expect(bills.single.baselineRowIds, hasLength(3));
      expect(bills.single.detailAr, contains('3 فاتورة'));
    });

    test('تاجر ليه فاتورتين بس مالوش «معتاد»، فمفيش تنبيه', () {
      final List<Map<String, dynamic>> rows = <Map<String, dynamic>>[
        ..._historyDays(),
        tx(title: 'CARREFOUR', amount: 200, at: DateTime(2026, 11, 5, 18)),
        tx(title: 'CARREFOUR', amount: 200, at: DateTime(2026, 11, 6, 18)),
        tx(title: 'CARREFOUR', amount: 900, at: DateTime(2026, 12, 17, 13)),
      ];
      final InsightAnomalyReport report = analyseAnomalies(snapshotOf(rows));
      expect(
        report.items.where(
          (InsightAnomaly a) => a.kind == InsightAnomalyKind.bill,
        ),
        isEmpty,
      );
    });

    test('يوم عادي: مفيش تنبيه، والجملة بتحمل اليوم المعتاد', () {
      final InsightSnapshot snapshot = snapshotOf(<Map<String, dynamic>>[
        ..._historyDays(),
        tx(amount: 120, at: DateTime(2026, 12, 17, 13)),
      ]);
      final InsightAnomalyReport report = analyseAnomalies(snapshot);
      expect(report.items, isEmpty);
      expect(report.allClearAr, contains('100.00'));
    });

    test('المصروف النهارده مش داخل في حسابه هو', () {
      final InsightSnapshot snapshot = snapshotOf(<Map<String, dynamic>>[
        ..._historyDays(),
        tx(amount: 900, at: DateTime(2026, 12, 17, 13)),
      ]);
      final InsightAnomalyReport report = analyseAnomalies(snapshot);
      expect(
        report.baseline.rows,
        20,
        reason: 'اليوم اللي بنقيسه مش جزء من الأساس',
      );
      expect(report.baseline.daysWithSpending, 20);
    });

    test('التحويل بين الحسابات مش مصروف، فما يطلعش تنبيه', () {
      final InsightSnapshot snapshot = snapshotOf(<Map<String, dynamic>>[
        ..._historyDays(),
        tx(
          title: 'تحويل',
          amount: 5000,
          type: 'transfer',
          at: DateTime(2026, 12, 17, 13),
        ),
      ]);
      final InsightAnomalyReport report = analyseAnomalies(snapshot);
      expect(report.items, isEmpty);
    });

    testWidgets('الشاشة بتعرض الأساس والتنبيه', (WidgetTester tester) async {
      final InsightSnapshot snapshot = snapshotOf(<Map<String, dynamic>>[
        ..._historyDays(),
        tx(title: 'CARREFOUR', amount: 900, at: DateTime(2026, 12, 17, 13)),
      ]);
      await _pump(tester, InsightAnomalyScreen(load: () async => snapshot));
      expect(find.text('أعلى من المعتاد'), findsOneWidget);
      expect(find.byKey(const Key('insight-anomaly-basis')), findsOneWidget);
      expect(find.byKey(const Key('insight-anomaly-item-0')), findsOneWidget);
      expect(find.textContaining('اليوم المعتاد عندك'), findsWidgets);
      await tester.tap(find.byKey(const Key('insight-anomaly-basis')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('insight-anomaly-days')), findsOneWidget);
    });

    testWidgets('الشاشة بتقول السبب لما التاريخ ما يكفيش', (
      WidgetTester tester,
    ) async {
      final InsightSnapshot snapshot = snapshotOf(<Map<String, dynamic>>[
        tx(at: DateTime(2026, 12, 1, 10)),
      ]);
      await _pump(tester, InsightAnomalyScreen(load: () async => snapshot));
      expect(find.byKey(const Key('insight-anomaly-reason')), findsOneWidget);
      expect(find.byKey(const Key('insight-anomaly-usual')), findsNothing);
    });
  });

  group('بند 40 — تحليلات الفترة', () {
    final DateTime now = DateTime(2026, 12, 17, 20);

    test('كل فترة سابقتها بتنتهي عند أولها', () {
      for (final AnalyticsRange range in AnalyticsRange.values) {
        final DateRange current = resolveAnalyticsRange(range, now);
        final DateRange previous = previousRangeOf(range, now);
        expect(previous.endExclusive, current.start, reason: 'فترة $range');
        expect(
          previous.start.isBefore(previous.endExclusive),
          isTrue,
          reason: 'فترة $range فاضية',
        );
      }
    });

    test('مقارنة الشهر الحالي بالشهر اللي فات', () {
      final DateRange previous = previousRangeOf(AnalyticsRange.thisMonth, now);
      expect(previous.start, DateTime(2026, 11, 1));
      expect(previous.endExclusive, DateTime(2026, 12, 1));
    });

    test('الفترة السابقة بنفس طول الأسبوع', () {
      final DateRange current = resolveAnalyticsRange(
        AnalyticsRange.thisWeek,
        now,
      );
      final DateRange previous = previousRangeOf(AnalyticsRange.thisWeek, now);
      expect(
        previous.endExclusive.difference(previous.start).inDays,
        current.endExclusive.difference(current.start).inDays,
      );
    });

    test('كل صف بيقول مقارنته بالفترة السابقة', () {
      final InsightSnapshot snapshot = snapshotOf(<Map<String, dynamic>>[
        tx(title: 'CARREFOUR', amount: 100, at: DateTime(2026, 12, 3, 12)),
        tx(title: 'CARREFOUR', amount: 300, at: DateTime(2026, 11, 3, 12)),
        tx(title: 'جدید', amount: 50, at: DateTime(2026, 12, 4, 12)),
        tx(title: 'قديم', amount: 70, at: DateTime(2026, 11, 4, 12)),
      ], now: now);
      final InsightPeriodReport report = buildPeriodReport(
        snapshot,
        AnalyticsRange.thisMonth,
      );

      expect(report.hasData, isTrue);
      final InsightPeriodRow carrefour = report.byMerchant.firstWhere(
        (InsightPeriodRow r) => r.label == 'كارفور',
      );
      expect(carrefour.amount, 100);
      expect(carrefour.previousAmount, 300);
      expect(carrefour.comparisonAr, contains('أقل بـ'));
      expect(carrefour.comparisonAr, contains('200.00'));

      final InsightPeriodRow gone = report.byMerchant.firstWhere(
        (InsightPeriodRow r) => r.label == 'قديم',
      );
      expect(gone.disappeared, isTrue);
      expect(gone.comparisonAr, contains('مكانش في الفترة دي'));
    });

    test('اسم التاجر بيتوحّد، والفئة بتتحسب مرة واحدة', () {
      final InsightSnapshot snapshot = snapshotOf(<Map<String, dynamic>>[
        tx(title: 'Carrefour', amount: 100, at: DateTime(2026, 12, 3, 12)),
        tx(title: 'CARREFOUR', amount: 50, at: DateTime(2026, 12, 4, 12)),
        tx(title: 'كارفور', amount: 25, at: DateTime(2026, 12, 5, 12)),
      ], now: now);
      final InsightPeriodReport report = buildPeriodReport(
        snapshot,
        AnalyticsRange.thisMonth,
      );
      final List<InsightPeriodRow> carrefourRows = report.byMerchant
          .where((InsightPeriodRow r) => r.label == 'كارفور')
          .toList();
      expect(
        carrefourRows,
        hasLength(1),
        reason: 'تلات صيغ لنفس المحل بيبقوا صف واحد',
      );
      expect(carrefourRows.single.amount, 175);
      expect(carrefourRows.single.count, 3);

      expect(report.byCategory, hasLength(1));
      expect(report.byCategory.single.amount, 175);
      expect(report.byCategory.single.count, 3);
    });

    test('الفترتين فاضيين: سبب مكتوب بدل أرقام', () {
      final InsightSnapshot snapshot = snapshotOf(
        <Map<String, dynamic>>[],
        now: now,
      );
      final InsightPeriodReport report = buildPeriodReport(
        snapshot,
        AnalyticsRange.thisMonth,
      );
      expect(report.hasData, isFalse);
      expect(report.reasonAr, contains('مفيش حركات'));
    });

    test('مقارنة الإجمالي مكتوبة، مش محسوبة على الشاشة', () {
      final InsightSnapshot snapshot = snapshotOf(<Map<String, dynamic>>[
        tx(amount: 100, at: DateTime(2026, 12, 3, 12)),
        tx(amount: 400, at: DateTime(2026, 11, 3, 12)),
      ], now: now);
      final InsightPeriodReport report = buildPeriodReport(
        snapshot,
        AnalyticsRange.thisMonth,
      );
      expect(report.expenseComparisonAr, contains('أقل بـ'));
      expect(report.expenseComparisonAr, contains('300.00'));
      expect(report.incomeComparisonAr, contains('مفيش دخل'));
      expect(report.previousLabelAr, 'الشهر الماضي');
    });

    testWidgets('الشاشة بتعرض الإجمالي وبتقلب على التاجر', (
      WidgetTester tester,
    ) async {
      final InsightSnapshot snapshot = snapshotOf(<Map<String, dynamic>>[
        tx(title: 'CARREFOUR', amount: 100, at: DateTime(2026, 12, 3, 12)),
        tx(title: 'CARREFOUR', amount: 300, at: DateTime(2026, 11, 3, 12)),
      ], now: now);
      await _pump(tester, InsightPeriodScreen(load: () async => snapshot));
      expect(find.byKey(const Key('insight-period-totals')), findsOneWidget);
      expect(find.textContaining('أقل بـ'), findsWidgets);

      await tester.tap(find.byKey(const Key('insight-period-mode-merchants')));
      await tester.pump();
      expect(find.text('كارفور'), findsOneWidget);
      expect(find.textContaining('من الفترة السابقة'), findsWidgets);
    });
  });

  group('بند 55 — قفل اليوم والسلسلة والدرجة', () {
    final DateTime now = DateTime(2026, 12, 17, 20);

    test('القفل بياخد أرقام اليوم من صفوفه هو', () {
      final InsightSnapshot snapshot = snapshotOf(<Map<String, dynamic>>[
        tx(amount: 120, at: DateTime(2026, 12, 17, 10)),
        tx(amount: 80, at: DateTime(2026, 12, 17, 12)),
        tx(amount: 5000, type: 'credit', at: DateTime(2026, 12, 17, 9)),
        tx(amount: 999, at: DateTime(2026, 12, 16, 12)),
      ], now: now);
      final DayClose close = closeDayFrom(snapshot);
      expect(close.day, '2026-12-17');
      expect(close.spent, 200);
      expect(close.income, 5000);
      expect(close.count, 3);
      expect(close.net, 4800);
    });

    test('الكتاب بيتحفظ وبيتقرا، والنص الغريب بيرجع فاضي', () {
      final DayCloseBook book = const DayCloseBook.empty().withClose(
        DayClose(
          day: '2026-12-17',
          closedAt: now,
          spent: 200,
          income: 0,
          refund: 0,
          count: 3,
        ),
      );
      final DayCloseBook again = DayCloseBook.decode(book.encode());
      expect(again.isClosed(now), isTrue);
      expect(again.of(now)!.spent, 200);
      expect(again.of(now)!.count, 3);
      expect(DayCloseBook.decode('مش جيسون').isEmpty, isTrue);
      expect(DayCloseBook.decode(null).isEmpty, isTrue);
    });

    test('السلسلة بتعد لحد أمس والنهارده لسه مفتوح', () {
      DayCloseBook book = const DayCloseBook.empty();
      for (int day = 15; day <= 16; day++) {
        book = book.withClose(
          DayClose(
            day: '2026-12-$day',
            closedAt: now,
            spent: 0,
            income: 0,
            refund: 0,
            count: 0,
          ),
        );
      }
      final DayStreak streak = streakOf(book, now);
      expect(streak.days, 2);
      expect(streak.todayClosed, isFalse);
      expect(streak.labelAr, contains('لحد أمس'));
    });

    test('اليوم اللي في النص مفتوح بيقف السلسلة', () {
      DayCloseBook book = const DayCloseBook.empty()
          .withClose(
            DayClose(
              day: '2026-12-15',
              closedAt: now,
              spent: 0,
              income: 0,
              refund: 0,
              count: 0,
            ),
          )
          .withClose(
            DayClose(
              day: '2026-12-17',
              closedAt: now,
              spent: 0,
              income: 0,
              refund: 0,
              count: 0,
            ),
          );
      final DayStreak streak = streakOf(book, now);
      expect(streak.days, 1);
      expect(streak.todayClosed, isTrue);
      expect(streak.labelAr, contains('سلسلة يوم واحد'));
    });

    test('مفيش سلسلة: الجملة بتقول تبدأ منين، من غير لوم', () {
      final DayStreak streak = streakOf(const DayCloseBook.empty(), now);
      expect(streak.days, 0);
      expect(streak.isNew, isTrue);
      expect(streak.labelAr, contains('لسه مفيش سلسلة'));
    });

    test('من غير دخل مفيش درجة، والسبب مكتوب', () {
      final InsightSnapshot snapshot = snapshotOf(<Map<String, dynamic>>[
        tx(amount: 100, at: DateTime(2026, 12, 16, 10)),
      ], now: now);
      final HealthScore health = moneyHealth(snapshot);
      expect(health.hasScore, isFalse);
      expect(health.reasonAr, contains('مفيش دخل'));
      expect(health.axes, hasLength(4));
      expect(health.missing, isNotEmpty);
      for (final HealthAxis axis in health.missing) {
        expect(axis.missingAr, isNotNull);
        expect(axis.missingAr, isNotEmpty);
      }
    });

    test('الدرجة من ١٠٠، وكل محور بيقول جاله منين', () {
      final List<Map<String, dynamic>> rows = <Map<String, dynamic>>[
        tx(
          amount: 10000,
          type: 'credit',
          category: 'income',
          at: DateTime(2026, 12, 1, 10),
        ),
        for (int day = 2; day <= 14; day++)
          tx(amount: 300, at: DateTime(2026, 12, day, 18)),
      ];
      final InsightSnapshot snapshot = snapshotOf(
        rows,
        now: now,
        accounts: const <InsightAccount>[
          InsightAccount(
            id: 1,
            bankName: 'CIB',
            last4: '1234',
            balance: 20000,
            accountType: 'bank_current',
          ),
        ],
        budgets: const <BudgetLimit>[
          BudgetLimit(categoryId: 'food', monthlyLimit: 10000),
        ],
      );
      final HealthScore health = moneyHealth(snapshot);
      expect(health.hasScore, isTrue);
      expect(health.score, inInclusiveRange(0, 100));
      expect(health.measured, hasLength(4));
      for (final HealthAxis axis in health.measured) {
        expect(axis.detailAr, isNotEmpty);
        expect(axis.percent, inInclusiveRange(0, 100));
      }
      // المحور بيقول الأرقام اللي جاله منها، مش وصف عام.
      final HealthAxis saving = health.axes.firstWhere(
        (HealthAxis a) => a.id == 'saving',
      );
      expect(saving.detailAr, contains('10,000.00'));
      expect(health.readingAr, isNotEmpty);
    });

    test('الالتزامات التقيلة بتنزّل محورها، والراحة بترفعه', () {
      final List<Map<String, dynamic>> rows = <Map<String, dynamic>>[
        tx(
          amount: 10000,
          type: 'credit',
          category: 'income',
          at: DateTime(2026, 12, 1, 10),
        ),
        for (int day = 2; day <= 14; day++)
          tx(amount: 300, at: DateTime(2026, 12, day, 18)),
      ];
      final HealthAxis light = moneyHealth(
        snapshotOf(rows, now: now, commitments: 1000),
      ).axes.firstWhere((HealthAxis a) => a.id == 'commitments');
      final HealthAxis heavy = moneyHealth(
        snapshotOf(rows, now: now, commitments: 9000),
      ).axes.firstWhere((HealthAxis a) => a.id == 'commitments');
      expect(light.percent, greaterThan(heavy.percent));
      expect(heavy.percent, 0);
      expect(heavy.detailAr, contains('90%'));
    });

    testWidgets('الشاشة: القفل بيحفظ، والسلسلة بتزيد', (
      WidgetTester tester,
    ) async {
      final InsightSnapshot snapshot = snapshotOf(<Map<String, dynamic>>[
        tx(amount: 150, at: DateTime(2026, 12, 17, 10)),
      ], now: now);
      final MemoryDayCloseStore store = MemoryDayCloseStore();
      await _pump(
        tester,
        InsightDayCloseScreen(load: () async => snapshot, store: store),
      );
      expect(find.textContaining('مفيش سلسلة'), findsOneWidget);

      await tester.tap(find.byKey(const Key('insight-day-close-button')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      expect(find.byKey(const Key('insight-day-undo-button')), findsOneWidget);
      expect(find.textContaining('سلسلة يوم واحد'), findsOneWidget);
      final DayCloseBook saved = await store.load();
      expect(saved.isClosed(now), isTrue);
      expect(saved.of(now)!.spent, 150);
    });

    testWidgets('الشاشة: درجة أو سبب، ومفيش رقم من غير أساس', (
      WidgetTester tester,
    ) async {
      final InsightSnapshot snapshot = snapshotOf(<Map<String, dynamic>>[
        tx(amount: 100, at: DateTime(2026, 12, 16, 10)),
      ], now: now);
      await _pump(
        tester,
        InsightDayCloseScreen(
          load: () async => snapshot,
          store: MemoryDayCloseStore(),
        ),
      );
      expect(find.byKey(const Key('insight-health-reason')), findsOneWidget);
      expect(find.byKey(const Key('insight-health-score')), findsNothing);
    });
  });

  group('بند 45 — رسالة من مصدر مجهول', () {
    const KnownSources known = KnownSources(
      senders: <String>{'CIB'},
      tails: <String>{'1234'},
    );

    test('مرسل معروف وبدون بطاقة: تتسجل', () {
      final InsightSourceVerdict verdict = classifyIncomingSource(
        sender: 'CIB',
        known: known,
      );
      expect(verdict.isPending, isFalse);
    });

    test('رقم مش معروف: تتعلّق بسبب', () {
      final InsightSourceVerdict verdict = classifyIncomingSource(
        sender: '01099998888',
        known: known,
      );
      expect(verdict.isPending, isTrue);
      expect(verdict.reason, InsightPendingReason.unknownSender);
      expect(verdict.labelAr, contains('مش معروف'));
    });

    test('مرسل معروف وبطاقة مش مربوطة: تتعلّق', () {
      final InsightSourceVerdict verdict = classifyIncomingSource(
        sender: 'CIB',
        tail: '9999',
        known: known,
      );
      expect(verdict.reason, InsightPendingReason.unknownCard);
    });

    test('بطاقة مربوطة من رقم جديد: تتسجل، لأن البطاقة هي اللي بتحكم', () {
      final InsightSourceVerdict verdict = classifyIncomingSource(
        sender: 'مصرف جديد',
        tail: '1234',
        known: known,
      );
      expect(verdict.isPending, isFalse);
    });

    test('الاتنين مش معروفين: السبب بيقول الاتنين', () {
      final InsightSourceVerdict verdict = classifyIncomingSource(
        sender: '01200000000',
        tail: '9999',
        known: known,
      );
      expect(verdict.reason, InsightPendingReason.unknownSenderAndCard);
    });

    test('الرسالة المعلّقة بتظهر بسببها، والمبلغ من نصها', () {
      final List<InsightPendingItem>
      items = pendingFromUnknownSources(<ReviewMessage>[
        pendingMessage(
          id: 1,
          sender: '01099998888',
          body:
              'تم خصم مبلغ 250.00 جم من بطاقة تنتهي بـ 9999 بتاريخ 16/12/2026',
        ),
        pendingMessage(
          id: 2,
          sender: 'CIB',
          body: 'تم خصم مبلغ 100.00 جم من بطاقة تنتهي بـ 1234',
        ),
      ], known);
      expect(items, hasLength(1));
      expect(items.single.message.id, 1);
      expect(items.single.amount, 250);
      expect(items.single.verdict.tail, '9999');
      expect(items.single.reasonAr, isNotEmpty);
    });

    test('الرسالة اللي اتشالت أو اتسجلت مش داخلة', () {
      final List<InsightPendingItem> items = pendingFromUnknownSources(
        <ReviewMessage>[
          pendingMessage(
            id: 3,
            sender: '01099998888',
            body: 'خصم 100 جم',
            status: ReviewStatus.dismissed,
          ),
        ],
        known,
      );
      expect(items, isEmpty);
    });

    test('المصادر المعروفة من البيانات: المرسلين والذيل', () {
      final KnownSources sources = knownSourcesFrom(
        accounts: const <InsightAccount>[
          InsightAccount(
            id: 1,
            bankName: 'CIB',
            last4: '1234',
            balance: 0,
            accountType: 'bank_current',
          ),
        ],
        transactions: <Map<String, dynamic>>[
          tx(at: DateTime(2026, 12, 1, 10), sender: 'NBE', tail: '4321'),
        ],
      );
      expect(sources.tails, containsAll(<String>['1234', '4321']));
      expect(sources.senders, contains('NBE'));
    });

    testWidgets('الشاشة بتعرض السبب، والتأكيد بيشيل الرسالة', (
      WidgetTester tester,
    ) async {
      final InsightSnapshot snapshot = snapshotOf(
        <Map<String, dynamic>>[],
        pending: <ReviewMessage>[
          pendingMessage(
            id: 7,
            sender: '01099998888',
            body: 'تم خصم مبلغ 250.00 جم من بطاقة تنتهي بـ 9999',
          ),
        ],
      );
      ReviewMessage? confirmed;
      await _pump(
        tester,
        InsightPendingScreen(
          load: () async => snapshot,
          onConfirm: (ReviewMessage message) async => confirmed = message,
          onDismiss: (ReviewMessage message) async {},
        ),
      );
      expect(find.byKey(const Key('insight-pending-item-0')), findsOneWidget);
      expect(find.textContaining('مش معروف'), findsWidgets);
      expect(find.textContaining('احتيال'), findsOneWidget);

      await tester.tap(find.byKey(const Key('insight-pending-confirm-0')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      expect(confirmed?.id, 7);
      expect(find.byKey(const Key('insight-pending-item-0')), findsNothing);
    });

    test('الحكم الجاهز للاستيراد بياخد الذيل من نص الرسالة', () async {
      final InsightSourceVerdict known = await classifyIncomingSmsWith(
        sender: 'CIB',
        body: 'تم خصم مبلغ 250.00 جم من بطاقة تنتهي بـ 1234',
        accounts: () async => const <InsightAccount>[
          InsightAccount(
            id: 1,
            bankName: 'CIB',
            last4: '1234',
            balance: 0,
            accountType: 'bank_current',
          ),
        ],
        transactions: () async => <Map<String, dynamic>>[],
      );
      expect(known.isPending, isFalse);

      final InsightSourceVerdict unknown = await classifyIncomingSmsWith(
        sender: '01099998888',
        body: 'تم خصم مبلغ 250.00 جم من بطاقة تنتهي بـ 9999',
        accounts: () async => const <InsightAccount>[],
        transactions: () async => <Map<String, dynamic>>[],
      );
      expect(unknown.reason, InsightPendingReason.unknownSenderAndCard);
    });

    testWidgets('الشاشة: مفيش رسايل معلّقة من مصدر مجهول', (
      WidgetTester tester,
    ) async {
      await _pump(
        tester,
        InsightPendingScreen(
          load: () async => snapshotOf(<Map<String, dynamic>>[]),
        ),
      );
      expect(find.byKey(const Key('insight-pending-empty')), findsOneWidget);
    });
  });

  group('المسار — سطر التسجيل', () {
    test('المسار معرّفه الداخلي وعنوانه العربي', () {
      expect(insightTrack.id, 'insight');
      expect(insightTrack.arabicTitle, 'الفهم والتحليل');
      expect(insightTrack.buildSettingsRow, isNotNull);
    });

    testWidgets('الشاشة الجامعة بتعرض الأربع شاشات', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(const MaterialApp(home: InsightHubScreen()));
      await tester.pump();
      expect(find.byKey(const Key('insight-hub-anomaly')), findsOneWidget);
      expect(find.byKey(const Key('insight-hub-period')), findsOneWidget);
      expect(find.byKey(const Key('insight-hub-day')), findsOneWidget);
      expect(find.byKey(const Key('insight-hub-pending')), findsOneWidget);
      // مفيش اسم داخلي على الشاشة: لا مسار ولا ملف ولا كلاس.
      expect(find.textContaining('insight'), findsNothing);
    });

    testWidgets('صف الإعدادات بيفتح الشاشة الجامعة', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (BuildContext context) =>
                Scaffold(body: insightSettingsRow(context)),
          ),
        ),
      );
      await tester.pump();
      expect(find.byKey(const Key('insight-settings-row')), findsOneWidget);
      expect(find.text('الفهم والتحليل'), findsOneWidget);
      await tester.tap(find.byKey(const Key('insight-settings-row')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.byKey(const Key('insight-hub-anomaly')), findsOneWidget);
    });
  });
}
