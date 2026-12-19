// البند ٣٠: جمعية بأسهم وأدوار ومدير وقبض مربوط بالتقويم.
//
// «جمعية» في التطبيق كانت اسم تصنيف وبس. اللي هنا الجمعية نفسها: عدد أسهم،
// وكل سهم له دور في شهر، والقبض بيتحرك مع التقويم.
//
// القرارات:
//   • عدد الأدوار = عدد الأسهم. اللي معاه سهمين بيقبض مرتين، في شهرين.
//   • قيمة القبض = مبلغ السهم × عدد الأسهم كلها. مفيش فايدة ولا رسوم ولا
//     قسمة: الجمعية بتجمع اللي اتكتب وبس.
//   • كل شهر ليه يوم قبض، مقصوص على آخر يوم في الشهر (٣١ في شهر ٣٠ يوم = ٣٠)،
//     فالموعد ما بيقفزش للي بعده.
//   • المدير هو اللي بيدير الجمعية، و«أوقف الجمعية» بيمنع أي قبض بعد لحظة
//     الإيقاف. اللي قبض قبل كده بيفضل قبض، واللي ما قبضش بيظهر إنه ما قبضش.
//   • الجمعية اللي كل أدوارها عدّت بتتقفل لوحدها؛ مفيش أدوار بتتولّد بعد آخر
//     سهم.
import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import '../../instalments.dart' show addMonths, shortArabicDate;

/// سهم واحد في الجمعية: اسم الشخص وعدد الأسهم اللي معاه.
@immutable
class GameyaMember {
  const GameyaMember({required this.name, this.shares = 1});

  final String name;
  final int shares;
}

/// الجمعية زي ما الشاشة بتقراها.
@immutable
class Gameya {
  const Gameya({
    required this.id,
    required this.name,
    required this.shareAmount,
    required this.monthlyDay,
    required this.startMonth,
    required this.members,
    required this.adminName,
    this.stoppedAt,
    this.createdAt,
  });

  final int id;
  final String name;

  /// مبلغ السهم الواحد في الشهر.
  final double shareAmount;

  /// يوم القبض في الشهر (١…٣١، ومقصوص على آخر يوم).
  final int monthlyDay;

  /// أول شهر في الجمعية (أول يوم فيه).
  final DateTime startMonth;
  final List<GameyaMember> members;

  /// اسم اللي بيديرها.
  final String adminName;

  /// لو المدير أوقفها.
  final DateTime? stoppedAt;
  final DateTime? createdAt;

  int get totalShares =>
      members.fold<int>(0, (int sum, GameyaMember m) => sum + math.max(0, m.shares));

  /// قيمة القبض: مبلغ السهم × كل الأسهم.
  double get pot => shareAmount * totalShares;

  /// اللي العضو بيدفعه كل شهر.
  double contributionOf(GameyaMember member) =>
      shareAmount * math.max(0, member.shares);

  bool get stopped => stoppedAt != null;

  Gameya copyWith({
    String? name,
    double? shareAmount,
    int? monthlyDay,
    DateTime? startMonth,
    List<GameyaMember>? members,
    String? adminName,
    DateTime? stoppedAt,
    bool clearStop = false,
  }) =>
      Gameya(
        id: id,
        name: name ?? this.name,
        shareAmount: shareAmount ?? this.shareAmount,
        monthlyDay: monthlyDay ?? this.monthlyDay,
        startMonth: startMonth ?? this.startMonth,
        members: members ?? this.members,
        adminName: adminName ?? this.adminName,
        stoppedAt: clearStop ? null : (stoppedAt ?? this.stoppedAt),
        createdAt: createdAt,
      );
}

/// دور واحد في الجمعية: شهر، وصاحبه، وحالته.
@immutable
class GameyaTurn {
  const GameyaTurn({
    required this.index,
    required this.memberName,
    required this.date,
    required this.collected,
  });

  /// رقم الدور من ١.
  final int index;
  final String memberName;

  /// يوم القبض.
  final DateTime date;

  /// الدور ده قبض خلاص؟ (اليوم عدّى والجمعية ما كانتش موقوفة قبله)
  final bool collected;
}

DateTime _dayInMonth(int year, int month, int day) {
  final int lastDay = DateTime(year, month + 1, 0).day;
  return DateTime(year, month, day > lastDay ? lastDay : day);
}

/// الأدوار بالترتيب: كل سهم بياخد شهر، والأسماء بتتكرر بعدد الأسهم.
List<String> gameyaTurnNames(Gameya gameya) {
  final List<String> names = <String>[];
  for (final GameyaMember member in gameya.members) {
    for (int i = 0; i < math.max(0, member.shares); i++) {
      names.add(member.name);
    }
  }
  return names;
}

/// يوم القبض للدور [index] (من ٠): شهر البداية + index شهر، واليوم مقصوص.
DateTime gameyaPayoutDate(Gameya gameya, int index) {
  final DateTime month = addMonths(
      DateTime(gameya.startMonth.year, gameya.startMonth.month), index);
  return _dayInMonth(month.year, month.month, gameya.monthlyDay);
}

