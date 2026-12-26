// الالتزامات: الأقساط والاشتراكات في قايمة واحدة، والتوقع اللي بيتبني عليها.
//
// الحاجة اللي الشاشات التلاتة بتشاركها هي «إيه اللي جاي عليّا، وإمتى، وبكام».
// القواعد هنا هي اللي بتحسب ده، والشاشات بترسم بس:
//   • القسط الجاي للخطة = يوم البداية بعد عدد الأقساط المدفوعة شهور (`nextDueDate`
//     في instalments.dart)، واللي بعده بنفس القاعدة. آخر قسط بياخد فرق القرش،
//     فمبلغه مش دايمًا نفس القسط الشهري — وبناخد `lastInstalmentAmount` بتاعته.
//   • الاشتراك المثبّت له يوم خصم ومبلغ، واللي بعده بنفس اليوم في الشهر الجاي.
//     الإيقاف (`enabled = 0`) معناه مش جاي، فمابيدخلش في أي مجموع.
//   • المتأخر بيفضل متأخر: الالتزام اللي فات معاده ولسه ما اتدفعش بيظهر في
//     القايمة بعلامة «متأخر»، ما بيختفيش. بنبصّ له لحد ٦٠ يوم ورا، وبعد كده
//     بيعتبر قديم ومش جزء من الحساب.
//   • مفيش رقم بيتخمّن: التوقع بيقول كل رقم استخدمه من فين، والشاشة بتعرض
//     الافتراضات مع الأرقام نفسها.
import 'piastres.dart';
import 'account_cash.dart';
import 'instalments.dart';
import 'merchant_rules.dart';
import 'spending.dart';

/// يوم من غير ساعة، عشان المقارنة بين التواريخ ما تتأثرش بالساعة.
DateTime dayStart(DateTime value) =>
    DateTime(value.year, value.month, value.day);

/// المدى الافتراضي قدام: ٣٠ يوم.
const int kCommitmentHorizonDays = 30;

/// «قريب» يعني خلال الأسبوع الجاي.
const int kCommitmentDueSoonDays = 7;

/// قد إيه بنبصّ ورا للمتأخر. اللي أقدم من كده بيسيب الحساب بدل ما يفضل
/// معلّق للأبد.
const int kCommitmentOverdueLookbackDays = 60;

/// الاشتراك اللي مالوش `cadence_days` بيتحسب شهري.
const int kCommitmentDefaultCadenceDays = 30;

/// نوع الالتزام. الاتنين بيتعرضوا في نفس القايمة، بس عمرهم ما بيتطابقوا:
/// القسط خطة في جدول الأقساط، والاشتراك صف في جدول الاشتراكات.
enum CommitmentKind { instalment, subscription }

/// التزام واحد: مبلغ في يوم.
class Commitment {
  const Commitment({
    required this.kind,
    required this.name,
    required this.mark,
    required this.amount,
    required this.dueDate,
    required this.sourceId,
    this.instalmentIndex,
    this.instalmentsTotal,
    this.isLastInstalment = false,
  });

  final CommitmentKind kind;

  /// اسم الجهة أو الخدمة زي ما اتكتب في خطتها.
  final String name;

  /// حروف العلامة، للبلاطة اللي في الصف.
  final String mark;
  final double amount;

  /// اليوم اللي المبلغ مستحق فيه.
  final DateTime dueDate;

  /// معرّف الخطة أو الاشتراك اللي جاي منه الصف.
  final int sourceId;

  /// رقم القسط (١ للأول) في خطته. null للاشتراك.
  final int? instalmentIndex;

  /// عدد أقساط الخطة كلها. null للاشتراك.
  final int? instalmentsTotal;

  /// آخر قسط في الخطة، ومبلغه ممكن يختلف عن القسط الشهري.
  final bool isLastInstalment;

  bool get isInstalment => kind == CommitmentKind.instalment;

  /// فات معاده ولسه مستحق.
  bool isLate(DateTime today) => dueDate.isBefore(dayStart(today));

  /// كام يوم فاضل (سالب يعني متأخر).
  int daysFrom(DateTime today) => dueDate.difference(dayStart(today)).inDays;

  /// قريب: خلال أسبوع، مش متأخر.
  bool isDueSoon(DateTime today) {
    if (isLate(today)) return false;
    return daysFrom(today) <= kCommitmentDueSoonDays;
  }
}

