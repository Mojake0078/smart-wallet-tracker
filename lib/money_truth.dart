// الحقيقة المالية: «تقدر تصرف كام النهاردة»، وتوقع آخر الشهر، ومسار الرصيد.
//
// كل رقم في الملف ده بيتحسب من اللي التطبيق مسجّله بنفسه: أرصدة الحسابات،
// وحركاته، والأقساط والاشتراكات، ويوم المرتب اللي المستخدم كتبه في الإعدادات.
// مفيش رقم بيتخمّن ومفيش رقم من برّه.
//
// والقاعدة اللي الملف كله مبني عليها: الرقم من غير أساسه تخمين. عشان كده كل
// دالة هنا بترجّع مش بس الرقم، لكن كل حاجة اتجمعت واتطرحلت عشانه — والشاشة
// بتعرضهم للمستخدم في دوسة واحدة. ولو الداتا مش كفاية (مفيش حساب مفتوح، أو
// مفيش صرف مسجّل) بترجع `missing` مش صفر، والشاشة بتقول للمستخدم إنها مش
// عارفة بدل ما تعرض رقم واثق وهو غلط.
//
// التعريف اللي بنشتغل بيه (وبيتعرض للمستخدم بنفس الكلام ده):
//
//   الفاضي للتوزيع = الكاش اللي في الحسابات
//                  − الالتزامات اللي جاية قبل المرتب
//                  − اللي فاضل من صرفك المعتاد لحد آخر الدورة
//   وتقدر تصرف النهاردة = الفاضي للتوزيع ÷ عدد الأيام الباقية (النهاردة داخل)
//
// «صرفك المعتاد» مش رقم مخترع: هو متوسط صرفك اليومي في آخر ٣٠ يوم × طول
// الدورة، ونفس المعدل اللي توقع الرصيد في [forecastBalance] بيستخدمه — مصدر
// واحد، فالرقمين في نفس الشاشة ما يتناقضوش أبدًا.
//
// و«الالتزامات» هي نفسها اللي شاشة الالتزامات بتعرضها: أقساط الخطط النشطة
// واشتراكاتها المفعّلة، ومعاها المتأخر اللي لسه ما اتدفعش.

import 'dart:math' as math;

import 'account_cash.dart';
import 'commitments.dart';
import 'instalments.dart';
import 'recurring_income.dart';

// ---------------------------------------------------------------------------
// يوم المرتب
// ---------------------------------------------------------------------------

/// الساعة اللي الحسابات دي بتقرا منها «النهاردة».
///
/// نفس ساعة التوقع (`forecastClock`)، عشان لقطة الشاشة تثبّت الاتنين مع بعض:
/// رقم مبني على تاريخ النهاردة بيبقى غلط بكرة، والفشل بيبان كأن الشاشة
/// اتغيرت وهي ما اتغيرتش.
DateTime moneyTruthNow() => forecastClock();

/// مفتاح يوم المرتب في `app_meta`.
///
/// غيابه معناه «المستخدم ما قالش»، مش «١»: التطبيق مش بيفترض يوم مرتب حد.
const String kPaydayMetaKey = 'payday_day';

/// يوم المرتب زي ما هو محفوظ: 1..31، وأي حاجة تانية (فاضي، صفر، ٤٠، نص) `null`.
int? parsePaydayDay(String? raw) {
  if (raw == null) return null;
  final int? day = int.tryParse(raw.trim());
  if (day == null || day < 1 || day > 31) return null;
  return day;
}

/// النص اللي بيتعرض للمستخدم في الإعدادات.
String paydayText(int? day) => day == null ? 'مش محدد' : '$day';

/// يوم المرتب في شهر معيّن، مقصوص على آخر يوم فيه.
///
/// ٣١ في فبراير معناها آخر يوم في فبراير، مش ٣ مارس: المرتب بيتدفع في الشهر
/// نفسه. من غير القص ده، العدّاد بيحسب أيام مش موجودة في الشهر.
DateTime paydayInMonth(int day, int year, int month) {
  final int lastDay = DateTime(year, month + 1, 0).day;
  return DateTime(year, month, day > lastDay ? lastDay : day);
}

