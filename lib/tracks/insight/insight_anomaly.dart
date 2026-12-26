/// «أيام أو فواتير أعلى من المعتاد» — البند 17.
///
/// السؤال اللي الملف ده بيجاوب عليه: إيه اللي المستخدم عمله النهارده أو في آخر
/// كام يوم وهو أعلى من اللي هو متعوّد عليه؟ والإجابة لازم تكون من تاريخه هو،
/// مش من رقم عام ولا من حد يحدده التطبيق.
///
/// «المعتاد» هنا وسيط مجموع اليوم: بنجمع مصروف كل يوم لوحده، وبناخد الوسيط
/// بتاع الأيام اللي فيها مصروف. ليه الوسيط مش المتوسط الحسابي: المتوسط بيتحرّك
/// مع صف واحد كبير، فأي يوم غالي هو نفسه يرفع «المعتاد» ويخفي نفسه. والوسيط
/// بيسيب الصفوف الشاذة على حالها.
///
/// وفاتورة التاجر بتتقاس على فواتيره هو: وسيط فواتيره السابقة، بشرط إن عنده
/// 3 فواتير قبل كده على الأقل. أقل من كده مفيش «معتاد» للتاجر ده، والشاشة
/// بتقول كده بدل ما تقارن برقم من عندها.
///
/// كل رقم في التقرير بيطلّع معاه الصفوف اللي اتولد منها: `InsightDayTotal`
/// بيشيل معرّفات الصفوف بتاعة اليوم، والشاشة بتعرض الأيام دي للمستخدم لما
/// يدوس على سطر الأساس. يعني أي رقم على الشاشة ينفع يتتبّع لحد الصف.
library;

import 'package:flutter/foundation.dart';

import '../../analytics_range.dart';
import '../../money_format.dart';
import '../../spending.dart';
import 'insight_snapshot.dart';

/// يوم واحد في نافذة الأساس: مجموعه، وعدد عملياته، ومعرّفات صفوفه.
@immutable
class InsightDayTotal {
  const InsightDayTotal({
    required this.day,
    required this.total,
    required this.count,
    required this.rowIds,
  });

  final DateTime day;
  final double total;
  final int count;
  final List<int> rowIds;
}

/// الأساس اللي كل مقارنة في الشاشة بتتقاس عليه.
@immutable
class InsightBaseline {
  const InsightBaseline({
    required this.from,
    required this.to,
    required this.days,
    required this.rows,
    required this.usualDay,
  });

  final DateTime from;
  final DateTime to;

  /// الأيام اللي فيها مصروف، الأقدم الأول.
  final List<InsightDayTotal> days;

  /// عدد عمليات المصروف اللي دخلت في الحساب.
  final int rows;

  /// اليوم المعتاد: وسيط مجموع اليوم.
  final double usualDay;

  int get daysWithSpending => days.length;

  /// السطر اللي بيتعرض تحت العنوان، وهو نفسه اللي بيفتح تفصيل الأيام.
  String get basisAr =>
      'المعتاد محسوب من $daysWithSpending يوم فيه مصروف، '
      'من ${insightDateAr(from)} لحد ${insightDateAr(to)}، '
      'ومن $rows عملية مسجّلة.';
}

/// نوع التنبيه: يوم غالي، ولا فاتورة تاجر غالية.
enum InsightAnomalyKind { day, bill }

/// تنبيه واحد على الشاشة.
@immutable
class InsightAnomaly {
  const InsightAnomaly({
    required this.kind,
    required this.titleAr,
    required this.detailAr,
    required this.amount,
    required this.usual,
    required this.baselineRowIds,
    this.day,
  });

  final InsightAnomalyKind kind;

  /// العنوان اللي المستخدم بيقراه.
  final String titleAr;

  /// الجملة اللي تحته: الرقم، والمعتاد، ومن فين جالوا.
  final String detailAr;

  final double amount;
  final double usual;

  /// الصفوف اللي المعتاد اتحسب منها، عشان الرقم يفضل قابل للتتبّع.
  final List<int> baselineRowIds;

  final DateTime? day;

  /// كام مرة الرقم ده أكبر من المعتاد. صفر لما المعتاد يكون صفر.
  double get times => usual <= 0 ? 0 : amount / usual;
}

