// الأقساط: الأرقام المشتقة اللي المواصفة كتبتها بالنص.
//
// كل اختبار هنا بيحمي رقم من المواصفة: اتدفع، المتبقي، التقدّم، آخر قسط،
// التوقّع، والمعاينة. اللي المواصفة سايباه مفتوح (قسم ٨) مش متقرر هنا،
// والاختبار الوحيد اللي بيلمسه هو إن القسمة غير المتساوية بترجع null بدل ما
// تختار قاعدة تقريب.
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/instalments.dart';
import 'package:smart_bank_tracker_egypt/main.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

InstalmentPlan _plan({
  int id = 1,
  String name = 'فاليو',
  double monthly = 1250,
  int count = 18,
  int paid = 7,
  DateTime? start,
  PlanStatus status = PlanStatus.active,
  int colorIndex = 0,
}) => InstalmentPlan(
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
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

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

  test('the first instalment date is the start date, and the last is n-1 months on', () {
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
      _plan(
        id: 4,
        monthly: 900,
        count: 3,
        paid: 0,
        status: PlanStatus.finished,
      ),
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
      _plan(id: 4, monthly: 900, count: 8, paid: 2, colorIndex: 0),
    ]);
    expect(t.monthlySum, 5350.0);
    // أقرب خطة تخلص هي رقم ٣ (٣ أقساط فاضلة)، فالـ١٢٠٠ بتخرج من الإجمالي.
    expect(t.forecastMonthly, 4150.0);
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

  test('the add-plan preview multiplies the instalment by the months', () {
    // طريقة «القسط والعدد»: 1,875 × 12 = 22,500. مفيش قسمة، فمفيش تقريب.
    expect(monthlyPlanTotal(1875, 12), 22500.0);
    expect(monthlyPlanTotal(206.75, 6), 1240.50);
    expect(monthlyPlanTotal(0, 12), 0);
    expect(monthlyPlanTotal(100, 0), 0);
  });

  test('the financed preview is flat interest over the whole amount', () {
    // ١٠,٠٠٠ على ١٢٪ لمدة ١٢ شهر: فايدة ١,٢٠٠، إجمالي ١١,٢٠٠، قسط ٩٣٣.٣٣،
    // وآخر قسط بياخد فرق القرش (٩٣٣.٣٧) عشان المجموع يساوي الإجمالي بالظبط.
    final FinancedPlanMath m = financedPlanMath(10000, 12, 12)!;
    expect(m.interest, 1200.0);
    expect(m.total, 11200.0);
    expect(m.monthly, 933.33);
    expect(m.lastInstalment, 933.37);
    expect(m.monthly * 11 + m.lastInstalment, closeTo(11200.0, 0.0001));
  });

  test('a zero rate is a normal plan, not a zero total', () {
    // ١٠,٠٠٠ على ٠٪ لمدة ١٢ شهر: مفيش فايدة، الإجمالي ١٠,٠٠٠، والقسط ٨٣٣.٣٣
    // وآخر قسط بياخد فرق القرش.
    final FinancedPlanMath m = financedPlanMath(10000, 0, 12)!;
    expect(m.interest, 0.0);
    expect(m.total, 10000.0);
    expect(m.monthly, 833.33);
    expect(m.lastInstalment, 833.37);
    expect(m.monthly * 11 + m.lastInstalment, closeTo(10000.0, 0.0001));
  });

  test('the financed preview refuses nonsense instead of guessing', () {
    expect(financedPlanMath(0, 12, 12), isNull);
    expect(financedPlanMath(10000, 12, 0), isNull);
    expect(financedPlanMath(10000, -1, 12), isNull);
  });

  test('a plan total is the instalment times the months', () {
    final InstalmentPlan p = _plan();
    expect(p.totalAmount, 22500.0);
    expect(p.lastInstalmentAmount, 1250.0);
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

  test('a plan and its payments round-trip through the database', () async {
    final db = await DatabaseService.openForTesting();
    addTearDown(db.closeForTesting);
    final int id = await db.addInstalmentPlan(
      providerName: 'فاليو',
      providerMark: 'V',
      monthlyAmount: 1250,
      instalmentCount: 18,
      startDate: DateTime(2026, 6, 10),
      purchasePrice: 22500,
      downPayment: 2500,
      categoryId: 'home',
    );
    expect(
      await db.recordInstalmentPayment(id, paidAt: DateTime(2026, 6, 10)),
      isTrue,
    );
    expect(
      await db.recordInstalmentPayment(id, paidAt: DateTime(2026, 7, 10)),
      isTrue,
    );

    final InstalmentPlan plan = (await db.getInstalmentPlans()).single;
    expect(plan.paidCount, 2);
    expect(plan.paidToDate, 2500);
    expect(plan.remainingAmount, 20000);
    expect(plan.nextDueDate, DateTime(2026, 8, 10));
    final List<Map<String, Object?>> payments = await db.instalmentPayments(id);
    expect(payments, hasLength(2));
    expect(payments.first['instalment_index'], 2);
    expect(payments.first['amount'], 1250.0);

    // آخر قسط مابيتعدّاش العدد، والخطة مابتتغيّرش من نفسها (٨.٣ مفتوح).
    for (var i = 0; i < 16; i++) {
      expect(await db.recordInstalmentPayment(id), isTrue);
    }
    expect(await db.recordInstalmentPayment(id), isFalse);
    final InstalmentPlan full = (await db.getInstalmentPlans()).single;
    expect(full.paidCount, 18);
    expect(full.remainingAmount, 0);
    expect(full.status, PlanStatus.active);
  });
}