/// آخر يوم مرتب فات. النهاردة نفسه لو النهاردة يوم المرتب.
DateTime lastPayday(int day, DateTime today) {
  final DateTime d = dayStart(today);
  final DateTime thisMonth = paydayInMonth(day, d.year, d.month);
  if (!thisMonth.isAfter(d)) return thisMonth;
  return paydayInMonth(day, d.year, d.month - 1);
}

/// يوم المرتب الجاي، بعد النهاردة.
///
/// لو النهاردة يوم المرتب، الجاي هو الشهر اللي بعده: الدورة بتبدأ النهاردة،
/// والعدّاد لازم يقول طول الدورة مش صفر.
DateTime nextPayday(int day, DateTime today) {
  final DateTime d = dayStart(today);
  final DateTime thisMonth = paydayInMonth(day, d.year, d.month);
  if (thisMonth.isAfter(d)) return thisMonth;
  return paydayInMonth(day, d.year, d.month + 1);
}

/// الدورة اللي إحنا جوّاها: من آخر مرتب للي جاي، أو الشهر لو المرتب مش محدد.
class MoneyPeriod {
  const MoneyPeriod({
    required this.start,
    required this.end,
    required this.daysLeft,
    required this.paydayKnown,
  });

  /// أول يوم في الدورة (آخر مرتب، أو أول الشهر).
  final DateTime start;

  /// يوم المرتب الجاي (أو أول الشهر الجاي). مش داخل في الحساب.
  final DateTime end;

  /// عدد الأيام الباقية لحد [end]، النهاردة داخل. دايمًا ١ على الأقل.
  final int daysLeft;

  /// المستخدم كتب يوم مرتب ولا لأ. لما يكون false، الدورة هي الشهر، والشاشة
  /// بتقول كده صريح بدل ما تدّعي إنها عارفة يوم المرتب.
  final bool paydayKnown;

  /// طول الدورة بالأيام.
  int get lengthDays => end.difference(start).inDays;
}

/// الدورة الحالية من يوم المرتب (أو الشهر لو مش محدد).
MoneyPeriod moneyPeriod({int? paydayDay, DateTime? now}) {
  final DateTime today = dayStart(now ?? forecastClock());
  if (paydayDay != null) {
    final DateTime end = nextPayday(paydayDay, today);
    final DateTime start = lastPayday(paydayDay, today);
    return MoneyPeriod(
      start: start,
      end: end,
      daysLeft: end.difference(today).inDays,
      paydayKnown: true,
    );
  }
  final DateTime start = DateTime(today.year, today.month, 1);
  final DateTime end = DateTime(today.year, today.month + 1, 1);
  return MoneyPeriod(
    start: start,
    end: end,
    daysLeft: end.difference(today).inDays,
    paydayKnown: false,
  );
}

// ---------------------------------------------------------------------------
// «تقدر تصرف كام النهاردة»
// ---------------------------------------------------------------------------

/// أسباب إن الرقم ما يظهرش. كل سبب بيتعرض للمستخدم بجملته.
enum MoneyTruthGap {
  /// مفيش حساب مفتوح، فمفيش رصيد يبدأ منه الحساب.
  noAccounts,

  /// مفيش صرف مسجّل في العيّنة، فالمعدل مش صفر حقيقي — هو غياب داتا.
  noHistory,
}

/// يوم المرتب اللي المستخدم كتبه، أو null لو مش محدد.
DateTime? _txDay(Map<String, dynamic> tx) =>
    DateTime.tryParse('${tx['received_at'] ?? tx['created_at'] ?? ''}');