/// اشتراك مثبّت زي ما الشاشات بتقراه من صف `subscriptions`.
///
/// بيقرا نفس الأعمدة اللي `instSubscriptionFromRow` بيقراها، بس من غير
/// الاعتماد على ملف الشاشة، عشان الحساب يتّختبر لوحده.
class SavedSubscription {
  const SavedSubscription({
    required this.id,
    required this.name,
    required this.amount,
    required this.billingDay,
    required this.cadenceDays,
    required this.enabled,
    this.nextCharge,
  });

  final int id;
  final String name;
  final double amount;
  final int billingDay;
  final int cadenceDays;
  final bool enabled;
  final DateTime? nextCharge;

  static SavedSubscription fromRow(Map<String, dynamic> row) {
    final DateTime? next = DateTime.tryParse('${row['next_due_at'] ?? ''}');
    final int? day = (row['billing_day'] as num?)?.toInt();
    final int? cadence = (row['cadence_days'] as num?)?.toInt();
    final Object? enabledColumn = row['enabled'];
    return SavedSubscription(
      id: (row['id'] as num?)?.toInt() ?? 0,
      name: '${row['label'] ?? ''}'.trim(),
      amount: (row['amount'] as num?)?.toDouble() ?? 0,
      billingDay: day ?? next?.day ?? 1,
      cadenceDays: cadence == null || cadence <= 0
          ? kCommitmentDefaultCadenceDays
          : cadence,
      enabled: enabledColumn == null || (enabledColumn as num).toInt() != 0,
      nextCharge: next,
    );
  }
}

/// يوم في شهر، مقصوص على آخر يوم فيه (٣١ في شهر ٣٠ يوم = ٣٠).
DateTime _dayInMonth(int year, int month, int day) {
  final int lastDay = DateTime(year, month + 1, 0).day;
  return DateTime(year, month, day > lastDay ? lastDay : day);
}

/// أول يوم خصم جاي للاشتراك من `from`.
///
/// المخزّن (`next_due_at`) هو الأولوية. لو مش موجود، بنستخدم يوم الخصم في
/// الشهر الجاي، ويوم الخصم نفسه لو لسه ما عدّاش.
DateTime _firstCharge(SavedSubscription sub, DateTime from) {
  final DateTime start = dayStart(from);
  if (sub.nextCharge != null) return dayStart(sub.nextCharge!);
  final DateTime thisMonth = _dayInMonth(
    start.year,
    start.month,
    sub.billingDay,
  );
  if (!thisMonth.isBefore(start)) return thisMonth;
  final DateTime nextMonth = start.month == 12
      ? DateTime(start.year + 1, 1)
      : DateTime(start.year, start.month + 1);
  return _dayInMonth(nextMonth.year, nextMonth.month, sub.billingDay);
}

/// الشهر اللي بعده لنفس اليوم، للاشتراك الشهري.
DateTime _nextCharge(SavedSubscription sub, DateTime current) {
  // الفاصل بين ٢٦ و٣٥ يوم معناه شهري: بنمشي بالشهر عشان يوم الخصم يفضل
  // ثابت. غير كده الفاصل نفسه هو الحقيقة، فبنمشي بالأيام.
  if (sub.cadenceDays >= 26 && sub.cadenceDays <= 35) {
    return dayStart(addMonths(current, 1));
  }
  return dayStart(current.add(Duration(days: sub.cadenceDays)));
}

/// أقساط الخطط النشطة المستحقة من [from] لـ [to]، مع المتأخر اللي فات.
///
/// القسط اللي اتدفع مابيرجعش، ومابيتولّدش قسط بعد آخر قسط في الخطة.
List<Commitment> instalmentCommitments(
  List<InstalmentPlan> plans, {
  required DateTime from,
  required DateTime to,
}) {
  final DateTime start = dayStart(from);
  final DateTime end = dayStart(to);
  final DateTime floor = start.subtract(
    const Duration(days: kCommitmentOverdueLookbackDays),
  );
  final List<Commitment> out = <Commitment>[];
  for (final InstalmentPlan plan in plans) {
    if (!plan.isActive) continue;
    final int paid = plan.paidCount.clamp(0, plan.instalmentCount);
    for (int index = paid; index < plan.instalmentCount; index++) {
      final DateTime due = dayStart(addMonths(plan.startDate, index));
      if (due.isAfter(end)) break;
      if (due.isBefore(floor)) continue;
      final bool last = index == plan.instalmentCount - 1;
      out.add(
        Commitment(
          kind: CommitmentKind.instalment,
          name: plan.providerName,
          mark: plan.providerMark,
          amount: last ? plan.lastInstalmentAmount : plan.monthlyAmount,
          dueDate: due,
          sourceId: plan.id,
          instalmentIndex: index + 1,
          instalmentsTotal: plan.instalmentCount,
          isLastInstalment: last,
        ),
      );
    }
  }
  return out;
}

