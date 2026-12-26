// مخازن وهمية للاختبارات: نفس عقد المخزن، من غير قاعدة ولا بلجن.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/app_theme.dart';
import 'package:smart_bank_tracker_egypt/instalments.dart';
import 'package:smart_bank_tracker_egypt/tracks/obligations/card_due.dart';
import 'package:smart_bank_tracker_egypt/tracks/obligations/gameya.dart';
import 'package:smart_bank_tracker_egypt/tracks/obligations/loans.dart';
import 'package:smart_bank_tracker_egypt/tracks/obligations/paid_marks.dart';
import 'package:smart_bank_tracker_egypt/tracks/obligations/reminders.dart';
import 'package:smart_bank_tracker_egypt/tracks/obligations/split_bill.dart';
import 'package:smart_bank_tracker_egypt/tracks/obligations/store.dart';

/// مخزن في الذاكرة: نفس العقد، من غير قاعدة.
class FakeRepo implements ObligationsRepository {
  List<PaidMark> marks = <PaidMark>[];
  List<InstalmentPlan> plans = <InstalmentPlan>[];
  List<Map<String, dynamic>> subscriptions = <Map<String, dynamic>>[];
  List<Map<String, dynamic>> transactions = <Map<String, dynamic>>[];
  List<CardTerms> cards = <CardTerms>[];
  List<Gameya> gameyas = <Gameya>[];
  List<Loan> loans = <Loan>[];
  List<BillSplit> splits = <BillSplit>[];
  int _id = 1;

  @override
  Future<List<PaidMark>> loadMarks() async => List<PaidMark>.of(marks);

  @override
  Future<MarkPaidOutcome> saveMark(PaidMark mark) async {
    if (marks.any(
      (PaidMark m) => m.sameAs(mark.kind, mark.sourceId, mark.periodKey),
    )) {
      return MarkPaidOutcome.alreadyPaid;
    }
    marks = <PaidMark>[...marks, mark];
    return MarkPaidOutcome.recorded;
  }

  @override
  Future<void> deleteMark(PaidMark mark) async {
    marks = <PaidMark>[
      for (final PaidMark m in marks)
        if (!m.sameAs(mark.kind, mark.sourceId, mark.periodKey)) m,
    ];
  }

  @override
  Future<ObligationSources> loadObligationSources() async => ObligationSources(
    plans: plans,
    subscriptions: subscriptions,
    transactions: transactions,
  );

  @override
  Future<List<CardTerms>> loadCards() async => List<CardTerms>.of(cards);

  @override
  Future<void> saveCardTerms({
    required int accountId,
    int? dueDay,
    int? statementDay,
    double? minimumDue,
    required int reminderDaysBefore,
    required bool reminderEnabled,
  }) async {
    cards = <CardTerms>[
      for (final CardTerms card in cards)
        if (card.accountId == accountId)
          card.copyWith(
            dueDay: dueDay,
            statementDay: statementDay,
            minimumDue: minimumDue,
            reminderDaysBefore: reminderDaysBefore,
            reminderEnabled: reminderEnabled,
          )
        else
          card,
    ];
  }

  @override
  Future<List<Gameya>> loadGameyas() async => List<Gameya>.of(gameyas);

  @override
  Future<Gameya> saveGameya(Gameya gameya) async {
    final Gameya saved = Gameya(
      id: gameya.id == 0 ? _id++ : gameya.id,
      name: gameya.name,
      shareAmount: gameya.shareAmount,
      monthlyDay: gameya.monthlyDay,
      startMonth: gameya.startMonth,
      members: gameya.members,
      adminName: gameya.adminName,
      stoppedAt: gameya.stoppedAt,
      createdAt: gameya.createdAt,
    );
    gameyas = <Gameya>[...gameyas, saved];
    return saved;
  }

  @override
  Future<void> stopGameya(int id, DateTime at) async {
    gameyas = <Gameya>[
      for (final Gameya gameya in gameyas)
        if (gameya.id == id) gameya.copyWith(stoppedAt: at) else gameya,
    ];
  }

  @override
  Future<List<Loan>> loadLoans() async => List<Loan>.of(loans);

  @override
  Future<Loan> saveLoan(Loan loan) async {
    final Loan saved = Loan(
      id: _id++,
      person: loan.person,
      principal: loan.principal,
      myShare: loan.myShare,
      openedAt: loan.openedAt,
    );
    loans = <Loan>[...loans, saved];
    return saved;
  }

