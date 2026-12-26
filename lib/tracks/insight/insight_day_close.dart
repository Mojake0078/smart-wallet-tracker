/// «اقفل يومك»، وسلسلة الأيام، ودرجة صحة الفلوس — البند 55.
///
/// تلات حاجات في ملف واحد لأنهم بيسألوا نفس السؤال: أنا ماشي صح ولا لأ؟ وكل
/// واحدة فيهم ليها أساس مكتوب على الشاشة:
///
/// - **قفل اليوم** بيحفظ حالة اليوم (صرفت كام، دخل كام، الصافي، عدد الحركات)
///   وقت ما المستخدم يدوس الزرار. مش رقم بيتحسب كل مرة، ده صف اتكتب ومحفوظ.
/// - **السلسلة** عدد الأيام المتتابعة المقفولة اللي بتنتهي بالنهارده أو بأمس.
///   النهارده اللي لسه مفتوح مش كسر للسلسلة: اليوم لسه ما خلصش، فالسلسلة
///   بتتعد لحد أمس، والشاشة بتقول «النهارده لسه مفتوح».
/// - **درجة صحة الفلوس** من ١٠٠، من أربع محاور: الادخار، الطوارئ، الميزانية،
///   الالتزامات. كل محور بيقول الرقم اللي جاله منه (نسبة التوفير، شهور
///   الطوارئ، تصنيفات جوّه الحد، نسبة الالتزام). والمحور اللي مالهوش بيانات
///   مابيتحسبش، بيقول ناقصه إيه.
///
/// ومفيش درجة من غير أساس: لو مفيش دخل مسجّل في آخر ٣٠ يوم، مفيش نسبة توفير،
/// والشاشة بتقول السبب بدل ما تطبع ٥٠ من عندها. والدرجة مش حكم على حد: كل
/// محور مكتوب جنبه اللي بيحسّنه، من غير كلام عن «وحش» أو «فشل».
library;

import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../../analytics_range.dart';
import '../budgets/budget_rules.dart';
import '../../money_format.dart';
import '../../spending.dart';
import 'insight_snapshot.dart';

/// فترة يوم كامل: من أول اليوم لأول اليوم اللي بعده (النهاية خارجة).
DateRange insightDayRange(DateTime day) {
  final DateTime start = insightDayStart(day);
  return DateRange(start, DateTime(start.year, start.month, start.day + 1));
}

/// يوم مقفول: الحالة وقت القفل، مش الحالة الحالية.
@immutable
class DayClose {
  const DayClose({
    required this.day,
    required this.closedAt,
    required this.spent,
    required this.income,
    required this.refund,
    required this.count,
  });

  /// مفتاح اليوم `yyyy-mm-dd`.
  final String day;
  final DateTime closedAt;
  final double spent;
  final double income;
  final double refund;
  final int count;

  double get net => income - spent + refund;

  DateTime get date => DateTime.parse(day);

  Map<String, Object?> toJson() => <String, Object?>{
    'd': day,
    'at': closedAt.toIso8601String(),
    'spent': spent,
    'income': income,
    'refund': refund,
    'n': count,
  };

  static DayClose? fromJson(Map<String, Object?> row) {
    final String? day = row['d']?.toString();
    final DateTime? closedAt = DateTime.tryParse(row['at']?.toString() ?? '');
    if (day == null || closedAt == null) return null;
    return DayClose(
      day: day,
      closedAt: closedAt,
      spent: (row['spent'] as num?)?.toDouble() ?? 0,
      income: (row['income'] as num?)?.toDouble() ?? 0,
      refund: (row['refund'] as num?)?.toDouble() ?? 0,
      count: (row['n'] as num?)?.toInt() ?? 0,
    );
  }
}

/// كل الأيام المقفولة. الترتيب مش مهم، الوصول بالمفتاح.
@immutable
class DayCloseBook {
  const DayCloseBook(this.days);

  const DayCloseBook.empty() : days = const <String, DayClose>{};