/// خصومات الاشتراكات المثبتة والمفعّلة من [from] لـ [to]، مع المتأخر اللي فات.
List<Commitment> subscriptionCommitments(
  List<Map<String, dynamic>> rows, {
  required DateTime from,
  required DateTime to,
}) {
  final DateTime start = dayStart(from);
  final DateTime end = dayStart(to);
  final DateTime floor = start.subtract(
    const Duration(days: kCommitmentOverdueLookbackDays),
  );
  final List<Commitment> out = <Commitment>[];
  for (final Map<String, dynamic> row in rows) {
    final SavedSubscription sub = SavedSubscription.fromRow(row);
    if (!sub.enabled || sub.name.isEmpty || sub.amount <= 0) continue;
    DateTime due = _firstCharge(sub, start);
    // شبكة أمان: اشتراك قديم جدًا مابيلفّش على الشهور من الماضي.
    int guard = 0;
    while (!due.isAfter(end) && guard < 400) {
      guard++;
      if (!due.isBefore(floor)) {
        out.add(
          Commitment(
            kind: CommitmentKind.subscription,
            name: sub.name,
            mark: _initials(sub.name),
            amount: sub.amount,
            dueDate: due,
            sourceId: sub.id,
          ),
        );
      }
      due = _nextCharge(sub, due);
    }
  }
  return out;
}

/// أول حرفين من الاسم، للبلاطة اللي في الصف.
String _initials(String name) {
  final List<String> words = name
      .split(' ')
      .where((String w) => w.trim().isNotEmpty)
      .toList();
  if (words.length >= 2) {
    return '${words[0][0]}${words[1][0]}'.toUpperCase();
  }
  return name.substring(0, name.length >= 2 ? 2 : 1).toUpperCase();
}

/// الالتزامات كلها في مدى واحد، مرتبة باليوم.
///
/// الترتيب بالتاريخ مش بالمبلغ: السؤال «إيه اللي جاي» قبل «إيه الأغلى».
List<Commitment> upcomingCommitments({
  required List<InstalmentPlan> plans,
  required List<Map<String, dynamic>> subscriptions,
  required DateTime from,
  required DateTime to,
}) {
  final List<Commitment> out =
      <Commitment>[
        ...instalmentCommitments(plans, from: from, to: to),
        ...subscriptionCommitments(subscriptions, from: from, to: to),
      ]..sort((Commitment a, Commitment b) {
        final int byDate = a.dueDate.compareTo(b.dueDate);
        if (byDate != 0) return byDate;
        return b.amount.compareTo(a.amount);
      });
  return out;
}

/// الالتزام الشهري الثابت: قسط كل خطة نشطة + كل اشتراك مفعّل.
///
/// ده رقم «لو كل شهر زي الشهر ده»، مش مجموع اللي جاي في المدى: الخطة اللي
/// آخر قسط فيها الشهر ده لسه بتتحسب هنا، لأن ده اللي بيتكرر منها.
double monthlyCommitments({
  required List<InstalmentPlan> plans,
  required List<Map<String, dynamic>> subscriptions,
}) {
  int total = 0;
  for (final InstalmentPlan plan in plans) {
    if (!plan.isActive || plan.remainingCount <= 0) continue;
    total += piastresFromPounds(plan.monthlyAmount);
  }
  for (final Map<String, dynamic> row in subscriptions) {
    final SavedSubscription sub = SavedSubscription.fromRow(row);
    if (!sub.enabled) continue;
    total += piastresFromPounds(sub.amount);
  }
  return poundsFromPiastres(total);
}

/// يوم في التقويم: الالتزامات اللي عليه ومجموعها.
class CommitmentDay {
  CommitmentDay(this.day, this.items);

  final DateTime day;
  final List<Commitment> items;

  double get total => sumPounds(items.map((item) => item.amount));
}

/// الالتزامات مجمّعة باليوم، مرتبة، للتقويم.
List<CommitmentDay> commitmentsByDay(List<Commitment> items) {
  final Map<DateTime, List<Commitment>> grouped =
      <DateTime, List<Commitment>>{};
  for (final Commitment c in items) {
    final DateTime key = dayStart(c.dueDate);
    grouped.putIfAbsent(key, () => <Commitment>[]).add(c);
  }
  final List<DateTime> days = grouped.keys.toList()..sort();
  return <CommitmentDay>[
    for (final DateTime day in days) CommitmentDay(day, grouped[day]!),
  ];
}