/// التقرير كامل: إما أرقام، أو سبب واضح إن التاريخ مش كفاية.
@immutable
class InsightAnomalyReport {
  const InsightAnomalyReport({
    required this.hasEnoughHistory,
    required this.baseline,
    required this.items,
    required this.windowDays,
    required this.minSpendingDays,
    this.reasonAr,
  });

  final bool hasEnoughHistory;

  /// ليه مفيش أرقام. موجود بس لما [hasEnoughHistory] تكون false.
  final String? reasonAr;

  final InsightBaseline baseline;
  final List<InsightAnomaly> items;
  final int windowDays;
  final int minSpendingDays;

  bool get isEmpty => items.isEmpty;

  /// جملة الحالة لما مفيش تنبيهات (ومعاها الأساس، فمفيش «تمام» من غير دليل).
  String get allClearAr =>
      'مفيش حاجة النهارده أعلى من المعتاد. اليوم المعتاد عندك '
      '${formatMoney(baseline.usualDay)}.';
}

/// بيحسب التنبيهات من اللقطة.
///
/// [windowDays] طول نافذة الأساس (٩٠ يوم = تلات شهور زي المطلوب)،
/// و[minSpendingDays] أقل عدد أيام فيها مصروف يسمح بأي مقارنة.
/// [dayFloor] و[billFloor] أرضية بالمليم: الفرق لازم يبقى ملحوظ بالفلوس مش
/// بالنسبة بس، عشان 12 ج.م مقابل 5 ج.م ما تطلعش تنبيه.
InsightAnomalyReport analyseAnomalies(
  InsightSnapshot snapshot, {
  int windowDays = 90,
  int minSpendingDays = 14,
  double dayFloor = 100,
  double billFloor = 100,
  int minBills = 3,
  int billLookbackDays = 3,
}) {
  final DateTime today = insightDayStart(snapshot.now);
  final DateTime tomorrow = DateTime(today.year, today.month, today.day + 1);
  final DateTime windowStart = DateTime(
    today.year,
    today.month,
    today.day - (windowDays - 1),
  );

  // نافذة الأساس بتنتهي قبل النهارده: اليوم اللي بنقيسه ماينفعش يبقى جزء من
  // الرقم اللي بنقيس بيه.
  final DateRange window = DateRange(windowStart, today);
  final List<Map<String, dynamic>> windowRows = insightSpendingRows(
    snapshot,
    window,
  );

  final Map<String, List<Map<String, dynamic>>> byDay =
      <String, List<Map<String, dynamic>>>{};
  for (final Map<String, dynamic> row in windowRows) {
    final DateTime? when = insightWhen(row);
    if (when == null) continue;
    byDay
        .putIfAbsent(insightDayKey(when), () => <Map<String, dynamic>>[])
        .add(row);
  }
  final List<InsightDayTotal> days = <InsightDayTotal>[];
  for (final MapEntry<String, List<Map<String, dynamic>>> entry
      in byDay.entries) {
    final List<Map<String, dynamic>> rows = entry.value;
    final DateTime day = insightDayStart(insightWhen(rows.first)!);
    days.add(
      InsightDayTotal(
        day: day,
        total: rows.fold<double>(
          0,
          (double s, Map<String, dynamic> r) => s + insightAmount(r),
        ),
        count: rows.length,
        rowIds: <int>[
          for (final Map<String, dynamic> r in rows) insightRowId(r),
        ],
      ),
    );
  }
  days.sort((InsightDayTotal a, InsightDayTotal b) => a.day.compareTo(b.day));

  final double usualDay = insightMedian(<double>[
    for (final InsightDayTotal d in days) d.total,
  ]);

  final InsightBaseline baseline = InsightBaseline(
    from: windowStart,
    to: DateTime(today.year, today.month, today.day - 1),
    days: days,
    rows: windowRows.length,
    usualDay: usualDay,
  );

  if (days.length < minSpendingDays) {
    return InsightAnomalyReport(
      hasEnoughHistory: false,
      reasonAr:
          'المقارنة محتاجة $minSpendingDays يوم فيه مصروف على الأقل في '
          'آخر $windowDays يوم. عندك ${days.length} يوم لحد دلوقتي، فمفيش رقم '
          'نقارن بيه بدل ما نخترع واحد.',
      baseline: baseline,
      items: const <InsightAnomaly>[],
      windowDays: windowDays,
      minSpendingDays: minSpendingDays,
    );
  }

  final List<InsightAnomaly> items = <InsightAnomaly>[];

  // ١) النهارده نفسه مقابل اليوم المعتاد.
  final List<Map<String, dynamic>> todayRows = insightSpendingRows(
    snapshot,
    DateRange(today, tomorrow),
  );
  final double todayTotal = todayRows.fold<double>(
    0,
    (double s, Map<String, dynamic> r) => s + insightAmount(r),
  );
  if (todayTotal >= usualDay * 2 && todayTotal >= dayFloor) {
    items.add(
      InsightAnomaly(
        kind: InsightAnomalyKind.day,
        titleAr: 'اليوم أعلى من المعتاد',
        detailAr:
            'صرفت النهارده ${formatMoney(todayTotal)}، واليوم المعتاد عندك '
            '${formatMoney(usualDay)} — يعني ${(todayTotal / usualDay).toStringAsFixed(1)} '
            'مرة. الحساب من ${days.length} يوم فيه مصروف.',
        amount: todayTotal,
        usual: usualDay,
        baselineRowIds: <int>[
          for (final InsightDayTotal d in days) ...d.rowIds,
        ],
        day: today,
      ),
    );
  }

  // ٢) فواتير التاجر مقابل فواتيره هو.
  final DateTime billStart = DateTime(
    today.year,
    today.month,
    today.day - (billLookbackDays - 1),
  );
  final List<Map<String, dynamic>> recentRows = insightSpendingRows(
    snapshot,
    DateRange(billStart, tomorrow),
  );
  for (final Map<String, dynamic> row in recentRows) {
    final DateTime? when = insightWhen(row);
    if (when == null) continue;
    final String merchant = insightMerchant(row);
    if (merchant.isEmpty) continue;
    final DateTime rowDay = insightDayStart(when);
    final List<Map<String, dynamic>> previous = <Map<String, dynamic>>[
      for (final Map<String, dynamic> other in windowRows)
        if (insightMerchant(other) == merchant &&
            (insightWhen(other) == null ||
                insightDayStart(insightWhen(other)!).isBefore(rowDay)))
          other,
    ];
    if (previous.length < minBills) continue;
    final double usualBill = insightMedian(<double>[
      for (final Map<String, dynamic> p in previous) insightAmount(p),
    ]);
    if (usualBill <= 0) continue;
    final double amount = insightAmount(row);
    if (amount < usualBill * 1.5 || amount - usualBill < billFloor) continue;
    items.add(
      InsightAnomaly(
        kind: InsightAnomalyKind.bill,
        titleAr: 'فاتورة $merchant أعلى من المعتاد',
        detailAr:
            '${formatMoney(amount)} بدل ${formatMoney(usualBill)}، '
            'والمعتاد محسوب من ${previous.length} فاتورة سابقة لنفس التاجر.',
        amount: amount,
        usual: usualBill,
        baselineRowIds: <int>[
          for (final Map<String, dynamic> p in previous) insightRowId(p),
        ],
        day: rowDay,
      ),
    );
  }

  // الفاتورة الأغلى في المقدمة بعد تنبيه اليوم.
  items.sort((InsightAnomaly a, InsightAnomaly b) {
    if (a.kind != b.kind) {
      return a.kind == InsightAnomalyKind.day ? -1 : 1;
    }
    return (b.amount - b.usual).compareTo(a.amount - a.usual);
  });

  return InsightAnomalyReport(
    hasEnoughHistory: true,
    baseline: baseline,
    items: items,
    windowDays: windowDays,
    minSpendingDays: minSpendingDays,
  );
}

/// مجموع مصروف يوم واحد، ومعاه عدد عملياته. الشاشة بتستخدمه في سطر «النهارده».
({double total, int count}) insightDayTotalOf(
  InsightSnapshot snapshot,
  DateTime day,
) {
  final DateRange range = DateRange(
    insightDayStart(day),
    DateTime(day.year, day.month, day.day + 1),
  );
  final List<Map<String, dynamic>> rows = spendingTransactionsIn(
    snapshot.transactions,
    range,
  );
  return (
    total: rows.fold<double>(
      0,
      (double s, Map<String, dynamic> r) => s + insightAmount(r),
    ),
    count: rows.length,
  );
}