  final Map<String, DayClose> days;

  bool get isEmpty => days.isEmpty;

  DayClose? of(DateTime when) => days[insightDayKey(when)];

  bool isClosed(DateTime when) => of(when) != null;

  /// بيضيف قفل يوم (أو بيستبدله لو المستخدم رجّع القفل وكمّله تاني).
  DayCloseBook withClose(DayClose close) =>
      DayCloseBook(<String, DayClose>{...days, close.day: close});

  /// بيرجّع قفل يوم (زر «رجّع القفل»).
  DayCloseBook withoutDay(DateTime when) {
    final Map<String, DayClose> copy = Map<String, DayClose>.of(days)
      ..remove(insightDayKey(when));
    return DayCloseBook(copy);
  }

  String encode() => jsonEncode(<String, Object?>{
    'v': 1,
    'days': <Object?>[for (final DayClose close in days.values) close.toJson()],
  });

  /// قراءة آمنة: أي نص مش مفهوم بيرجّع كتاب فاضي بدل ما يوقف الشاشة.
  static DayCloseBook decode(String? raw) {
    if (raw == null || raw.trim().isEmpty) return const DayCloseBook.empty();
    try {
      final Object? decoded = jsonDecode(raw);
      if (decoded is! Map<String, Object?>) return const DayCloseBook.empty();
      final Object? list = decoded['days'];
      if (list is! List) return const DayCloseBook.empty();
      final Map<String, DayClose> days = <String, DayClose>{};
      for (final Object? item in list) {
        if (item is! Map) continue;
        final DayClose? close = DayClose.fromJson(
          Map<String, Object?>.from(item),
        );
        if (close != null) days[close.day] = close;
      }
      return DayCloseBook(days);
    } catch (_) {
      return const DayCloseBook.empty();
    }
  }
}

/// مكان حفظ الأيام المقفولة. الشاشة بتاخده من برّه عشان الاختبار ما يلمسش
/// قاعدة بيانات المستخدم، والتطبيق بيوصّله على `app_meta`.
abstract class DayCloseStore {
  Future<DayCloseBook> load();

  Future<void> save(DayCloseBook book);
}

/// تخزين على دالتين قراءة/كتابة (نص واحد في `app_meta`).
class CallbackDayCloseStore implements DayCloseStore {
  const CallbackDayCloseStore({required this.read, required this.write});

  final Future<String?> Function() read;
  final Future<void> Function(String value) write;

  @override
  Future<DayCloseBook> load() async => DayCloseBook.decode(await read());

  @override
  Future<void> save(DayCloseBook book) => write(book.encode());
}

/// تخزين في الذاكرة، للاختبار وللعرض قبل ما الحفظ يخلص.
class MemoryDayCloseStore implements DayCloseStore {
  MemoryDayCloseStore([DayCloseBook? book])
    : _book = book ?? const DayCloseBook.empty();

  DayCloseBook _book;

  @override
  Future<DayCloseBook> load() async => _book;

  @override
  Future<void> save(DayCloseBook book) async => _book = book;
}

/// حالة السلسلة في لحظة معيّنة.
@immutable
class DayStreak {
  const DayStreak({
    required this.days,
    required this.todayClosed,
    required this.lastClosed,
  });

  /// عدد الأيام المتتابعة المقفولة.
  final int days;
  final bool todayClosed;
  final DateTime? lastClosed;

  bool get isNew => days == 0;

  /// الجملة اللي بتعرض. مفيش عتاب: اليوم المفتوح بيتقال عنه «لسه مفتوح».
  String get labelAr {
    if (days == 0) {
      return todayClosed
          ? 'قفلت النهارده، والسلسلة بتبدأ من هنا.'
          : 'لسه مفيش سلسلة. اقفل يومك النهارده وتبدأ من ١ يوم.';
    }
    final String daysWord = _daysWordAr(days);
    if (todayClosed) return 'سلسلة $daysWord متتابعة، والنهارده مقفول.';
    return 'سلسلة $daysWord متتابعة لحد أمس، والنهارده لسه مفتوح.';
  }
}