/// توقع الرصيد: من رصيدك المسجّل، ناقص اللي جاي عليك، ناقص صرفك المعتاد.
///
/// كل حقل هنا مقصود يتعرض على الشاشة: رقم من غير أساسه تخمين.
class BalanceForecast {
  const BalanceForecast({
    required this.from,
    required this.to,
    required this.horizonDays,
    required this.startBalance,
    required this.openAccounts,
    required this.commitments,
    required this.averageDailySpend,
    required this.sampleDays,
    required this.hasSpendingHistory,
    required this.variableSpend,
    required this.projected,
    required this.withoutVariableSpend,
  });

  final DateTime from;
  final DateTime to;
  final int horizonDays;

  /// الكاش اللي في الحسابات المفتوحة (من غير بطاقات الائتمان).
  final double startBalance;
  final int openAccounts;

  /// الالتزامات المستحقة في المدى (مع المتأخر).
  final List<Commitment> commitments;

  /// متوسط الصرف اليومي في آخر [sampleDays] يوم، من غير الالتزامات.
  final double averageDailySpend;
  final int sampleDays;

  /// فيه صرف مسجّل في العيّنة أصلًا؟ لو لأ، المتوسط مش صفر حقيقي: هو غياب
  /// بيانات، والشاشة بتقول كده بدل ما تعرض توقع واثق.
  final bool hasSpendingHistory;

  /// متوسط الصرف × أيام المدى.
  final double variableSpend;

  /// الرصيد المتوقع في آخر المدى.
  final double projected;

  /// نفس التوقع لو الصرف المتغيّر وقف (الالتزامات بس).
  final double withoutVariableSpend;

  double get committedTotal =>
      sumPounds(commitments.map((item) => item.amount));
}

/// عدد أيام العيّنة اللي متوسط الصرف بيتحسب عليها.
const int kForecastSampleDays = 30;

/// مفاتيح الاشتراكات المثبتة: الحركة اللي جاية منهم هي الاشتراك نفسه،
/// ومابتدخلش في متوسط الصرف المتغيّر — الاشتراك بيتحسب في الالتزامات.
Set<String> committedMerchantKeys(List<Map<String, dynamic>> subscriptions) =>
    <String>{
      for (final Map<String, dynamic> row in subscriptions)
        if ('${row['merchant_key'] ?? ''}'.isNotEmpty) '${row['merchant_key']}',
    };

/// هل الحركة دي داخلة في متوسط الصرف المتغيّر؟
///
/// خصم، مش حركة محايدة (تحويل بين حساباتك)، ومش اشتراك مثبّت. القاعدة دي
/// كانت جوّه [forecastBalance]، وبقت هنا لأن «تقدر تصرف النهاردة» بيحسب
/// صرف الدورة بنفس القاعدة — ولو اتكتبت مرتين، رقمين في نفس الشاشة يختلفوا
/// أول ما حد يعدّل واحد منهم.
bool countsAsVariableSpend(Map<String, dynamic> tx, Set<String> committedKeys) {
  if (tx['type'] != 'debit') return false;
  if (isNeutralMovement(tx)) return false;
  final String? key = ruleKeyFor((tx['title'] ?? '').toString());
  if (key != null && committedKeys.contains(key)) return false;
  return true;
}

/// الساعة اللي التوقع بيقرا منها «النهاردة».
///
/// الافتراضي ساعة الجهاز. الاختبارات اللي بتصوّر الشاشة بتثبّتها، لأن رقم
/// التوقع بيتحسب من تاريخ اليوم: لقطة مرجعية مبنية على تاريخ النهاردة بتبقى
/// غلط بكرة، والفشل بيبان كأن الشاشة اتغيرت وهي ما اتغيرتش.
DateTime Function() forecastClock = DateTime.now;

