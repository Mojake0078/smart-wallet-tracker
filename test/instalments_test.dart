// الأقساط: الأرقام المشتقة اللي المواصفة كتبتها بالنص.
//
// كل اختبار هنا بيحمي رقم من المواصفة: اتدفع، المتبقي، التقدّم، آخر قسط،
// التوقّع، والمعاينة. اللي المواصفة سايباه مفتوح (قسم ٨) مش متقرر هنا،
// والاختبار الوحيد اللي بيلمسه هو إن القسمة غير المتساوية بترجع null بدل ما
// تختار قاعدة تقريب.
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/instalments.dart';

InstalmentPlan _plan({
  int id = 1,
  String name = 'فاليو',
  double monthly = 1250,
  int count = 18,
  int paid = 7,
  DateTime? start,
  PlanStatus status = PlanStatus.active,
  int colorIndex = 0,
}) =>
    InstalmentPlan(
      id: id,
      providerName: name,
      providerMark: 'V',
      monthlyAmount: monthly,
      instalmentCount: count,
      paidCount: paid,
      startDate: start ?? DateTime(2026, 6, 10),
      status: status,
      colorIndex: colorIndex,
    );

void main() {
  test('the plan detail numbers follow the spec formulas', () {
    // الشاشة ٣: 7 من 18، 1,250 شهري، متبقي 13,750 (= 11 × 1,250).
    //
    // «اتدفع» في اللقطة مكتوب 7,500، وده 6 × 1,250 مش 7 — تناقض في بيانات
    // العيّنة اللي اللقطة اترسمت بيها، مش في القاعدة. المواصفة في §١٠ بتقول
    // صريح: اتدفع = عدد المدفوع × القسط الشهري، فده اللي الكود بيعمله.
    final InstalmentPlan p = _plan();
    expect(p.paidToDate, 8750.0);
    expect(p.remainingAmount, 13750.0);
    expect(p.remainingCount, 11);
    expect(p.progress, closeTo(7 / 18, 1e-9));
    expect(p.nextDueDate, DateTime(2027, 1, 10));
    expect(p.lastInstalmentDate, DateTime(2027, 11, 10));
  });

  test('the first instalment date is the start date, and the last is n-1 months on',
      () {
    final InstalmentPlan fresh = _plan(paid: 0, start: DateTime(2026, 6, 10));
    expect(fresh.nextDueDate, DateTime(2026, 6, 10));
    expect(fresh.lastInstalmentDate, DateTime(2027, 11, 10));
  });

  test('a month that is shorter keeps the instalment on its last day', () {
    // 31 يناير + شهر = آخر يوم في فبراير، مش 3 مارس.
    final InstalmentPlan p = _plan(paid: 1, start: DateTime(2027, 1, 31));
    expect(p.nextDueDate, DateTime(2027, 2, 28));
  });

  test('the totals count active plans only, as drawn', () {
    final InstalmentTotals t = instalmentTotals(<InstalmentPlan>[
      _plan(id: 1, monthly: 1250, count: 18, paid: 7),
      _plan(id: 2, monthly: 2000, count: 12, paid: 3, colorIndex: 1),
      _plan(id: 3, monthly: 1200, count: 6, paid: 3, colorIndex: 2),
      _plan(id: 4, monthly: 900, count: 3, paid: 0, status: PlanStatus.finished),
    ]);
    expect(t.activeCount, 3);
    expect(t.monthlySum, 4450.0);
    expect(t.remainingSum, 13750 + 2000 * 9 + 1200 * 3);
    expect(t.shares, hasLength(3));
    expect(t.shares.reduce((a, b) => a + b), closeTo(1.0, 1e-9));
  });

  test('the forecast drops the plan that ends soonest', () {
    // الشاشة ١: بينزل لـ 3,550 في 3 شهور — أقرب خطة فاضل فيها 3 أقساط
    // بقسط 900. هنستخدم نفس الشكل: خطة 900 فاضل فيها 3.
    final InstalmentTotals t = instalmentTotals(<InstalmentPlan>[
      _plan(id: 1, monthly: 1250, count: 18, paid: 7),
      _plan(id: 2, monthly: 2000, count: 12, paid: 3, colorIndex: 1),
      _plan(id: 3, monthly: 1200, count: 6, paid: 3, colorIndex: 2),
      _plan(id: 4, monthly: 900, count: 5, paid: 2, colorIndex: 0),
    ]);
    expect(t.monthlySum, 5350.0);
    expect(t.forecastMonthly, 4450.0);
    expect(t.forecastMonths, 3);
  });

  test('no plans means zero everywhere, not a crash', () {
    final InstalmentTotals t = instalmentTotals(<InstalmentPlan>[]);
    expect(t.isEmpty, isTrue);
    expect(t.monthlySum, 0);
    expect(t.shares, isEmpty);
    expect(t.forecastMonthly, 0);
    expect(t.forecastMonths, 0);
  });

  test('the add-plan preview divides exactly when it can', () {
    // الشاشة ٤: 22,500 على 12 = 1,875 بالظبط.
    expect(exactMonthlyPreview(22500, 12), 1875.0);
    // الشاشة ٦: 1,240.50 على 6 = 206.75 بالظبط.
    expect(exactMonthlyPreview(1240.50, 6), 206.75);
  });

  test('an uneven division returns null instead of a rounding rule', () {
    // ١,٢٤٠.٥٠ على ١٢ = 103.375 — المواصفة بتسيبها مفتوحة (٨.٧).
    expect(exactMonthlyPreview(1240.50, 12), isNull);
    expect(exactMonthlyPreview(22500, 7), isNull);
    expect(exactMonthlyPreview(0, 12), isNull);
    expect(exactMonthlyPreview(100, 0), isNull);
  });

  test('the relative label reads like the copy', () {
    final DateTime now = DateTime(2026, 12, 13);
    expect(relativeDaysLabel(DateTime(2026, 12, 15), now), 'بعد يومين');
    expect(relativeDaysLabel(DateTime(2026, 12, 13), now), 'النهاردة');
    expect(relativeDaysLabel(DateTime(2026, 12, 14), now), 'بكرة');
    expect(relativeDaysLabel(DateTime(2026, 12, 20), now), 'بعد 7 أيام');
    expect(relativeDaysLabel(DateTime(2026, 12, 1), now), 'متأخر 12 يوم');
  });

  test('dates read in the app format', () {
    expect(shortArabicDate(DateTime(2026, 12, 15)), '15 ديسمبر');
    expect(longArabicDate(DateTime(2027, 11, 10)), '10 نوفمبر 2027');
  });
}
