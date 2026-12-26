// اختبارات مسار الالتزامات والأشخاص: بند لكل مجموعة.
//
// ٢٧ علّم مدفوع، ٢٨ كروت الائتمان والتذكير، ٣٠ الجمعية، ٣١ السلف، ٣٢ تقسيم
// الفاتورة. كل مجموعة بتختبر المنطق، واللي بيلمس شاشة بيختبر الشاشة نفسها
// بمخزن في الذاكرة (مفيش قاعدة ولا بلجن في الاختبارات دي).
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:smart_bank_tracker_egypt/main.dart' show DatabaseService;
import 'package:smart_bank_tracker_egypt/instalments.dart';
import 'package:smart_bank_tracker_egypt/money_format.dart';
import 'package:smart_bank_tracker_egypt/tracks/obligations/card_due.dart';
import 'package:smart_bank_tracker_egypt/tracks/obligations/gameya.dart';
import 'package:smart_bank_tracker_egypt/tracks/obligations/loans.dart';
import 'package:smart_bank_tracker_egypt/tracks/obligations/paid_marks.dart';
import 'package:smart_bank_tracker_egypt/tracks/obligations/paid_marks_page.dart';
import 'package:smart_bank_tracker_egypt/tracks/obligations/card_due_page.dart';
import 'package:smart_bank_tracker_egypt/tracks/obligations/gameya_page.dart';
import 'package:smart_bank_tracker_egypt/tracks/obligations/loans_page.dart';
import 'package:smart_bank_tracker_egypt/tracks/obligations/split_bill.dart';
import 'package:smart_bank_tracker_egypt/tracks/obligations/split_bill_page.dart';
import 'package:smart_bank_tracker_egypt/tracks/obligations/store.dart';
import 'package:smart_bank_tracker_egypt/tracks/obligations/track.dart';

import 'obligations_fakes.dart';