/// التوقع من البيانات اللي مع التطبيق.
///
/// الأساس، بالترتيب:
///  ١. رصيد البداية = مجموع أرصدة الحسابات المفتوحة (`closed_at` فاضي).
///  ٢. الالتزامات = أقساط واشتراكات مستحقة من [now] لآخر المدى، ومعاها
///     المتأخر اللي لسه ما اتدفعش.
///  ٣. الصرف المتغيّر = متوسط الصرف اليومي في آخر ٣٠ يوم × أيام المدى. الحركات
///     اللي متطابقة مع اشتراك مثبّت بتتشال من المتوسط، عشان ما تتخصمش مرتين:
///     مرة كاشتراك ومرة جوّه المتوسط.
///  ٤. مفيش دخل جديد مفترض. أي دخل جاي بيزوّد الرقم، مش بينقصه.
BalanceForecast forecastBalance({
  required List<Map<String, dynamic>> accounts,
  required List<Map<String, dynamic>> transactions,
  required List<InstalmentPlan> plans,
  required List<Map<String, dynamic>> subscriptions,
  DateTime? now,
  int horizonDays = kCommitmentHorizonDays,
}) {
  final DateTime from = dayStart(now ?? forecastClock());
  final DateTime to = from.add(Duration(days: horizonDays));

  // نفس رقم إجمالي الرئيسية و«تقدر تصرف النهاردة»: الكاش بس، من غير حدود
  // الائتمان. التوقع اللي بيبدأ من رقم مختلف عن اللي في الشاشة بيبقى توقع
  // لحساب تاني.
  final double startBalance = cashInAccounts(accounts);
  final int openAccounts = cashAccountCount(accounts);

  final List<Commitment> commitments = upcomingCommitments(
    plans: plans,
    subscriptions: subscriptions,
    from: from,
    to: to,
  );
  final double committed = sumPounds(commitments.map((item) => item.amount));

  final Set<String> committedKeys = committedMerchantKeys(subscriptions);

  final DateTime windowStart = from.subtract(
    const Duration(days: kForecastSampleDays),
  );
  int spendSum = 0;
  DateTime? earliest;
  for (final Map<String, dynamic> tx in transactions) {
    if (!countsAsVariableSpend(tx, committedKeys)) continue;
    final DateTime? when = DateTime.tryParse(
      '${tx['received_at'] ?? tx['created_at'] ?? ''}',
    );
    if (when == null) continue;
    final DateTime day = dayStart(when);
    if (day.isBefore(windowStart) || day.isAfter(from)) continue;
    spendSum += rowPoundsToPiastres(tx['amount']);
    if (earliest == null || day.isBefore(earliest)) earliest = day;
  }
  final bool hasHistory = earliest != null;
  // العيّنة هي الأيام اللي عندنا فيها سجل فعلًا، مش ٣٠ على طول: حساب اتفتح
  // امبارح مابيتحسبش عليه صرف ٣٠ يوم.
  final int sampleDays = earliest == null
      ? 0
      : (from.difference(earliest).inDays + 1).clamp(1, kForecastSampleDays);
  final double averageDailySpend = sampleDays == 0
      ? 0
      : poundsFromPiastres(spendSum) / sampleDays;
  final double variableSpend = averageDailySpend * horizonDays;

  return BalanceForecast(
    from: from,
    to: to,
    horizonDays: horizonDays,
    startBalance: startBalance,
    openAccounts: openAccounts,
    commitments: commitments,
    averageDailySpend: averageDailySpend,
    sampleDays: sampleDays,
    hasSpendingHistory: hasHistory,
    variableSpend: variableSpend,
    projected: startBalance - committed - variableSpend,
    withoutVariableSpend: startBalance - committed,
  );
}

/// أول يوم في أسبوع التقويم: السبت، زي الأسبوع في مصر.
///
/// الأسبوع ده قرار، مش تفصيلة عرض: لو التقويم بدأ الحد بدل السبت، «الأسبوع
/// الجاي» في الشاشة يبقى مش نفس الأسبوع اللي المستخدم بيفكر بيه.
const int kWeekStartWeekday = DateTime.saturday;

/// خلايا شهر واحد للتقويم: فاضي في الأول لحد أول يوم في الشهر، وبعدين أيام
/// الشهر نفسه. الطول دايمًا مضاعف ٧.
List<DateTime?> calendarCells(DateTime month) {
  final DateTime first = DateTime(month.year, month.month);
  final int leading = (first.weekday - kWeekStartWeekday + 7) % 7;
  final int days = DateTime(month.year, month.month + 1, 0).day;
  final List<DateTime?> cells = <DateTime?>[
    for (int i = 0; i < leading; i++) null,
    for (int day = 1; day <= days; day++)
      DateTime(month.year, month.month, day),
  ];
  while (cells.length % 7 != 0) {
    cells.add(null);
  }
  return cells;
}

/// التزامات شهر واحد بس، مرتبة باليوم.
List<Commitment> commitmentsInMonth(List<Commitment> items, DateTime month) =>
    <Commitment>[
      for (final Commitment c in items)
        if (c.dueDate.year == month.year && c.dueDate.month == month.month) c,
    ]..sort((Commitment a, Commitment b) => a.dueDate.compareTo(b.dueDate));