/// مجموع الصرف المتغيّر في مدى [start]..[end] (الاتنين داخلين).
///
/// نفس القاعدة اللي [forecastBalance] بيحسب بيها معدله: خصم، مش حركة محايدة،
/// ومش حركة اشتراك مثبّت (الاشتراك بيتحسب في مكانه في الالتزامات، فلو دخل
/// هنا كمان كان اتخصم مرتين).
double variableSpendBetween(
  List<Map<String, dynamic>> transactions, {
  required Set<String> committedKeys,
  required DateTime start,
  required DateTime end,
}) {
  final DateTime from = dayStart(start);
  final DateTime to = dayStart(end);
  double sum = 0;
  for (final Map<String, dynamic> tx in transactions) {
    if (!countsAsVariableSpend(tx, committedKeys)) continue;
    final DateTime? when = _txDay(tx);
    if (when == null) continue;
    final DateTime day = dayStart(when);
    if (day.isBefore(from) || day.isAfter(to)) continue;
    sum += (tx['amount'] as num?)?.toDouble() ?? 0;
  }
  return sum;
}

/// الرقم اللي في أول الرئيسية: تقدر تصرف كام النهاردة، ومعاه كل حاجة اتجمعت
/// عشانه. كل حقل هنا بيتعرض في شيت «الرقم ده جاي منين».
class SpendToday {
  const SpendToday({
    required this.period,
    required this.cash,
    required this.cashAccounts,
    required this.commitments,
    required this.averageDailySpend,
    required this.sampleDays,
    required this.usualSpendForPeriod,
    required this.spentSoFar,
    required this.remainingUsualSpend,
    required this.freeToSpread,
    required this.perDay,
    required this.gaps,
  });

  /// الدورة اللي بنحسب عليها.
  final MoneyPeriod period;

  /// الكاش اللي في الحسابات المفتوحة (من غير بطاقات الائتمان).
  final double cash;
  final int cashAccounts;

  /// الالتزامات اللي جاية قبل المرتب، ومعاها المتأخر اللي لسه ما اتدفعش.
  final List<Commitment> commitments;

  /// متوسط الصرف اليومي في آخر [sampleDays] يوم.
  final double averageDailySpend;
  final int sampleDays;

  /// صرفك المعتاد للدورة كلها: [averageDailySpend] × طول الدورة.
  final double usualSpendForPeriod;

  /// اللي اتصرف فعلًا في الدورة من أولها للنهاردة.
  final double spentSoFar;

  /// اللي فاضل من صرفك المعتاد. مش بينزل تحت الصفر: لو صرفت أكتر من معتادك،
  /// الفاضي هو اللي بيقل، مش الصرف المعتاد اللي بيبقى سالب.
  final double remainingUsualSpend;

  /// الكاش ناقص الالتزامات ناقص اللي فاضل من الصرف المعتاد. ده اللي بيتوزّع
  /// على الأيام الباقية، وممكن يكون سالب.
  final double freeToSpread;

  /// الفاضي للتوزيع ÷ الأيام الباقية، ومش بينزل تحت الصفر.
  final double perDay;

  /// أسباب إن مفيش رقم. فاضية = الرقم محسوب وكل أساسه موجود.
  final List<MoneyTruthGap> gaps;

  bool get hasNumber => gaps.isEmpty;

  /// الفاضي أقل من صفر: اللي جاي عليك أكبر من اللي في الحساب.
  bool get isShort => freeToSpread < 0;

  /// قد إيه من صرفك المعتاد اتصرف (0..1)، للشريط اللي تحت الرقم.
  double get spentShare {
    if (usualSpendForPeriod <= 0) return 0;
    return (spentSoFar / usualSpendForPeriod).clamp(0.0, 1.0);
  }

  /// مجموع الالتزامات.
  double get commitmentsTotal => commitments.fold<double>(
      0, (double sum, Commitment commitment) => sum + commitment.amount);
}