void main() {
  final DateTime now = DateTime(2026, 12, 17, 12);

  group('٢٧ — علّم مدفوع بلمسة', () {
    test('اللمسة بتكتب علامة واحدة، والتانية بتقول مدفوع بالفعل', () {
      final MarkPaidResult first = markPaid(
        marks: <PaidMark>[],
        kind: ObligationKind.subscription,
        sourceId: 4,
        periodKey: periodKeyFor(DateTime(2026, 12, 20)),
        amount: 200,
        now: now,
      );
      expect(first.outcome, MarkPaidOutcome.recorded);
      expect(first.marks.length, 1);

      final MarkPaidResult second = markPaid(
        marks: first.marks,
        kind: ObligationKind.subscription,
        sourceId: 4,
        periodKey: periodKeyFor(DateTime(2026, 12, 20)),
        amount: 200,
        now: now.add(const Duration(days: 1)),
      );
      expect(second.outcome, MarkPaidOutcome.alreadyPaid);
      expect(second.marks.length, 1, reason: 'لمسة تانية مابتضيفش علامة');
      expect(second.changed, isFalse);
    });

    test('الشهر الجاي بيبدأ نضيف', () {
      final MarkPaidResult december = markPaid(
        marks: <PaidMark>[],
        kind: ObligationKind.instalment,
        sourceId: 1,
        periodKey: periodKeyFor(DateTime(2026, 12, 5)),
        amount: 500,
        now: now,
      );
      final MarkPaidResult january = markPaid(
        marks: december.marks,
        kind: ObligationKind.instalment,
        sourceId: 1,
        periodKey: periodKeyFor(DateTime(2027, 1, 5)),
        amount: 500,
        now: now,
      );
      expect(january.outcome, MarkPaidOutcome.recorded);
      expect(january.marks.length, 2);
    });

    test('القايمة فيها الأقساط والاشتراكات، وحالتها من العلامات', () {
      final FakeRepo repo = FakeRepo()
        ..plans = <InstalmentPlan>[plan(1, 500, DateTime(2026, 12, 20))]
        ..subscriptions = <Map<String, dynamic>>[
          subscription(9, 200, DateTime(2026, 12, 25)),
        ];
      final List<BillRow> rows = billRows(
        plans: repo.plans,
        subscriptions: repo.subscriptions,
        marks: const <PaidMark>[],
        now: now,
      );
      expect(rows.length, 2);
      expect(
        rows.where((BillRow r) => r.kind == ObligationKind.instalment).length,
        1,
      );
      expect(
        rows.where((BillRow r) => r.kind == ObligationKind.subscription).length,
        1,
      );
      expect(rows.every((BillRow r) => !r.paid), isTrue);
      final BillSummary summary = billSummary(rows, now);
      expect(summary.total, 700);
      expect(summary.paidTotal, 0);
      expect(summary.remaining, 700);
    });

    test('الحركة المسجّلة بنفس المبلغ في الشهر بتظهر، ومابتتخصمش تاني', () {
      final BillRow bill = BillRow(
        kind: ObligationKind.subscription,
        sourceId: 9,
        name: 'نتفليكس',
        mark: 'نت',
        amount: 200,
        dueDate: DateTime(2026, 12, 25),
        paid: false,
      );
      expect(
        expenseAlreadyRecorded(
          bill: bill,
          transactions: <Map<String, dynamic>>[
            <String, dynamic>{
              'type': 'debit',
              'amount': 200.0,
              'received_at': '2026-12-25T10:00:00.000',
            },
          ],
        ),
        isTrue,
      );
      expect(
        expenseAlreadyRecorded(
          bill: bill,
          transactions: <Map<String, dynamic>>[
            <String, dynamic>{
              'type': 'debit',
              'amount': 200.0,
              'received_at': '2026-11-25T10:00:00.000',
            },
          ],
        ),
        isFalse,
        reason: 'نفس المبلغ في شهر تاني مش نفس الدفعة',
      );
    });

    testWidgets('الشاشة: لمسة واحدة بتعلّم مدفوع من غير مصروف', (
      WidgetTester tester,
    ) async {
      final FakeRepo repo = FakeRepo()
        ..plans = <InstalmentPlan>[plan(1, 500, DateTime(2026, 12, 20))]
        ..subscriptions = <Map<String, dynamic>>[
          subscription(9, 200, DateTime(2026, 12, 25)),
        ];
      await pumpPage(tester, PaidMarksPage(repository: repo, now: now));

      expect(find.textContaining('مفيش خصم مرتين'), findsOneWidget);
      final Finder button = find.byKey(
        const Key('mark-paid-subscription-9-2026-12'),
      );
      expect(button, findsOneWidget);
      await tester.tap(button);
      await tester.pumpAndSettle();

      expect(repo.marks.length, 1, reason: 'علامة واحدة للالتزام ده');
      expect(find.textContaining('من غير ما يتسجل مصروف'), findsOneWidget);
      expect(find.text('مدفوع'), findsOneWidget);
      expectNoLatinLetters(tester);
    });
  });

  group('٢٨ — كروت الائتمان بموعد سداد وتذكير', () {
    test('موعد السداد الجاي بيتحسب صح، والشهر القصير بيقص اليوم', () {
      expect(nextDueDate(20, DateTime(2026, 12, 17)), DateTime(2026, 12, 20));
      expect(nextDueDate(10, DateTime(2026, 12, 17)), DateTime(2027, 1, 10));
      expect(
        nextDueDate(31, DateTime(2026, 4, 5)),
        DateTime(2026, 4, 30),
        reason: 'أبريل ٣٠ يوم',
      );
      expect(nextDueDate(null, now), isNull);
      expect(daysUntilDue(20, DateTime(2026, 12, 17)), 3);
    });

    test('المتاح = الحد − اللي على الكارت', () {
      const CardTerms card = CardTerms(
        accountId: 1,
        cardName: 'بنك مصر',
        last4: '1234',
        used: 2000,
        creditLimit: 15000,
      );
      expect(card.availableLimit, 13000);
      const CardTerms noLimit = CardTerms(
        accountId: 2,
        cardName: 'CIB',
        last4: '9999',
        used: 500,
      );
      expect(noLimit.availableLimit, isNull);
      expect(noLimit.hasDueDay, isFalse);
    });

    test('التذكير اللي وقته فات بيقول إنه مش هيتنبه', () {
      final CardTerms card = CardTerms(
        accountId: 1,
        cardName: 'بنك مصر',
        last4: '1234',
        used: 2000,
        creditLimit: 15000,
        dueDay: 18,
        minimumDue: 300,
      );
      final CardReminderStatus status = cardReminderStatus(
        terms: card,
        now: DateTime(2026, 12, 17, 12),
      );
      expect(status.state, CardReminderState.past);
      expect(status.willFire, isFalse);
      expect(status.text, contains('مش هيتنبه'));
    });

    test('التذكير المتظبط: ٩ الصبح قبل الموعد بيومين', () {
      final CardTerms card = CardTerms(
        accountId: 1,
        cardName: 'بنك مصر',
        last4: '1234',
        used: 2000,
        creditLimit: 15000,
        dueDay: 20,
        minimumDue: 300,
        reminderDaysBefore: 2,
      );
      final CardReminderStatus status = cardReminderStatus(
        terms: card,
        now: DateTime(2026, 12, 17, 12),
      );
      expect(status.state, CardReminderState.scheduled);
      expect(status.at, DateTime(2026, 12, 18, 9));
      expect(status.willFire, isTrue);
    });

    test('إذن مقفول أو رفض من النظام: الحالة بتقول مش هيتنبه', () {
      const CardReminderStatus planned = CardReminderStatus(
        state: CardReminderState.scheduled,
        text: 'التنبيه متظبط',
        at: null,
      );
      final CardReminderStatus denied = cardReminderAfterAttempt(
        planned: planned,
        permissionGranted: false,
        scheduled: false,
      );
      expect(denied.state, CardReminderState.noPermission);
      expect(denied.text, contains('مش هيتنبه'));
      final CardReminderStatus failed = cardReminderAfterAttempt(
        planned: planned,
        permissionGranted: true,
        scheduled: false,
      );
      expect(failed.state, CardReminderState.failed);
      expect(failed.text, contains('مش هيتنبه'));
    });

    testWidgets('الشاشة: كارت بيوري المتاح، والتذكير المقفول بيقول كده', (
      WidgetTester tester,
    ) async {
      final FakeRepo repo = FakeRepo()
        ..cards = <CardTerms>[
          const CardTerms(
            accountId: 1,
            cardName: 'بنك مصر',
            last4: '1234',
            used: 2000,
            creditLimit: 15000,
            dueDay: 20,
            minimumDue: 300,
          ),
          const CardTerms(
            accountId: 2,
            cardName: 'بنك القاهرة',
            last4: '9999',
            used: 500,
            creditLimit: 8000,
            dueDay: 18,
            minimumDue: 150,
          ),
        ];
      await pumpPage(
        tester,
        CardDuePage(repository: repo, now: now, scheduler: FakeScheduler()),
      );

      expect(find.text(formatMoney(13000)), findsOneWidget);
      expect(find.textContaining('بعد 3 أيام'), findsOneWidget);
      expect(find.byKey(const Key('card-reminder-2')), findsOneWidget);
      final String past = tester
          .widget<Text>(find.byKey(const Key('card-reminder-2')))
          .data!;
      expect(
        past,
        contains('مش هيتنبه'),
        reason: 'تذكير وقته فات مايقولش إنه متظبط',
      );

      await tester.tap(find.byKey(const Key('card-remind-1')));
      await tester.pumpAndSettle();
      final String scheduled = tester
          .widget<Text>(find.byKey(const Key('card-reminder-1')))
          .data!;
      expect(scheduled, contains('متظبط'));
      expectNoLatinLetters(tester);
    });

    testWidgets('الشاشة: إذن مقفول بيظهر كنص مش هيتنبه', (
      WidgetTester tester,
    ) async {
      final FakeRepo repo = FakeRepo()
        ..cards = <CardTerms>[
          const CardTerms(
            accountId: 1,
            cardName: 'بنك مصر',
            last4: '1234',
            used: 2000,
            creditLimit: 15000,
            dueDay: 20,
            minimumDue: 300,
          ),
        ];
      await pumpPage(
        tester,
        CardDuePage(
          repository: repo,
          now: now,
          scheduler: FakeScheduler(permission: false),
        ),
      );
      await tester.tap(find.byKey(const Key('card-remind-1')));
      await tester.pumpAndSettle();
      final String text = tester
          .widget<Text>(find.byKey(const Key('card-reminder-1')))
          .data!;
      expect(text, contains('مش هيتنبه'));
    });
  });

  group('٣٠ — الجمعية بأدوار ومدير', () {
    Gameya sample({DateTime? stopped}) => Gameya(
      id: 1,
      name: 'جمعية الشغل',
      shareAmount: 200,
      monthlyDay: 5,
      startMonth: DateTime(2026, 10, 1),
      adminName: 'أحمد',
      members: const <GameyaMember>[
        GameyaMember(name: 'أحمد'),
        GameyaMember(name: 'محمود'),
        GameyaMember(name: 'سارة', shares: 2),
      ],
      stoppedAt: stopped,
    );

    test('عدد الأدوار = عدد الأسهم، واللي معاه سهمين بياخد دورين', () {
      final Gameya gameya = sample();
      expect(gameya.totalShares, 4);
      expect(gameyaTurnNames(gameya), <String>[
        'أحمد',
        'محمود',
        'سارة',
        'سارة',
      ]);
      expect(gameya.pot, 800);
    });

    test('القبض مربوط بالتقويم: شهر لكل دور', () {
      final Gameya gameya = sample();
      expect(gameyaPayoutDate(gameya, 0), DateTime(2026, 10, 5));
      expect(gameyaPayoutDate(gameya, 2), DateTime(2026, 12, 5));
      expect(gameyaPayoutDate(gameya, 3), DateTime(2027, 1, 5));
      final GameyaSummary summary = gameyaSummary(gameya, now);
      expect(summary.collectedTurns, 3);
      expect(summary.totalTurns, 4);
      final GameyaTurn? next = nextGameyaTurn(gameya, now);
      expect(next?.memberName, 'سارة');
      expect(next?.date, DateTime(2027, 1, 5));
      expect(gameyaState(gameya, now), GameyaState.running);
    });

    test('المدير بيوقف الجمعية، ومفيش قبض بعد الإيقاف', () {
      final Gameya gameya = sample(stopped: DateTime(2026, 11, 20));
      expect(gameyaState(gameya, now), GameyaState.stopped);
      final List<GameyaTurn> turns = gameyaTurns(gameya, now);
      expect(turns[0].collected, isTrue, reason: 'قبض قبل الإيقاف');
      expect(turns[1].collected, isTrue, reason: 'قبض قبل الإيقاف');
      expect(turns[2].collected, isFalse, reason: 'بعد الإيقاف مفيش قبض');
      expect(turns[3].collected, isFalse);
      expect(gameyaNextPayoutLabel(gameya, now), contains('موقوفة'));
    });

    test('المدخلات الغلط بتتقال، مابتتصلحش من عندنا', () {
      final Gameya broken = Gameya(
        id: 0,
        name: '',
        shareAmount: 0,
        monthlyDay: 40,
        startMonth: DateTime(2026, 10, 1),
        adminName: '',
        members: const <GameyaMember>[
          GameyaMember(name: 'أحمد', shares: 0),
          GameyaMember(name: 'أحمد'),
        ],
      );
      final List<String> problems = gameyaProblems(broken);
      expect(problems, contains('اكتب اسم الجمعية.'));
      expect(problems, contains('مبلغ السهم لازم يكون أكبر من صفر.'));
      expect(problems, contains('يوم القبض لازم يكون من 1 لـ 31.'));
      expect(problems.any((String p) => p.contains('مكتوب مرتين')), isTrue);
    });

    testWidgets('الشاشة: قيمة القبض والدور الجاي والأسهم', (
      WidgetTester tester,
    ) async {
      final FakeRepo repo = FakeRepo()..gameyas = <Gameya>[sample()];
      await pumpPage(tester, GameyaPage(repository: repo, now: now));

      expect(find.text('جمعية الشغل'), findsOneWidget);
      expect(find.text(formatMoney(800)), findsOneWidget);
      expect(find.textContaining('3 من 4 دور قبضوا'), findsOneWidget);
      expect(find.textContaining('5 يناير'), findsWidgets);
      expect(find.textContaining('ماشية'), findsOneWidget);
      expectNoLatinLetters(tester);
    });

    testWidgets('الشاشة: الإيقاف بيتم بعد تأكيد', (WidgetTester tester) async {
      final FakeRepo repo = FakeRepo()..gameyas = <Gameya>[sample()];
      await pumpPage(tester, GameyaPage(repository: repo, now: now));
      await tester.tap(find.byKey(const Key('gameya-stop-1')));
      await tester.pumpAndSettle();
      expect(find.text('أوقف الجمعية؟'), findsOneWidget);
      await tester.tap(find.widgetWithText(FilledButton, 'أوقف'));
      await tester.pumpAndSettle();
      expect(repo.gameyas.single.stoppedAt, now);
      expect(find.textContaining('موقوفة'), findsWidgets);
    });
  });

  group('٣١ — السلف بدفعات ونصيب', () {
    Loan loan({List<LoanEvent> events = const <LoanEvent>[]}) => Loan(
      id: 1,
      person: 'أحمد',
      principal: 1000,
      myShare: 300,
      openedAt: DateTime(2026, 12, 1),
      events: events,
    );

    test('مصروفك بنصيبك بس، واللي عليه = المبلغ − نصيبك', () {
      final Loan item = loan();
      expect(item.myExpense, 300);
      expect(item.outstanding, 700);
      expect(item.settled, isFalse);
    });

    test('الزيادة بتزوّد اللي عليه، والسداد بينقصه', () {
      final Loan withIncrease = loan(
        events: <LoanEvent>[
          LoanEvent(
            id: 1,
            loanId: 1,
            kind: LoanEventKind.increase,
            amount: 200,
            at: DateTime(2026, 12, 5),
          ),
        ],
      );
      expect(withIncrease.outstanding, 900);
      expect(withIncrease.myExpense, 300, reason: 'الزيادة مش مصروف جديد');

      final Loan repaid = loan(
        events: <LoanEvent>[
          LoanEvent(
            id: 2,
            loanId: 1,
            kind: LoanEventKind.repayment,
            amount: 900,
            at: DateTime(2026, 12, 10),
          ),
        ],
      );
      expect(repaid.outstanding, 0);
      expect(repaid.settled, isTrue);
      expect(repaid.repayProgress, 1);
    });

    test('السداد الأكبر من اللي عليه بيترفض برسالة', () {
      final Loan item = loan();
      expect(loanEventProblem(item, LoanEventKind.repayment, 800), isNotNull);
      expect(loanEventProblem(item, LoanEventKind.repayment, 700), isNull);
      expect(loanEventProblem(item, LoanEventKind.increase, 0), isNotNull);
    });

    test('الإجماليات بتجمع نصيبي من كل السلف', () {
      final LoanSummary summary = loanSummary(<Loan>[loan()]);
      expect(summary.myExpense, 300);
      expect(summary.outstanding, 700);
      expect(summary.openLoans, 1);
    });

    testWidgets('الشاشة: اللي عليه ومصروفك', (WidgetTester tester) async {
      final FakeRepo repo = FakeRepo()..loans = <Loan>[loan()];
      await pumpPage(tester, LoansPage(repository: repo, now: now));
      expect(find.text('أحمد'), findsOneWidget);
      expect(find.text(formatMoney(700)), findsWidgets);
      expect(find.text(formatMoney(300)), findsWidgets);
      expect(find.textContaining('مصروفك هو نصيبك'), findsOneWidget);
      expectNoLatinLetters(tester);
    });

    testWidgets('الشاشة: تسجيل سداد بيقلل اللي عليه', (
      WidgetTester tester,
    ) async {
      final FakeRepo repo = FakeRepo()..loans = <Loan>[loan()];
      await pumpPage(tester, LoansPage(repository: repo, now: now));
      await tester.tap(find.byKey(const Key('loan-repay-1')));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).last, '700');
      await tester.tap(find.text('سجّل'));
      await tester.pumpAndSettle();
      expect(repo.loans.single.repayments, 700);
      expect(find.text('خلصت'), findsOneWidget);
    });
  });

  group('٣٢ — تقسيم فاتورة برسالة جاهزة', () {
    BillSplit sample() => BillSplit(
      id: 1,
      title: 'عشاء الجمعة',
      total: 450,
      payer: 'سامي',
      reference: '4821',
      createdAt: DateTime(2026, 12, 15),
      shares: const <SplitShare>[
        SplitShare(person: 'أحمد', amount: 150),
        SplitShare(person: 'محمود', amount: 150),
        SplitShare(person: 'سامي', amount: 150),
      ],
    );

    test('القسمة بالقرش بتجمع على إجمالي الفاتورة بالظبط', () {
      final List<double> three = splitAmounts(100, 3);
      expect(three.length, 3);
      expect(three.reduce((double a, double b) => a + b), closeTo(100, 0.0001));
      expect(three.first, 33.34);
      expect(splitAmounts(450, 3), <double>[150, 150, 150]);
      expect(splitAmounts(0, 3), isEmpty);
    });

    test('التتبع: اللي اتلمّ واللي لسه', () {
      final BillSplit split = sample().copyWith(
        shares: const <SplitShare>[
          SplitShare(person: 'أحمد', amount: 150, paid: true),
          SplitShare(person: 'محمود', amount: 150),
          SplitShare(person: 'أحمد', amount: 150),
        ],
      );
      final SplitTotals totals = splitTotals(split);
      expect(totals.collected, 150);
      expect(totals.outstanding, 300);
      expect(totals.paidCount, 1);
      expect(totals.peopleCount, 3);
    });

    test('الرسالة عربي وفيها المبالغ من الفورمات المشترك', () {
      final String text = splitMessage(sample());
      expect(text, contains('عشاء الجمعة'));
      expect(text, contains(formatMoney(450)));
      expect(text, contains('أحمد'));
      expect(text, contains('4821'));
      expect(
        RegExp('[A-Za-z]').hasMatch(text),
        isFalse,
        reason: 'الرسالة اللي بتتبعت عربي وأرقام 123',
      );
    });

    test('مفيش شير من غير موافقة على النص ده بالظبط', () async {
      final FakeLauncher launcher = FakeLauncher();
      final ShareGate gate = ShareGate();
      final BillSplit split = sample();
      final PreparedShare prepared = prepareSplitShare(split, 'أحمد');

      final ShareOutcome refused = await sharePrepared(
        gate: gate,
        share: prepared,
        launcher: launcher,
      );
      expect(refused, ShareOutcome.needsApproval);
      expect(launcher.sent, isEmpty, reason: 'مفيش حاجة اتبعتت من غير موافقة');

      gate.approve(prepared);
      final ShareOutcome launched = await sharePrepared(
        gate: gate,
        share: prepared,
        launcher: launcher,
      );
      expect(launched, ShareOutcome.launched);
      expect(launcher.sent.single.text, splitMessage(split));

      // تغيير المستلم بعد الموافقة بيلغيها.
      final PreparedShare other = prepareSplitShare(split, 'محمود');
      final ShareOutcome afterChange = await sharePrepared(
        gate: gate,
        share: other,
        launcher: launcher,
      );
      expect(afterChange, ShareOutcome.needsApproval);
      expect(launcher.sent.length, 1);
    });

    testWidgets(
      'الشاشة: الرسالة بتتعرض بنصها، والزرار مابيشتغلش قبل الموافقة',
      (WidgetTester tester) async {
        final FakeRepo repo = FakeRepo()..splits = <BillSplit>[sample()];
        final FakeLauncher launcher = FakeLauncher();
        await pumpPage(
          tester,
          SplitBillPage(repository: repo, now: now, launcher: launcher),
        );

        expect(find.textContaining('لسه'), findsOneWidget);
        await tester.tap(find.byKey(const Key('split-share-1')));
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('split-share-preview')), findsOneWidget);
        final String preview = tester
            .widget<Text>(find.byKey(const Key('split-share-preview')))
            .data!;
        expect(preview, splitMessage(sample()));

        // زرار الشير مقفول قبل الموافقة.
        await tester.tap(find.widgetWithText(FilledButton, 'شارك'));
        await tester.pumpAndSettle();
        expect(launcher.sent, isEmpty);

        await tester.enterText(find.byType(TextField).first, 'أحمد');
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('split-share-approve')));
        await tester.pumpAndSettle();
        await tester.tap(find.widgetWithText(FilledButton, 'شارك'));
        await tester.pumpAndSettle();

        expect(launcher.sent.single.recipient, 'أحمد');
        expect(repo.splits.single.sharedAt, now);
        expect(repo.splits.single.sharedWith, 'أحمد');
        expectNoLatinLetters(tester);
      },
    );
  });

  group('المسار ونقطة التسجيل', () {
    test('المسار مسجّل بعنوان عربي وصف إعدادات', () {
      expect(oraObligationsTrack.id, 'obligations');
      expect(oraObligationsTrack.arabicTitle, 'الالتزامات والأشخاص');
      expect(oraObligationsTrack.buildSettingsRow, isNotNull);
    });

    testWidgets('صف الإعدادات بيفتح صفحة المسار', (WidgetTester tester) async {
      await pumpPage(
        tester,
        Scaffold(
          body: ListView(
            children: <Widget>[ObligationsSettingsRow(repository: FakeRepo())],
          ),
        ),
      );
      expect(find.text('الالتزامات والأشخاص'), findsOneWidget);
      await tester.tap(find.byKey(const Key('settings-ora-obligations')));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const Key('obligations-entry-علّم مدفوع')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('obligations-entry-الجمعية')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('obligations-entry-تقسيم فاتورة')),
        findsOneWidget,
      );
      expectNoLatinLetters(tester);
    });
  });

  group('التخزين على قاعدة التطبيق', () {
    late DatabaseService service;
    late SqliteObligationsRepository repo;

    setUpAll(() async {
      TestWidgetsFlutterBinding.ensureInitialized();
      sqfliteFfiInit();
      databaseFactory = databaseFactoryFfi;
      service = await DatabaseService.openForTesting();
    });

    setUp(() {
      repo = SqliteObligationsRepository(open: () => service.database);
    });

    test('العلامة بتتكتب مرة واحدة، والتراجع بيمسحها', () async {
      final PaidMark mark = PaidMark(
        kind: ObligationKind.instalment,
        sourceId: 7,
        periodKey: '2026-12',
        amount: 100,
        paidAt: now,
      );
      expect(await repo.saveMark(mark), MarkPaidOutcome.recorded);
      expect(
        await repo.saveMark(mark),
        MarkPaidOutcome.alreadyPaid,
        reason: 'لمسة تانية على نفس الشهر مابتضيفش صف',
      );
      expect((await repo.loadMarks()).length, 1);
      await repo.deleteMark(mark);
      expect(await repo.loadMarks(), isEmpty);
    });

    test('الجمعية والسلفة والتقسيم بيرجعوا زي ما اتكتبوا', () async {
      final Gameya saved = await repo.saveGameya(
        Gameya(
          id: 0,
          name: 'جمعية الشغل',
          shareAmount: 200,
          monthlyDay: 5,
          startMonth: DateTime(2026, 10, 1),
          adminName: 'أحمد',
          members: const <GameyaMember>[
            GameyaMember(name: 'أحمد'),
            GameyaMember(name: 'سارة', shares: 2),
          ],
        ),
      );
      final List<Gameya> gameyas = await repo.loadGameyas();
      expect(gameyas.single.name, 'جمعية الشغل');
      expect(gameyas.single.totalShares, 3);
      expect(gameyas.single.id, saved.id);

      final Loan loan = await repo.saveLoan(
        Loan(
          id: 0,
          person: 'أحمد',
          principal: 1000,
          myShare: 300,
          openedAt: now,
        ),
      );
      await repo.addLoanEvent(
        loanId: loan.id,
        kind: LoanEventKind.repayment,
        amount: 400,
        at: now,
      );
      final Loan loaded = (await repo.loadLoans()).single;
      expect(loaded.outstanding, 300);
      expect(loaded.myExpense, 300);

      final BillSplit split = await repo.saveSplit(
        BillSplit(
          id: 0,
          title: 'عشاء',
          total: 300,
          payer: 'أحمد',
          reference: '1234',
          createdAt: now,
          shares: const <SplitShare>[
            SplitShare(person: 'أحمد', amount: 150),
            SplitShare(person: 'محمود', amount: 150),
          ],
        ),
      );
      await repo.setSplitSharePaid(
        splitId: split.id,
        person: 'أحمد',
        paid: true,
        at: now,
      );
      await repo.markSplitShared(splitId: split.id, recipient: 'أحمد', at: now);
      final BillSplit loadedSplit = (await repo.loadSplits()).single;
      expect(splitTotals(loadedSplit).collected, 150);
      expect(loadedSplit.sharedWith, 'أحمد');
      expect(loadedSplit.shares.length, 2);
    });

    test('شروط الكارت بتتحفظ وبتترجع', () async {
      await service.addAccount(
        bankName: 'بنك مصر',
        accountType: 'credit_card',
        last4: '1234',
        initialBalance: 2000,
        creditLimit: 15000,
      );
      final CardTerms before = (await repo.loadCards()).single;
      expect(before.availableLimit, 13000);
      await repo.saveCardTerms(
        accountId: before.accountId,
        dueDay: 20,
        statementDay: 5,
        minimumDue: 300,
        reminderDaysBefore: 2,
        reminderEnabled: true,
      );
      final CardTerms after = (await repo.loadCards()).single;
      expect(after.dueDay, 20);
      expect(after.minimumDue, 300);
      expect(nextDueDate(after.dueDay, now), DateTime(2026, 12, 20));
    });
  });
}
