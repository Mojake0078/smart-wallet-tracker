// الأقساط: الخطة، والرياضة اللي الشاشات بتعرضها.
//
// المواصفة اللي الشاشات دي اتبنت عليها في docs/instalments-spec (نسخة صاحب المشروع
// المعتمدة). القواعد اللي هنا هي اللي المواصفة بتقولها صريحة:
//   • اتدفع = عدد الأقساط المدفوعة × القسط الشهري.
//   • المتبقي = القسط الشهري × (العدد − المدفوع).
//   • التقدّم = المدفوع ÷ العدد.
//   • القسط الشهري في شاشة «خطة جديدة» = المبلغ ÷ العدد، وده اللي بيتحسب في
//     المعاينة قبل الحفظ.
//   • آخر قسط = تاريخ أول قسط + (العدد − ١) شهور.
//   • التوقّع = إجمالي القسط الشهري بعد ما أقرب خطة بتخلص تخرج، وعدد الشهور
//     لحد ما تخرج.
//
// اللي المواصفة سايباه مفتوح (قسم ٨) مش بيتقرر هنا: مفيش رسوم، ومفيش قاعدة
// تقريب للمبلغ اللي مش بينقسم بالتساوي، ومفيش سلوك للخطة اللي خلصت. اللي
// بيتحسب هنا هو الأرقام اللي المواصفة كتبتها، وخلاص.
import 'package:flutter/material.dart';

/// حالة الخطة. الشاشات المرسومة بتعرض النشطة بس؛ اللي بيحصل للخلّصان مفتوح
/// في المواصفة (٨.٣)، فالحالة موجودة في الموديل ومش بتتقرر لها واجهة هنا.
enum PlanStatus { active, finished }

/// خطة تقسيط واحدة، زي ما الشاشات بتقراها.
@immutable
class InstalmentPlan {
  const InstalmentPlan({
    required this.id,
    required this.providerName,
    required this.providerMark,
    required this.monthlyAmount,
    required this.instalmentCount,
    required this.paidCount,
    required this.startDate,
    this.status = PlanStatus.active,
    this.purchasePrice,
    this.downPayment,
    this.categoryId,
    this.reminderEnabled = true,
    this.reminderDaysBefore = 2,
    this.colorIndex = 0,
  });

  final int id;
  final String providerName;

  /// حروف العلامة (V، CIB، S…). بديل مؤقت مش لوجو براند، زي المواصفة.
  final String providerMark;
  final double monthlyAmount;
  final int instalmentCount;
  final int paidCount;

  /// تاريخ أول قسط.
  final DateTime startDate;
  final PlanStatus status;
  final double? purchasePrice;
  final double? downPayment;
  final String? categoryId;
  final bool reminderEnabled;
  final int reminderDaysBefore;

  /// ترتيب لون الخطة (٠،١،٢…) — المواصفة بتدّي كل خطة لون من التلاتة.
  final int colorIndex;

  int get remainingCount => (instalmentCount - paidCount).clamp(0, instalmentCount);

  /// المدفوع لحد دلوقتي.
  double get paidToDate => monthlyAmount * paidCount;

  /// اللي لسه عليه.
  double get remainingAmount => monthlyAmount * remainingCount;

  /// نسبة التقدّم ٠…١.
  double get progress =>
      instalmentCount <= 0 ? 0 : (paidCount / instalmentCount).clamp(0.0, 1.0);

  /// القسط الجاي: نفس يوم البداية، بعد عدد الأقساط المدفوعة شهور.
  DateTime get nextDueDate => addMonths(startDate, paidCount);

  /// آخر قسط متوقّع.
  DateTime get lastInstalmentDate =>
      addMonths(startDate, (instalmentCount - 1).clamp(0, 10000));

  /// لون الخطة من التلاتة اللي في المواصفة، بالترتيب.
  Color get color => kPlanColors[colorIndex % kPlanColors.length];

  bool get isActive => status == PlanStatus.active;
}

/// ألوان الخطط الثلاثة في المواصفة (كهرماني، أزرق، بنفسجي).
const List<Color> kPlanColors = <Color>[
  Color(0xFFF59E0B),
  Color(0xFF3B82F6),
  Color(0xFF8B5CF6),
];

/// بيضيف شهور مع تثبيت اليوم على آخر يوم في الشهر لما الشهر أقصر.
///
/// ٣١ يناير + شهر = ٢٨/٢٩ فبراير، مش ٣ مارس: القسط بيتحرك لآخر يوم في الشهر
/// ومابيقفزش للي بعده.
DateTime addMonths(DateTime date, int months) {
  final int total = date.month - 1 + months;
  final int year = date.year + (total ~/ 12);
  final int month = (total % 12) + 1;
  final int lastDay = DateUtils.getDaysInMonth(year, month);
  final int day = date.day <= lastDay ? date.day : lastDay;
  return DateTime(year, month, day, date.hour, date.minute);
}