/// «تقدر تصرف كام النهاردة» من البيانات اللي مع التطبيق.
///
/// [paydayDay] هو يوم المرتب اللي المستخدم كتبه في الإعدادات. لو مش محدد،
/// الدورة بتبقى الشهر، والرقم بيتحسب بنفس الطريقة — بس الشاشة بتقول «لآخر
/// الشهر» وتقول للمستخدم يحدد يوم مرتبه عشان العدّاد يبقى على مزاجه.
SpendToday spendToday({
  required List<Map<String, dynamic>> accounts,
  required List<Map<String, dynamic>> transactions,
  required List<InstalmentPlan> plans,
  required List<Map<String, dynamic>> subscriptions,
  int? paydayDay,
  DateTime? now,
}) {
  final DateTime today = dayStart(now ?? forecastClock());
  final MoneyPeriod period = moneyPeriod(paydayDay: paydayDay, now: today);

  final int openCashAccounts = cashAccountCount(accounts);
  final double cash = cashInAccounts(accounts);

  // المعدل من نفس دالة التوقع، عشان رقمين الشاشة ما يختلفوش أبدًا. المدى
  // صفر لأننا عايزين المعدل بس، والالتزامات بنجيبها هنا بنفسها.
  final BalanceForecast pace = forecastBalance(
    accounts: accounts,
    transactions: transactions,
    plans: plans,
    subscriptions: subscriptions,
    now: today,
    horizonDays: 0,
  );

  final Set<String> committedKeys = committedMerchantKeys(subscriptions);
  final double spent = variableSpendBetween(
    transactions,
    committedKeys: committedKeys,
    start: period.start,
    end: today,
  );

  final List<Commitment> due = upcomingCommitments(
    plans: plans,
    subscriptions: subscriptions,
    from: today,
    // آخر يوم قبل المرتب. يوم المرتب نفسه بيبدأ دورة جديدة.
    to: period.end.subtract(const Duration(days: 1)),
  );
  final double committed = due.fold<double>(
      0, (double sum, Commitment commitment) => sum + commitment.amount);

  final double usual = pace.averageDailySpend * period.lengthDays;
  final double remaining = math.max(0, usual - spent);
  final double free = cash - committed - remaining;
  final double perDay = free <= 0 || period.daysLeft <= 0
      ? 0
      : free / period.daysLeft;

  return SpendToday(
    period: period,
    cash: cash,
    cashAccounts: openCashAccounts,
    commitments: due,
    averageDailySpend: pace.averageDailySpend,
    sampleDays: pace.sampleDays,
    usualSpendForPeriod: usual,
    spentSoFar: spent,
    remainingUsualSpend: remaining,
    freeToSpread: free,
    perDay: perDay,
    gaps: <MoneyTruthGap>[
      if (openCashAccounts == 0) MoneyTruthGap.noAccounts,
      if (!pace.hasSpendingHistory) MoneyTruthGap.noHistory,
    ],
  );
}

// ---------------------------------------------------------------------------
// مسار الرصيد وتوقع آخر الشهر
// ---------------------------------------------------------------------------

/// يوم واحد على المسار: الرصيد المتوقع في آخره، والالتزامات اللي نزلت فيه.
class BalancePoint {
  const BalancePoint({
    required this.day,
    required this.balance,
    required this.committed,
    this.income = 0,
  });

  final DateTime day;
  final double balance;

  /// مجموع الالتزامات المستحقة في اليوم ده.
  final double committed;

  /// الدخل المتوقع اللي المفروض ينزل في اليوم ده. صفر في معظم الأيام.
  ///
  /// ده توقع، مش رصيد: بيظهر على المسار عشان المستخدم يشوف الشهر كامل،
  /// وعمره ما بينزل في «تقدر تصرف النهاردة» قبل ما الفلوس توصل فعلًا.
  final double income;
}

/// مسار الرصيد: كل يوم من النهاردة لقدام، بالرصيد المتوقع في آخره.
class BalancePath {
  const BalancePath({
    required this.from,
    required this.days,
    required this.startBalance,
    required this.cashAccounts,
    required this.averageDailySpend,
    required this.sampleDays,
    required this.hasSpendingHistory,
    required this.commitments,
    required this.incomes,
    required this.points,
  });