/// كل الأدوار وحالتها.
///
/// الدور قبض لو يومه عدّى (أو النهاردة) والجمعية ما كانتش موقوفة قبل اليوم ده.
/// الإيقاف بيمنع القبض اللي بعده، مش بيرجّع اللي حصل.
List<GameyaTurn> gameyaTurns(Gameya gameya, DateTime now) {
  final DateTime today = DateTime(now.year, now.month, now.day);
  final List<String> names = gameyaTurnNames(gameya);
  final DateTime? stopped = gameya.stoppedAt;
  final List<GameyaTurn> out = <GameyaTurn>[];
  for (int i = 0; i < names.length; i++) {
    final DateTime date = gameyaPayoutDate(gameya, i);
    final bool reached = !date.isAfter(today);
    final bool beforeStop =
        stopped == null || !date.isAfter(DateTime(stopped.year, stopped.month, stopped.day));
    out.add(GameyaTurn(
      index: i + 1,
      memberName: names[i],
      date: date,
      collected: reached && beforeStop,
    ));
  }
  return out;
}

/// الدور الجاي اللي لسه ما قبضش، أو null لو مفيش (خلصت أو موقوفة).
GameyaTurn? nextGameyaTurn(Gameya gameya, DateTime now) {
  // الجمعية الموقوفة مالهاش قبض جاي، حتى لو فيه دور لسه ما قبضش.
  if (gameya.stopped) return null;
  for (final GameyaTurn turn in gameyaTurns(gameya, now)) {
    if (!turn.collected) return turn;
  }
  return null;
}

/// الحالة اللي الشاشة بتكتبها فوق.
enum GameyaState { running, finished, stopped }

GameyaState gameyaState(Gameya gameya, DateTime now) {
  if (gameya.stopped) return GameyaState.stopped;
  final List<GameyaTurn> turns = gameyaTurns(gameya, now);
  if (turns.isNotEmpty && turns.every((GameyaTurn t) => t.collected)) {
    return GameyaState.finished;
  }
  return GameyaState.running;
}

String gameyaStateLabel(Gameya gameya, DateTime now) {
  switch (gameyaState(gameya, now)) {
    case GameyaState.running:
      return 'ماشية';
    case GameyaState.finished:
      return 'خلصت';
    case GameyaState.stopped:
      return 'موقوفة';
  }
}

/// «٢ من ٥ سهم» — نصّ الأسهم اللي تحت اسم العضو.
String gameyaSharesLabel(int joined, int total) => '$joined من $total سهم';

/// مشاكل الجمعية قبل الحفظ. القايمة فاضية معناها سليمة.
///
/// مش بنصلّح المدخلات بنفسنا: لو حد كتب صفر سهم أو مبلغ سالب، بنقول له.
List<String> gameyaProblems(Gameya gameya) {
  final List<String> problems = <String>[];
  if (gameya.name.trim().isEmpty) {
    problems.add('اكتب اسم الجمعية.');
  }
  if (gameya.adminName.trim().isEmpty) {
    problems.add('اكتب اسم اللي بيدير الجمعية.');
  }
  if (gameya.shareAmount <= 0) {
    problems.add('مبلغ السهم لازم يكون أكبر من صفر.');
  }
  if (gameya.monthlyDay < 1 || gameya.monthlyDay > 31) {
    problems.add('يوم القبض لازم يكون من 1 لـ 31.');
  }
  if (gameya.members.isEmpty) {
    problems.add('الجمعية محتاجة عضو واحد على الأقل.');
  }
  final Set<String> seen = <String>{};
  for (final GameyaMember member in gameya.members) {
    if (member.name.trim().isEmpty) {
      problems.add('فيه عضو من غير اسم.');
      continue;
    }
    if (member.shares < 1) {
      problems.add('«${member.name}» لازم يكون معاه سهم واحد على الأقل.');
    }
    if (!seen.add(member.name.trim())) {
      problems.add('«${member.name}» مكتوب مرتين — زوّد أسهمه بدل ما تكرّره.');
    }
  }
  if (gameya.totalShares < 2) {
    problems.add('الجمعية محتاجة سهمين على الأقل.');
  }
  return problems;
}

/// إجماليات الشاشة.
@immutable
class GameyaSummary {
  const GameyaSummary({
    required this.totalShares,
    required this.pot,
    required this.collectedTurns,
    required this.totalTurns,
    required this.paidIn,
  });

  final int totalShares;

  /// قيمة القبض لكل دور.
  final double pot;
  final int collectedTurns;
  final int totalTurns;

  /// اللي اتلمّ من كل عضو لحد دلوقتي (شهور عدّت × سهمه).
  final double paidIn;
}

GameyaSummary gameyaSummary(Gameya gameya, DateTime now) {
  final List<GameyaTurn> turns = gameyaTurns(gameya, now);
  final int collected = turns.where((GameyaTurn t) => t.collected).length;
  return GameyaSummary(
    totalShares: gameya.totalShares,
    pot: gameya.pot,
    collectedTurns: collected,
    totalTurns: turns.length,
    paidIn: gameya.pot * collected,
  );
}

/// «القبض الجاي يوم 15 ديسمبر» أو سبب غيابه.
String gameyaNextPayoutLabel(Gameya gameya, DateTime now) {
  final GameyaTurn? next = nextGameyaTurn(gameya, now);
  if (next == null) {
    if (gameyaState(gameya, now) == GameyaState.stopped) {
      return 'الجمعية موقوفة، فمفيش قبض جاي.';
    }
    return 'كل الأدوار قبضت.';
  }
  return 'القبض الجاي لـ ${next.memberName} يوم ${shortArabicDate(next.date)} '
      '(الدور ${next.index} من ${gameyaTurns(gameya, now).length}).';
}
