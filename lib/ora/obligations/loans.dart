// البند ٣١: سلف لأشخاص بدفعات ونصيب.
//
// القاعدة اللي من ORA: «يُسجَّل نصيب كل شخص سلفة لك، ويُحسَب مصروفك بنصيبك
// فقط». يعني لما تدفع ١٠٠٠ جنيه في حاجة انت نصيبك فيها ٣٠٠: الـ٣٠٠ مصروفك،
// والـ٧٠٠ سلفة على الشخص.
//
// القرارات:
//   • السلفة ليها طرف واحد (شخص)، ومبلغ انت دفعته، ونصيبك انت منه.
//   • «الزيادة» = دفعت تاني لنفس الشخص. بتزيد اللي عليه، ومابتغيّرش مصروفك:
//     مصروفك اتحدد يوم ما دفعت النصيب.
//   • «السداد» = الشخص رجّعلك. بينقص اللي عليه، ومابيرجّعش مصروفك.
//   • اللي عليه = (المبلغ + الزيادات) − نصيبك − اللي رجّعه.
//   • السلفة بتتقفل لما اللي عليه يوصل صفر. الزيادة بعد ما اتقفلت بترجّعها
//     مفتوحة تاني، لأن الفلوس خرجت فعلًا.
import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import '../../money_format.dart';

/// نوع الحركة على السلفة.
enum LoanEventKind { increase, repayment }

extension LoanEventKindText on LoanEventKind {
  String get id => this == LoanEventKind.increase ? 'increase' : 'repayment';

  String get arabicLabel =>
      this == LoanEventKind.increase ? 'زيادة' : 'سداد';

  static LoanEventKind? fromId(String? value) {
    switch (value) {
      case 'increase':
        return LoanEventKind.increase;
      case 'repayment':
        return LoanEventKind.repayment;
    }
    return null;
  }
}

/// حركة واحدة على السلفة.
@immutable
class LoanEvent {
  const LoanEvent({
    required this.id,
    required this.loanId,
    required this.kind,
    required this.amount,
    required this.at,
    this.note,
  });

  final int id;
  final int loanId;
  final LoanEventKind kind;
  final double amount;
  final DateTime at;
  final String? note;
}

/// سلفة لشخص واحد.
@immutable
class Loan {
  const Loan({
    required this.id,
    required this.person,
    required this.principal,
    required this.myShare,
    required this.openedAt,
    this.events = const <LoanEvent>[],
    this.note,
    this.closedAt,
  });

  final int id;

  /// اسم الشخص. هو الطرف التاني في السلفة.
  final String person;

  /// اللي انت دفعته في الأصل.
  final double principal;

  /// نصيبك انت من اللي دفعته. ده اللي بيتحسب مصروف.
  final double myShare;
  final DateTime openedAt;
  final List<LoanEvent> events;
  final String? note;
  final DateTime? closedAt;

  double get increases => events
      .where((LoanEvent e) => e.kind == LoanEventKind.increase)
      .fold<double>(0, (double sum, LoanEvent e) => sum + e.amount);

  double get repayments => events
      .where((LoanEvent e) => e.kind == LoanEventKind.repayment)
      .fold<double>(0, (double sum, LoanEvent e) => sum + e.amount);

  /// اللي انت دفعته فعلًا للشخص (الأصل + الزيادات).
  double get paidOut => principal + increases;

  /// اللي على الشخص: اللي دفعته ناقص نصيبك، ناقص اللي رجّعه.
  double get outstanding =>
      math.max(0, paidOut - myShare - repayments).toDouble();

  /// مصروفك انت بس.
  double get myExpense => myShare;

  /// رجّعلك أكتر من اللي عليه؟ الرقم بيبان عشان ما يتغطاش.
  bool get overpaid => repayments > paidOut - myShare + 0.005;

  /// خلصت: مفيش حاجة عليه.
  bool get settled => outstanding <= 0.005;

  /// نسبة اللي رجع، ٠…١.
  double get repayProgress {
    final double lent = paidOut - myShare;
    if (lent <= 0) return 1;
    return (repayments / lent).clamp(0.0, 1.0);
  }
}

/// مشاكل السلفة قبل الحفظ. فاضية معناها سليمة.
List<String> loanProblems(Loan loan) {
  final List<String> problems = <String>[];
  if (loan.person.trim().isEmpty) {
    problems.add('اكتب اسم الشخص.');
  }
  if (loan.principal <= 0) {
    problems.add('المبلغ لازم يكون أكبر من صفر.');
  }
  if (loan.myShare < 0) {
    problems.add('نصيبك مابيكونش سالب.');
  }
  if (loan.myShare > loan.principal + 0.005) {
    problems.add('نصيبك أكبر من المبلغ اللي دفعته.');
  }
  return problems;
}

/// مشاكل حركة جديدة على سلفة قايمة.
String? loanEventProblem(Loan loan, LoanEventKind kind, double amount) {
  if (amount <= 0) return 'المبلغ لازم يكون أكبر من صفر.';
  if (kind == LoanEventKind.repayment && amount > loan.outstanding + 0.005) {
    return 'السداد أكبر من اللي عليه (${formatMoney(loan.outstanding)}).';
  }
  return null;
}

/// إجماليات صفحة السلف: المفتوح واللي رجع ومصروفك.
@immutable
class LoanSummary {
  const LoanSummary({
    required this.openLoans,
    required this.outstanding,
    required this.repaid,
    required this.myExpense,
  });

  final int openLoans;
  final double outstanding;
  final double repaid;

  /// مجموع نصيبك في كل السلف — ده اللي بيتحسب مصروف.
  final double myExpense;
}

LoanSummary loanSummary(List<Loan> loans) {
  double outstanding = 0;
  double repaid = 0;
  double mine = 0;
  int open = 0;
  for (final Loan loan in loans) {
    outstanding += loan.outstanding;
    repaid += loan.repayments;
    mine += loan.myExpense;
    if (!loan.settled) open++;
  }
  return LoanSummary(
    openLoans: open,
    outstanding: outstanding,
    repaid: repaid,
    myExpense: mine,
  );
}

/// ترتيب الصفحة: المفتوح الأول، وبعده الأحدث.
List<Loan> sortedLoans(List<Loan> loans) {
  final List<Loan> copy = List<Loan>.of(loans);
  copy.sort((Loan a, Loan b) {
    if (a.settled != b.settled) return a.settled ? 1 : -1;
    return b.openedAt.compareTo(a.openedAt);
  });
  return copy;
}