  final DateTime from;
  final int days;
  final double startBalance;
  final int cashAccounts;
  final double averageDailySpend;
  final int sampleDays;
  final bool hasSpendingHistory;

  /// كل الالتزامات اللي نزلت على المسار (مع المتأخر).
  final List<Commitment> commitments;

  /// الدخل المتكرر اللي التطبيق شافه في الحركات، واللي اتوقع له نزول في المدى.
  final List<RecurringIncome> incomes;

  /// مجموع الدخل المتوقع على المسار كله.
  double get expectedIncomeTotal => points.fold<double>(
      0, (double sum, BalancePoint point) => sum + point.income);

  /// أول نقطة هي النهاردة، وآخر نقطة هي آخر يوم في المسار.
  final List<BalancePoint> points;

  double get committedTotal => commitments.fold<double>(
      0, (double sum, Commitment commitment) => sum + commitment.amount);

  /// رصيد آخر يوم في المسار.
  double get endBalance => points.isEmpty ? startBalance : points.last.balance;

  bool get hasNumber => cashAccounts > 0 && hasSpendingHistory;

  /// أقل رصيد على المسار، لو المسار فيه نقط.
  BalancePoint? get lowestPoint {
    BalancePoint? lowest;
    for (final BalancePoint point in points) {
      if (lowest == null || point.balance < lowest.balance) lowest = point;
    }
    return lowest;
  }

  /// أول يوم الرصيد فيه تحت الصفر، لو المسار بيوصل لكده.
  BalancePoint? get firstNegative {
    for (final BalancePoint point in points) {
      if (point.balance < 0) return point;
    }
    return null;
  }

  /// أكبر نزول في يوم واحد (التزام كبير)، لو فيه التزامات على المسار.
  BalancePoint? get biggestDrop {
    BalancePoint? drop;
    for (final BalancePoint point in points) {
      if (point.committed <= 0) continue;
      if (drop == null || point.committed > drop.committed) drop = point;
    }
    return drop;
  }
}

/// طول المسار الافتراضي: ٤٥ يوم قدام.
const int kBalancePathDays = 45;

/// مسار الرصيد من النهاردة لـ [horizonDays] قدام.
///
/// الحساب: الرصيد المسجّل، ناقص صرفك المعتاد يوم بيوم، وناقص كل التزام في
/// يومه. مفيش دخل جديد مفترض: أي دخل جاي بيزوّد الرقم، مش بينقصه.
BalancePath balancePath({
  required List<Map<String, dynamic>> accounts,
  required List<Map<String, dynamic>> transactions,
  required List<InstalmentPlan> plans,
  required List<Map<String, dynamic>> subscriptions,
  DateTime? now,
  int horizonDays = kBalancePathDays,
}) {
  final DateTime today = dayStart(now ?? forecastClock());
  final BalanceForecast forecast = forecastBalance(
    accounts: accounts,
    transactions: transactions,
    plans: plans,
    subscriptions: subscriptions,
    now: today,
    horizonDays: horizonDays,
  );

  // الالتزامات اللي في المدى، وكل واحد في يومه. المتأخر بينزل على النهاردة
  // لأن معاده فات ولسه ما اتدفعش.
  final List<Commitment> due = upcomingCommitments(
    plans: plans,
    subscriptions: subscriptions,
    from: today,
    to: today.add(Duration(days: horizonDays)),
  );
  // الدخل المتكرر اللي شافه التطبيق في الحركات، واللي متوقع له نزول في
  // المدى. ده بيظهر على المسار بس — رقم «تقدر تصرف النهاردة» ما بيمسّوش.
  final List<RecurringIncome> incomes = detectRecurringIncome(
    transactions,
    now: today,
  );
  final Map<DateTime, double> incomeByDay = expectedIncomeByDay(
    incomes,
    from: today,
    to: today.add(Duration(days: horizonDays)),
  );

  final Map<DateTime, double> perDay = <DateTime, double>{};
  for (final Commitment commitment in due) {
    final DateTime day = dayStart(commitment.dueDate);
    final DateTime key = day.isBefore(today) ? today : day;
    perDay[key] = (perDay[key] ?? 0) + commitment.amount;
  }

  final List<BalancePoint> points = <BalancePoint>[];
  double committedSoFar = 0;
  double incomeSoFar = 0;
  for (int i = 0; i <= horizonDays; i++) {
    final DateTime day = today.add(Duration(days: i));
    final double onDay = perDay[day] ?? 0;
    final double incomeOnDay = incomeByDay[day] ?? 0;
    committedSoFar += onDay;
    incomeSoFar += incomeOnDay;
    final double variable = forecast.averageDailySpend * (i + 1);
    points.add(BalancePoint(
      day: day,
      balance: forecast.startBalance - committedSoFar - variable + incomeSoFar,
      committed: onDay,
      income: incomeOnDay,
    ));
  }

  return BalancePath(
    from: today,
    days: horizonDays,
    startBalance: forecast.startBalance,
    cashAccounts: forecast.openAccounts,
    averageDailySpend: forecast.averageDailySpend,
    sampleDays: forecast.sampleDays,
    hasSpendingHistory: forecast.hasSpendingHistory,
    commitments: due,
    incomes: incomes,
    points: points,
  );
}