  @override
  Future<LoanEvent> addLoanEvent({
    required int loanId,
    required LoanEventKind kind,
    required double amount,
    String? note,
    required DateTime at,
  }) async {
    final LoanEvent event = LoanEvent(
      id: _id++,
      loanId: loanId,
      kind: kind,
      amount: amount,
      at: at,
    );
    loans = <Loan>[
      for (final Loan loan in loans)
        if (loan.id == loanId)
          Loan(
            id: loan.id,
            person: loan.person,
            principal: loan.principal,
            myShare: loan.myShare,
            openedAt: loan.openedAt,
            events: <LoanEvent>[...loan.events, event],
          )
        else
          loan,
    ];
    return event;
  }

  @override
  Future<List<BillSplit>> loadSplits() async => List<BillSplit>.of(splits);

  @override
  Future<BillSplit> saveSplit(BillSplit split) async {
    final BillSplit saved = BillSplit(
      id: _id++,
      title: split.title,
      total: split.total,
      payer: split.payer,
      reference: split.reference,
      createdAt: split.createdAt,
      shares: split.shares,
    );
    splits = <BillSplit>[...splits, saved];
    return saved;
  }

  @override
  Future<void> setSplitSharePaid({
    required int splitId,
    required String person,
    required bool paid,
    required DateTime at,
  }) async {
    splits = <BillSplit>[
      for (final BillSplit split in splits)
        if (split.id == splitId)
          split.copyWith(
            shares: <SplitShare>[
              for (final SplitShare share in split.shares)
                if (share.person == person)
                  share.copyWith(paid: paid, paidAt: paid ? at : null)
                else
                  share,
            ],
          )
        else
          split,
    ];
  }

  @override
  Future<void> markSplitShared({
    required int splitId,
    required String recipient,
    required DateTime at,
  }) async {
    splits = <BillSplit>[
      for (final BillSplit split in splits)
        if (split.id == splitId)
          split.copyWith(sharedAt: at, sharedWith: recipient)
        else
          split,
    ];
  }
}

/// تنبيه مزيف: بيقول للنظام «قبلت» أو «رفضت» من غير أي بلجن.
class FakeScheduler implements ObligationReminderScheduler {
  FakeScheduler({this.permission = true, this.accepts = true});

  final bool permission;
  final bool accepts;
  int scheduled = 0;
  int cancelled = 0;

  @override
  Future<bool> ensurePermission() async => permission;

  @override
  Future<bool> schedule({
    required int id,
    required DateTime at,
    required String title,
    required String body,
  }) async {
    scheduled++;
    return accepts;
  }

  @override
  Future<void> cancel(int id) async => cancelled++;
}

/// مشير مزيف: بيسجّل النص اللي كان هيتشير، ومابيفتحش شيت النظام.
class FakeLauncher implements ShareLauncher {
  final List<PreparedShare> sent = <PreparedShare>[];

  @override
  Future<void> launch(PreparedShare share) async => sent.add(share);
}

InstalmentPlan plan(int id, double monthly, DateTime start, {int paid = 0}) =>
    InstalmentPlan(
      id: id,
      providerName: 'فاليو',
      providerMark: 'ف',
      monthlyAmount: monthly,
      instalmentCount: 6,
      paidCount: paid,
      startDate: start,
    );

Map<String, dynamic> subscription(int id, double amount, DateTime next) =>
    <String, dynamic>{
      'id': id,
      'label': 'نتفليكس',
      'amount': amount,
      'billing_day': next.day,
      'cadence_days': 30,
      'enabled': 1,
      'next_due_at': next.toIso8601String(),
    };

/// كل النصوص الظاهرة على الشاشة، عشان نتأكد إنها عربي وأرقام 123.
List<String> visibleTexts(WidgetTester tester) {
  final List<String> out = <String>[];
  for (final Element element in find.byType(Text).evaluate()) {
    final Text widget = element.widget as Text;
    final String? data = widget.data;
    if (data != null) out.add(data);
    final InlineSpan? span = widget.textSpan;
    if (span != null) out.add(span.toPlainText());
  }
  return out;
}

void expectNoLatinLetters(WidgetTester tester) {
  for (final String text in visibleTexts(tester)) {
    expect(
      RegExp('[A-Za-z]').hasMatch(text),
      isFalse,
      reason: 'نص فيه حروف لاتينية على الشاشة: «$text»',
    );
  }
}

Future<void> pumpPage(WidgetTester tester, Widget page) async {
  await tester.pumpWidget(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      home: page,
    ),
  );
  await tester.pumpAndSettle();
}