/// القسط الشهري في شاشة «خطة جديدة»: المبلغ ÷ العدد.
///
/// المواصفة بتقول المعاينة مشتقة بالقسط ده، وسايبين مفتوح (٨.٧) اللي يحصل
/// لما القسمة ماتطلعش عدد صحيح. عشان كده الدالة بترجع null في الحالة دي بدل
/// ما تختار قاعدة تقريب من عندها: اللي بيستدعيها هو اللي بيقرر يعرض إيه.
double? exactMonthlyPreview(double amount, int count) {
  if (count <= 0 || amount <= 0) return null;
  final double monthly = amount / count;
  // القسمة بتتحسب على قروش: لو الفرق عن أقرب قرش أصغر من نصف قرش، فهي بالظبط.
  final double rounded = (monthly * 100).roundToDouble() / 100;
  return (monthly - rounded).abs() < 0.0000001 ? rounded : null;
}

/// إجماليات الصفحة: اللي بيتحسب من الخطط النشطة بس، زي ما المرسوم.
@immutable
class InstalmentTotals {
  const InstalmentTotals({
    required this.monthlySum,
    required this.activeCount,
    required this.remainingSum,
    required this.forecastMonthly,
    required this.forecastMonths,
    required this.shares,
  });

  final double monthlySum;
  final int activeCount;
  final double remainingSum;

  /// القسط الشهري بعد ما أقرب خطة تخلص تخرج.
  final double forecastMonthly;

  /// عدد الشهور لحد ما تخرج (عدد الأقساط اللي فاضلة فيها).
  final int forecastMonths;

  /// نصيب كل خطة من الشريط المكوّن، ٠…١، بنفس ترتيب الخطط.
  final List<double> shares;

  bool get isEmpty => activeCount == 0;
}

/// بيحسب الإجماليات من الخطط النشطة.
///
/// الشريط المكوّن بيقسم على مجموع الأقساط الشهرية، ولو المجموع صفر كل
/// الأنصبة صفر (الشاشة مش بترسم شريط في الحالة دي).
InstalmentTotals instalmentTotals(List<InstalmentPlan> plans) {
  final List<InstalmentPlan> active =
      plans.where((InstalmentPlan p) => p.isActive).toList();
  final double monthly =
      active.fold<double>(0, (double s, InstalmentPlan p) => s + p.monthlyAmount);
  final double remaining = active.fold<double>(
      0, (double s, InstalmentPlan p) => s + p.remainingAmount);

  InstalmentPlan? soonest;
  for (final InstalmentPlan p in active) {
    if (p.remainingCount <= 0) continue;
    if (soonest == null || p.remainingCount < soonest.remainingCount) {
      soonest = p;
    }
  }

  final List<double> shares = <double>[
    for (final InstalmentPlan p in active)
      monthly <= 0 ? 0 : (p.monthlyAmount / monthly).clamp(0.0, 1.0),
  ];

  return InstalmentTotals(
    monthlySum: monthly,
    activeCount: active.length,
    remainingSum: remaining,
    forecastMonthly:
        soonest == null ? monthly : (monthly - soonest.monthlyAmount),
    forecastMonths: soonest == null ? 0 : soonest.remainingCount,
    shares: shares,
  );
}

/// «بعد يومين» / «بعد ١٢ يوم» / «النهاردة» — النص اللي تحت الخطة.
///
/// المواصفة بتدّي الأمثلة دي بالنص، فالحساب هنا بالأيام بين تاريخين.
String relativeDaysLabel(DateTime due, DateTime now) {
  final int days = DateTime(due.year, due.month, due.day)
      .difference(DateTime(now.year, now.month, now.day))
      .inDays;
  if (days == 0) return 'النهاردة';
  if (days == 1) return 'بكرة';
  if (days == 2) return 'بعد يومين';
  if (days < 0) return 'متأخر ${-days} يوم';
  if (days <= 10) return 'بعد $days أيام';
  return 'بعد $days يوم';
}

/// «15 ديسمبر» — تاريخ قصير زي ما الصف بيكتبه.
const List<String> kArabicMonths = <String>[
  'يناير',
  'فبراير',
  'مارس',
  'أبريل',
  'مايو',
  'يونيو',
  'يوليو',
  'أغسطس',
  'سبتمبر',
  'أكتوبر',
  'نوفمبر',
  'ديسمبر',
];

String shortArabicDate(DateTime date) =>
    '${date.day} ${kArabicMonths[date.month - 1]}';

String longArabicDate(DateTime date) =>
    '${date.day} ${kArabicMonths[date.month - 1]} ${date.year}';