/// «يوم واحد»، «يومين»، «5 أيام»، «15 يوم».
String _daysWordAr(int days) {
  if (days == 1) return 'يوم واحد';
  if (days == 2) return 'يومين';
  if (days <= 10) return '$days أيام';
  return '$days يوم';
}

/// عدد الأيام المتتابعة المقفولة، بتنتهي بالنهارده أو بأمس.
///
/// النهارده المفتوح ما بيكسرش السلسلة: اليوم لسه شغال، والعدّ بيبدأ من أمس.
DayStreak streakOf(DayCloseBook book, DateTime now) {
  final DateTime today = insightDayStart(now);
  final bool todayClosed = book.isClosed(today);
  DateTime cursor = todayClosed
      ? today
      : DateTime(today.year, today.month, today.day - 1);
  int days = 0;
  DateTime? lastClosed;
  while (book.isClosed(cursor)) {
    lastClosed ??= cursor;
    days += 1;
    cursor = DateTime(cursor.year, cursor.month, cursor.day - 1);
    if (days > 5000) break; // حماية من حلقة مالهاش نهاية
  }
  return DayStreak(
    days: days,
    todayClosed: todayClosed,
    lastClosed: lastClosed,
  );
}

/// بيقفل يوم [day] من اللقطة: بياخد أرقام اليوم نفسه من صفوفه.
DayClose closeDayFrom(
  InsightSnapshot snapshot, {
  DateTime? day,
  DateTime? closedAt,
}) {
  final DateTime target = insightDayStart(day ?? snapshot.now);
  final DateRange range = DateRange(
    target,
    DateTime(target.year, target.month, target.day + 1),
  );
  final PeriodTotals totals = periodTotals(snapshot.transactions, range);
  return DayClose(
    day: insightDayKey(target),
    closedAt: closedAt ?? snapshot.now,
    spent: totals.expenseGross,
    income: totals.income,
    refund: totals.refund,
    count: countInRange(snapshot.transactions, range),
  );
}

/// محور واحد في درجة صحة الفلوس.
@immutable
class HealthAxis {
  const HealthAxis({
    required this.id,
    required this.labelAr,
    required this.weight,
    required this.value,
    required this.detailAr,
    this.missingAr,
  });

  final String id;
  final String labelAr;
  final double weight;

  /// من ٠ لـ١، أو null لما البيانات ما تكفيش.
  final double? value;

  /// الأساس: الأرقام اللي المحور اتحسب منها.
  final String detailAr;

  /// ناقصه إيه لما [value] تكون null.
  final String? missingAr;

  bool get hasValue => value != null;

  int get percent => ((value ?? 0) * 100).round();
}

/// درجة صحة الفلوس: الرقم، وسبب كل جزء فيه.
@immutable
class HealthScore {
  const HealthScore({required this.score, required this.axes, this.reasonAr});

  /// من ١٠٠، أو null لما البيانات ما تكفيش (وساعتها [reasonAr] مكتوب).
  final int? score;
  final List<HealthAxis> axes;

  /// ليه مفيش درجة.
  final String? reasonAr;

  bool get hasScore => score != null;

  List<HealthAxis> get measured =>
      axes.where((HealthAxis a) => a.hasValue).toList();

  List<HealthAxis> get missing =>
      axes.where((HealthAxis a) => !a.hasValue).toList();

  /// قراءة واحدة محايدة للرقم. مفيش لوم ومفيش مقارنة بحد تاني.
  String get readingAr {
    final int? value = score;
    if (value == null) return 'مفيش درجة لحد ما البيانات تكفي.';
    if (value >= 70) return 'وضعك مستقر على المحاور اللي عندنا بياناتها.';
    if (value >= 40) return 'فيه محور أو اتنين يتحسّنوا، والباقي ماشي.';
    return 'فيه أكتر من محور محتاج شغل، وكل محور مكتوب جنبه اللي بيحسّنه.';
  }
}