/// توقع آخر الشهر: الرصيد المتوقع في آخر يوم في الشهر الحالي، بنفس معدل
/// صرفك، وبنفس الالتزامات اللي جاية.
class MonthEndProjection {
  const MonthEndProjection({
    required this.from,
    required this.monthEnd,
    required this.daysLeft,
    required this.projected,
    required this.startBalance,
    required this.committed,
    required this.expectedIncome,
    required this.averageDailySpend,
    required this.sampleDays,
    required this.hasSpendingHistory,
  });

  final DateTime from;

  /// آخر يوم في الشهر الحالي.
  final DateTime monthEnd;

  /// عدد الأيام من النهاردة لآخر الشهر، النهاردة داخل.
  final int daysLeft;
  final double projected;
  final double startBalance;
  final double committed;

  /// الدخل المتوقع اللي جوّه الشهر، لو فيه دخل متكرر اتعرف.
  final double expectedIncome;
  final double averageDailySpend;
  final int sampleDays;
  final bool hasSpendingHistory;

  bool get hasNumber => hasSpendingHistory;
}

/// توقع آخر الشهر.
///
/// بيتحسب من نفس [balancePath]، فالرقم اللي هنا هو نفس الرقم اللي على المسار
/// في آخر يوم في الشهر — مش حساب تاني ممكن يختلف عنه.
MonthEndProjection monthEndProjection({
  required List<Map<String, dynamic>> accounts,
  required List<Map<String, dynamic>> transactions,
  required List<InstalmentPlan> plans,
  required List<Map<String, dynamic>> subscriptions,
  DateTime? now,
}) {
  final DateTime today = dayStart(now ?? forecastClock());
  final DateTime monthEnd = DateTime(today.year, today.month + 1, 0);
  final int horizon = monthEnd.difference(today).inDays;
  final BalancePath path = balancePath(
    accounts: accounts,
    transactions: transactions,
    plans: plans,
    subscriptions: subscriptions,
    now: today,
    horizonDays: horizon,
  );
  return MonthEndProjection(
    from: today,
    monthEnd: monthEnd,
    daysLeft: horizon + 1,
    projected: path.endBalance,
    startBalance: path.startBalance,
    committed: path.committedTotal,
    expectedIncome: path.expectedIncomeTotal,
    averageDailySpend: path.averageDailySpend,
    sampleDays: path.sampleDays,
    hasSpendingHistory: path.hasSpendingHistory,
  );
}
