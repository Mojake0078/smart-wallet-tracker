// الأقساط: الخطة، والرياضة اللي الشاشات بتعرضها.
//
// المواصفة اللي الشاشات دي اتبنت عليها في docs/instalments-spec (نسخة صاحب المشروع
// المعتمدة). القواعد اللي هنا هي اللي المواصفة بتقولها صريحة:
//   • الخطة بتتعرف بطريقتين: القسط الشهري × العدد، أو المبلغ والفائدة والعدد.
//   • طريقة الفايدة: الفايدة = المبلغ × النسبة مرة واحدة، الإجمالي = المبلغ +
//     الفايدة، والقسط = الإجمالي ÷ العدد مقرّب للقرش. آخر قسط بياخد فرق
//     القرش عشان مجموع الأقساط يساوي الإجمالي بالظبط.
//   • اتدفع = القسط × عدد المدفوع، والمتبقي = الإجمالي − المدفوع.
//   • التقدّم = المدفوع ÷ العدد.
//   • آخر قسط (التاريخ) = تاريخ أول قسط + (العدد − ١) شهور.
//   • التوقّع = إجمالي القسط الشهري بعد ما أقرب خطة بتخلص تخرج، وعدد الشهور
//     لحد ما تخرج.
//
// مفيش رسوم بيحسبها التطبيق، ومفيش قسمة على عدد في أي مكان: القسط بيتكتب أو
// بيتحسب من الإجمالي، والفلوس بتتجمع بالجمع. الخطة اللي خلصت بتختفي من
// القايمة (قرار صاحب المشروع، ١٣ ديسمبر)، وتاريخها بيفضل موجود.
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
    this.financedAmount,
    this.ratePercent,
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

  /// إجمالي الخطة: القسط × العدد، أو المبلغ + الفايدة. المخزّن هو الإجمالي،
  /// فمجموع الأقساط بيساوي رقم واحد بالظبط.
  final double? purchasePrice;
  final double? downPayment;
  final String? categoryId;

  /// المبلغ الممول والنسبة — في طريقة «المبلغ والفائدة» بس.
  final double? financedAmount;
  final double? ratePercent;
  final bool reminderEnabled;
  final int reminderDaysBefore;

  /// ترتيب لون الخطة (٠،١،٢…) — المواصفة بتدّي كل خطة لون من التلاتة.
  final int colorIndex;

  int get remainingCount =>
      (instalmentCount - paidCount).clamp(0, instalmentCount);

  /// إجمالي الخطة. المخزّن لو موجود، وإلا القسط × العدد.
  double get totalAmount => purchasePrice ?? monthlyAmount * instalmentCount;

  /// آخر قسط: الباقي بعد باقي الأقساط. في طريقة الفايدة هو اللي بياخد فرق
  /// القرش، فمجموع الأقساط بيساوي الإجمالي بالظبط.
  double get lastInstalmentAmount =>
      (totalAmount - monthlyAmount * (instalmentCount - 1)).clamp(
        0,
        double.infinity,
      );

  /// المدفوع لحد دلوقتي. آخر قسط بيقفل الإجمالي، فالخطة اللي خلصت مدفوعة
  /// بإجماليها مش بالقسط × العدد.
  double get paidToDate =>
      paidCount >= instalmentCount ? totalAmount : monthlyAmount * paidCount;

  /// اللي لسه عليه.
  double get remainingAmount =>
      (totalAmount - paidToDate).clamp(0, double.infinity);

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

/// قرشين: كل مبلغ بيتقرّب لأقرب قرش قبل ما يتعرض أو يتحفظ.
double _money(double value) => (value * 100).roundToDouble() / 100;

/// إجمالي طريقة «القسط والعدد»: القسط × العدد. مفيش قسمة هنا، فمفيش تقريب
/// ومفيش سؤال عن القسمة اللي مش بالتساوي.
double monthlyPlanTotal(double monthly, int count) =>
    monthly <= 0 || count <= 0 ? 0 : _money(monthly * count);

/// نتيجة طريقة «المبلغ والفائدة والعدد»، والفايدة على المبلغ كله مرة واحدة.
@immutable
class FinancedPlanMath {
  const FinancedPlanMath({
    required this.interest,
    required this.total,
    required this.monthly,
    required this.lastInstalment,
  });

  /// الفايدة = المبلغ × النسبة.
  final double interest;

  /// الإجمالي = المبلغ + الفايدة. ده الرقم اللي بيفضل بالظبط.
  final double total;

  /// القسط الشهري مقرّب للقرش، عشان ده اللي بيتعرض ويتحفظ.
  final double monthly;

  /// آخر قسط: الإجمالي ناقص باقي الأقساط. بياخد فرق القرش، ومجموع الأقساط
  /// بيساوي الإجمالي بالظبط.
  final double lastInstalment;

  /// فرق آخر قسط عن القسط الشهري. صفر في الحالة اللي بتتقسم بالظبط.
  double get lastDifference => _money(lastInstalment - monthly);
}

/// الفايدة = المبلغ × النسبة، والإجمالي = المبلغ + الفايدة، والقسط = الإجمالي ÷
/// العدد. مدخلات مش منطقية بترجع null بدل ما تختار رقم من عندها.
FinancedPlanMath? financedPlanMath(
  double amount,
  double ratePercent,
  int months,
) {
  if (amount <= 0 || months <= 0 || ratePercent < 0) return null;
  final double interest = _money(amount * ratePercent / 100);
  final double total = _money(amount + interest);
  final double monthly = _money(total / months);
  final double last = _money(total - monthly * (months - 1));
  return FinancedPlanMath(
    interest: interest,
    total: total,
    monthly: monthly,
    lastInstalment: last,
  );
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
  final List<InstalmentPlan> active = plans
      .where((InstalmentPlan p) => p.isActive)
      .toList();
  final double monthly = active.fold<double>(
    0,
    (double s, InstalmentPlan p) => s + p.monthlyAmount,
  );
  final double remaining = active.fold<double>(
    0,
    (double s, InstalmentPlan p) => s + p.remainingAmount,
  );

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
    forecastMonthly: soonest == null
        ? monthly
        : (monthly - soonest.monthlyAmount),
    forecastMonths: soonest == null ? 0 : soonest.remainingCount,
    shares: shares,
  );
}

/// «بعد يومين» / «بعد ١٢ يوم» / «النهاردة» — النص اللي تحت الخطة.
///
/// المواصفة بتدّي الأمثلة دي بالنص، فالحساب هنا بالأيام بين تاريخين.
String relativeDaysLabel(DateTime due, DateTime now) {
  final int days = DateTime(
    due.year,
    due.month,
    due.day,
  ).difference(DateTime(now.year, now.month, now.day)).inDays;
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