/// درجة من ١٠٠ على أربع محاور، وكل محور بيقول جاله منين.
///
/// [savingDays] مدة نافذة الادخار والالتزامات، و[historyDays] مدة نافذة
/// الطوارئ اللي بيتحسب منها المصروف الشهري المعتاد.
HealthScore moneyHealth(
  InsightSnapshot snapshot, {
  int savingDays = 30,
  int historyDays = 90,
  double fullSavingRate = 0.2,
  double fullEmergencyMonths = 3,
  double comfortableCommitmentShare = 0.25,
  double heavyCommitmentShare = 0.6,
}) {
  final DateTime today = insightDayStart(snapshot.now);
  final DateTime tomorrow = DateTime(today.year, today.month, today.day + 1);
  final DateRange savingRange = DateRange(
    DateTime(today.year, today.month, today.day - (savingDays - 1)),
    tomorrow,
  );
  final DateRange historyRange = DateRange(
    DateTime(today.year, today.month, today.day - (historyDays - 1)),
    tomorrow,
  );

  final PeriodTotals saving = periodTotals(snapshot.transactions, savingRange);
  final PeriodTotals history = periodTotals(
    snapshot.transactions,
    historyRange,
  );
  final int historyDaysWithSpending = <String>{
    for (final Map<String, dynamic> row in insightSpendingRows(
      snapshot,
      historyRange,
    ))
      if (insightWhen(row) != null) insightDayKey(insightWhen(row)!),
  }.length;

  // ١) الادخار: نسبة اللي فضل من الدخل في آخر 30 يوم.
  HealthAxis savingAxis;
  if (saving.income <= 0) {
    savingAxis = const HealthAxis(
      id: 'saving',
      labelAr: 'الادخار',
      weight: 0.35,
      value: null,
      detailAr: '',
      missingAr: 'مفيش دخل مسجّل في آخر 30 يوم، فنسبة التوفير مالهاش معنى.',
    );
  } else {
    final double rate = saving.net / saving.income;
    final double value = (rate / fullSavingRate).clamp(0.0, 1.0);
    savingAxis = HealthAxis(
      id: 'saving',
      labelAr: 'الادخار',
      weight: 0.35,
      value: value,
      detailAr:
          'فضل معاك ${formatMoney(saving.net)} من دخل '
          '${formatMoney(saving.income)} في آخر 30 يوم، يعني '
          '${(rate * 100).round()}%. الدرجة الكاملة عند '
          '${(fullSavingRate * 100).round()}%.',
    );
  }

  // ٢) الطوارئ: الرصيد المتاح بيكفي كام شهر من المصروف المعتاد.
  HealthAxis emergencyAxis;
  final double averageMonthlySpend = history.expenseGross / (historyDays / 30);
  if (history.expenseGross <= 0 || historyDaysWithSpending < 10) {
    emergencyAxis = HealthAxis(
      id: 'emergency',
      labelAr: 'الطوارئ',
      weight: 0.25,
      value: null,
      detailAr: '',
      missingAr:
          'المصروف المعتاد محتاج $historyDays يوم فيهم حركة على الأقل، '
          'والموجود $historyDaysWithSpending يوم.',
    );
  } else {
    final double months = averageMonthlySpend <= 0
        ? 0
        : snapshot.availableBalance / averageMonthlySpend;
    final double value = (months / fullEmergencyMonths).clamp(0.0, 1.0);
    emergencyAxis = HealthAxis(
      id: 'emergency',
      labelAr: 'الطوارئ',
      weight: 0.25,
      value: value,
      detailAr:
          'رصيدك المتاح ${formatMoney(snapshot.availableBalance)} بيغطي '
          '${months.toStringAsFixed(1)} شهر من مصروفك المعتاد '
          '(${formatMoney(averageMonthlySpend)} في الشهر). الدرجة الكاملة عند '
          '$fullEmergencyMonths شهور.',
    );
  }

  // ٣) الميزانية: كام تصنيف جوّه الحد اللي المستخدم حدده.
  HealthAxis budgetAxis;
  if (snapshot.budgets.isEmpty) {
    budgetAxis = const HealthAxis(
      id: 'budget',
      labelAr: 'الميزانية',
      weight: 0.2,
      value: null,
      detailAr: '',
      missingAr: 'مفيش ميزانية محددة، فمفيش حد نقيس عليه.',
    );
  } else {
    // نفس قواعد شاشة الميزانيات: التصنيف الأم بيتحسب على مصروفه الشامل.
    final BudgetHealth health = budgetHealth(
      snapshot.budgets,
      snapshot.transactions,
      now: snapshot.now,
    );
    final int within = health.within;
    final int total = health.budgeted;
    final double value = total == 0 ? 0 : within / total;
    budgetAxis = HealthAxis(
      id: 'budget',
      labelAr: 'الميزانية',
      weight: 0.2,
      value: value,
      detailAr: '$within من $total تصنيف لسه جوّه الحد الشهري.',
    );
  }

  // ٤) الالتزامات: نسبة الأقساط والاشتراكات من الدخل.
  HealthAxis commitmentAxis;
  if (saving.income <= 0) {
    commitmentAxis = const HealthAxis(
      id: 'commitments',
      labelAr: 'الالتزامات',
      weight: 0.2,
      value: null,
      detailAr: '',
      missingAr: 'مفيش دخل مسجّل في آخر 30 يوم، فنسبة الالتزام مالهاش معنى.',
    );
  } else if (snapshot.monthlyCommitments <= 0) {
    commitmentAxis = const HealthAxis(
      id: 'commitments',
      labelAr: 'الالتزامات',
      weight: 0.2,
      value: 1,
      detailAr: 'مفيش أقساط ولا اشتراكات مسجّلة عندك، فمفيش التزام شهري.',
    );
  } else {
    final double share = snapshot.monthlyCommitments / saving.income;
    final double value =
        ((heavyCommitmentShare - share) /
                (heavyCommitmentShare - comfortableCommitmentShare))
            .clamp(0.0, 1.0);
    commitmentAxis = HealthAxis(
      id: 'commitments',
      labelAr: 'الالتزامات',
      weight: 0.2,
      value: value,
      detailAr:
          'التزاماتك الشهرية ${formatMoney(snapshot.monthlyCommitments)}، '
          'يعني ${(share * 100).round()}% من دخل آخر 30 يوم. الدرجة الكاملة عند '
          '${(comfortableCommitmentShare * 100).round()}% أو أقل.',
    );
  }

  final List<HealthAxis> axes = <HealthAxis>[
    savingAxis,
    emergencyAxis,
    budgetAxis,
    commitmentAxis,
  ];

  final double availableWeight = axes
      .where((HealthAxis a) => a.hasValue)
      .fold<double>(0, (double sum, HealthAxis a) => sum + a.weight);

  // الادخار أساس الدرجة: من غيره الرقم بيتحسب على محاور تانية وبيبقى مش
  // معبّر عن الفلوس اللي بتفضل معاه.
  if (!savingAxis.hasValue) {
    return HealthScore(score: null, axes: axes, reasonAr: savingAxis.missingAr);
  }
  if (availableWeight < 0.5) {
    return HealthScore(
      score: null,
      axes: axes,
      reasonAr:
          'المحاور اللي عندنا بياناتها بتغطي '
          '${(availableWeight * 100).round()}% من الدرجة، والدرجة محتاجة 50% '
          'على الأقل عشان تبقى معبّرة.',
    );
  }

  final double weighted = axes
      .where((HealthAxis a) => a.hasValue)
      .fold<double>(0, (double sum, HealthAxis a) => sum + a.value! * a.weight);
  final int score = (weighted / availableWeight * 100).round().clamp(0, 100);

  return HealthScore(score: score, axes: axes);
}
