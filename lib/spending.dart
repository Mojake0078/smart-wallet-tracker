// قواعد صرف واحدة للتحليلات: مين بيتحسب مصروف، ومين دخل، والاسترداد بيروح فين.
// كل رقم في صفحة التحليلات — هيدر الفترة والحلقة والترتيب وكارت مقارنة الشهور —
// بيقرا من الدوال اللي تحت دي، عشان ما يبقاش في الشاشة الواحدة رقمين لنفس الحاجة.
//
// التحويل مش مصروف ولا دخل لما يكون بين حساباتك إنت، والمحلّل هو اللي بيقرر ده
// من نص الرسالة (lib/transfer_rules.dart): «من حسابك رقم ***4512 إلى حسابك
// الآخر» حركة محايدة، لكن «تم تحويل مبلغ 500 جم لرقم 01012345678» فلوس خرجت
// فعلًا ومصروف حقيقي، رغم إن الاتنين بيتصنّفوا «تحويلات». فالمصروف هنا بيستثني
// الحركة المحايدة بس، مش تصنيف التحويلات كله.
//
// والاسترداد والكاش باك مش دخل: فلوس رجعت من مصروف. فالمصروف اللي بيتعرض هو
// إجمالي الخصومات قبل الاسترداد، زي ما الجملة فوق الحلقة بتقول بنفسها «توزيع
// إجمالي الخصومات قبل خصم الاستردادات والكاش باك»، والاسترداد بيتخصم بعده،
// والصافي = الدخل − المصروف + الاسترداد.
//
// نفس الدوال بتخدم فترتين: الشهر (اللي كان موجود من الأول، ومقارنة الشهور
// والتحليل الشهري بيعتمدوا عليه)، والفترة اللي المستخدم بيختارها في التحليلات
// (lib/analytics_range.dart). مفيش نسخة تانية من القواعد للفترات: الشهر عنده
// ببساطة فترة، وكل الدوال بتعدي على نفس التصنيف.

import 'analytics_range.dart';
import 'categories.dart';
import 'piastres.dart';
import 'transfer_rules.dart';

/// حركة محايدة: تحويل بين حساباتك إنت، مش دخل ومش مصروف.
///
/// التحويل اللي المستخدم بيحدده بنفسه من ورقة المعاملة نوعه `transfer`، والورقة
/// بتعرضه محايد من غير إشارة، فالقاعدة هنا بتمشي على نفس المعنى. والباقي
/// المحلّل هو اللي بيحدده من نص الرسالة.
bool isNeutralMovement(Map<String, dynamic> tx) =>
    tx['type'] == 'transfer' || isNeutralTransfer(tx);

/// الحركات الداخلة اللي بترجّع فلوس اتصرفت قبل كده (استرداد، كاش باك،
/// إلغاء تفويض). دي مش دخل جديد، فبتتخصم من مصروف الشهر.
bool isRefundCredit(Map<String, dynamic> tx) {
  if (tx['type'] != 'credit') return false;
  final text = '${tx['title'] ?? ''} ${tx['raw_sms'] ?? ''}'.toLowerCase();
  return RegExp(
    r'(استرداد|رد مبلغ|لقد تم رد|تم رد|كاش باك|cashback|refund|reversal|'
    r'إلغاء تفويض|credited back|refund alert)',
  ).hasMatch(text);
}

// تصنيف الصف مرة واحدة، من غير ما نبص على التاريخ. كل حاجة تحت بتتفرّع من
// التلاتة دول، فمستحيل يبقى صف مصروف في دالة ودخل في دالة تانية.
bool _isSpendingRow(Map<String, dynamic> tx) =>
    tx['type'] == 'debit' && !isNeutralMovement(tx);

bool _isIncomeRow(Map<String, dynamic> tx) =>
    tx['type'] == 'credit' &&
    !isNeutralMovement(tx) &&
    !isRefundCredit(tx);

bool _isRefundRow(Map<String, dynamic> tx) =>
    !isNeutralMovement(tx) && isRefundCredit(tx);

/// وقت الحركة. `received_at` وقت الرسالة نفسها، و`created_at` وقت التسجيل؛
/// بنقدّم وقت الرسالة عشان رسالة اتستوردت متأخر (مزامنة الصندوق) تفضل في
/// يومها هي، مش في يوم الاستيراد.
DateTime? _whenOf(Map<String, dynamic> tx) {
  final Object? raw = tx['received_at'] ?? tx['created_at'];
  if (raw == null) return null;
  return DateTime.tryParse(raw.toString());
}

bool _inMonth(Map<String, dynamic> tx, DateTime month) {
  final DateTime? when = _whenOf(tx);
  if (when == null) return false;
  return when.year == month.year && when.month == month.month;
}

bool _inRange(Map<String, dynamic> tx, DateRange range) {
  final DateTime? when = _whenOf(tx);
  if (when == null) return false;
  return range.contains(when);
}

/// هل المعاملة دي مصروف في الشهر اللي فيه [now]؟
///
/// خصم، في الشهر الحالي، ومش حركة محايدة. التصنيف مش شرط: التحويل لشخص تاني
/// مصروف حقيقي وبيتصنّف «تحويلات» زي الحركة المحايدة.
bool countsAsSpending(Map<String, dynamic> tx, {DateTime? now}) =>
    _isSpendingRow(tx) && _inMonth(tx, now ?? DateTime.now());

/// المعاملات اللي بتحسب مصروف الشهر، بنفس الترتيب اللي جاي بيها.
List<Map<String, dynamic>> spendingTransactions(
  List<Map<String, dynamic>> transactions, {
  DateTime? now,
}) =>
    spendingTransactionsIn(
        transactions, monthDateRange(now ?? DateTime.now()));

/// إجمالي المصروف على كل تصنيف في الشهر، بالمعرّف الأساسي للتصنيف.
Map<String, double> spendingByCategory(
  List<Map<String, dynamic>> transactions, {
  DateTime? now,
}) =>
    spendingByCategoryIn(transactions, monthDateRange(now ?? DateTime.now()));

/// دخل الشهر: الإيداعات اللي مش استرداد ومش حركة محايدة.
///
/// الاسترداد مش دخل، والتحويل الوارد من حساب تاني بتاعك مش دخل كمان: الاتنين
/// مش فلوس جديدة دخلت من برّه.
double monthIncome(List<Map<String, dynamic>> transactions, {DateTime? now}) =>
    periodTotals(transactions, monthDateRange(now ?? DateTime.now())).income;

/// مصروف الشهر: إجمالي خصومات الشهر، من غير الحركات المحايدة، وقبل خصم
/// الاسترداد. ده نفس الرقم اللي في الحلقة والترتيب تحته.
double monthSpending(List<Map<String, dynamic>> transactions, {DateTime? now}) =>
    periodTotals(transactions, monthDateRange(now ?? DateTime.now()))
        .expenseGross;

/// الاسترداد والكاش باك اللي رجع في الشهر. بيتخصم من المصروف في الصافي.
double monthRefund(List<Map<String, dynamic>> transactions, {DateTime? now}) =>
    periodTotals(transactions, monthDateRange(now ?? DateTime.now())).refund;

/// الصافي = الدخل − المصروف + الاسترداد.
double monthNet(List<Map<String, dynamic>> transactions, {DateTime? now}) =>
    periodTotals(transactions, monthDateRange(now ?? DateTime.now())).net;

/// الشهر الكامل اللي فيه [month]: من أول يوم لآخر لحظة قبل الشهر اللي بعده.
DateRange monthDateRange(DateTime month) => DateRange(
      DateTime(month.year, month.month, 1),
      DateTime(month.year, month.month + 1, 1),
    );

/// إجمالي فترة واحدة: الدخل، والمصروف قبل الاسترداد، والاسترداد.
class PeriodTotals {
  const PeriodTotals({
    required this.income,
    required this.expenseGross,
    required this.refund,
  });

  const PeriodTotals.empty()
      : income = 0,
        expenseGross = 0,
        refund = 0;

  /// الوارد اللي مش استرداد ومش حركة محايدة.
  final double income;

  /// إجمالي الخصومات قبل خصم الاسترداد، من غير الحركات المحايدة.
  final double expenseGross;

  /// الاسترداد والكاش باك اللي رجع.
  final double refund;

  /// الصافي = الدخل − المصروف + الاسترداد. الاسترداد مش دخل، هو مصروف رجع.
  double get net => poundsFromPiastres(piastresFromPounds(income) -
      piastresFromPounds(expenseGross) + piastresFromPounds(refund));

  /// فترة مفيهاش أي رقم. دي مش زي «صافي صفر»: صفر هنا معناه مفيش دخل ولا
  /// مصروف ولا استرداد، والشاشة بتقول كده بدل ما تسيب أصفار من غير تفسير.
  bool get hasNoData => income == 0 && expenseGross == 0 && refund == 0;
}

/// إجمالي الفترة في لفة واحدة على المعاملات.
///
/// لفة واحدة مش تلات: قايمة الفترات بتعرض رقم كل فترة، وست فترات × تلات دوال
/// × آلاف المعاملات كان هيمشي على نفس القايمة 18 مرة كل ما القايمة تتفتح.
PeriodTotals periodTotals(
  List<Map<String, dynamic>> transactions,
  DateRange range,
) {
  int income = 0;
  int expense = 0;
  int refund = 0;
  for (final Map<String, dynamic> tx in transactions) {
    if (!_inRange(tx, range)) continue;
    final int amount = rowPoundsToPiastres(tx['amount']);
    if (_isSpendingRow(tx)) {
      expense += amount;
    } else if (_isIncomeRow(tx)) {
      income += amount;
    } else if (_isRefundRow(tx)) {
      refund += amount;
    }
  }
  return PeriodTotals(income: poundsFromPiastres(income),
      expenseGross: poundsFromPiastres(expense), refund: poundsFromPiastres(refund));
}

/// عدد الحركات اللي في الفترة، بأي نوع.
///
/// بيفرّق بين حاجتين الشاشة بتخلطهم لو سابتهم للصفر: فترة مفيهاش ولا حركة،
/// وفترة فيها حركات بس كلها تحويلات بين حساباتك فملهاش أثر على الأرقام.
int countInRange(
  List<Map<String, dynamic>> transactions,
  DateRange range,
) =>
    transactions.where((Map<String, dynamic> tx) => _inRange(tx, range)).length;

/// حركات المصروف بس، من غير أي فلترة على التاريخ.
///
/// للشاشات اللي بتوصلها القايمة متفلترة أصلاً على فترة مختارة (زي تفصيل
/// التحليلات): الفلترة على الشهر الحالي هنا كانت بتخلي التفصيل يعرض شهر
/// غير اللي فوقه في الهيدر.
List<Map<String, dynamic>> spendingRows(
        List<Map<String, dynamic>> transactions) =>
    transactions
        .where((Map<String, dynamic> tx) => _isSpendingRow(tx))
        .toList();

/// حركات المصروف في الفترة، بنفس ترتيب القايمة.
List<Map<String, dynamic>> spendingTransactionsIn(
  List<Map<String, dynamic>> transactions,
  DateRange range,
) =>
    transactions
        .where((Map<String, dynamic> tx) =>
            _isSpendingRow(tx) && _inRange(tx, range))
        .toList();

/// إجمالي المصروف على كل تصنيف في الفترة، بمعرّف التصنيف الأساسي.
Map<String, double> spendingByCategoryIn(
  List<Map<String, dynamic>> transactions,
  DateRange range,
) {
  final Map<String, int> totals = <String, int>{};
  for (final Map<String, dynamic> tx in spendingTransactionsIn(transactions, range)) {
    final String id = categoryFor(tx['category']?.toString()).id;
    totals[id] = (totals[id] ?? 0) + rowPoundsToPiastres(tx['amount']);
  }
  return totals.map((id, total) => MapEntry(id, poundsFromPiastres(total)));
}

/// الأرقام اللي بتتعرض في هيدر الفترة: أعداد صحيحة، والأربعة بتجمع لبعضها.
///
/// التقريب لوحده بيكسر الجمع: دخل 3,000 ومصروف 1,604.50 واسترداد 200 بيطلعوا
/// 1,596 صافي، بس اللي بيقرا الشاشة بيجمع 3,000 − 1,605 + 200 = 1,595. رقمين
/// على كارت واحد بيقولوا حاجتين. فالصافي بيتقرب من قيمته الحقيقية، والتلاتة
/// التانية بتتظبط بواحد جوه أو بره عشان المعروض يجمع للمعروض.
class RoundedTotals {
  const RoundedTotals(this.income, this.expense, this.refund, this.net);

  final int income;
  final int expense;
  final int refund;
  final int net;

  /// المعروض بيجمع لبعضه بالظبط.
  bool get addsUp => income - expense + refund == net;
}

/// تقريب الفترة بطريقة بتخلي المعروض يجمع لبعضه.
///
/// المصروف هو نفسه مجموع صفوف التصنيفات المعروضة، مش رقم بيتقرب لوحده: الشاشة
/// الواحدة ما ينفعش تقول 1,604 في الهيدر و1,605 في قايمة تحته، واللي بيجمع
/// القايمة بإيده هو اللي بيلاقي الفرق. فالهيدر بياخد تقريب الإجمالي الحقيقي
/// (نفس اللي صفوف القايمة بتوزّعه على نفسها، شوف [roundedShares])، والصافي
/// بيتحسب من الأرقام المعروضة نفسها بدل ما يتقرب لوحده تاني.
RoundedTotals roundedTotals(PeriodTotals totals) {
  final int income = totals.income.round();
  final int expense = totals.expenseGross.round();
  final int refund = totals.refund.round();
  return RoundedTotals(income, expense, refund, income - expense + refund);
}

/// تقريب قايمة مبالغ بحيث مجموع المعروض يساوي تقريب مجموعها الحقيقي.
///
/// كل رقم بياخد الجزء الصحيح بتاعه، والفرق بين تقريب الإجمالي ومجموع الأجزاء
/// الصحيحة بيتوزّع وحدة وحدة على الأرقام اللي كسرها أكبر. النتيجة: الصفوف
/// بتجمع للإجمالي اللي تحت منها بالحرف، ومفيش صف بعيد عن قيمته بأكتر من 1.
/// (المبالغ هنا موجبة دائمًا: مصاريف وتصنيفاتها.)
List<int> roundedShares(List<double> exact) {
  if (exact.isEmpty) return <int>[];
  final double total = exact.fold(0.0, (double s, double v) => s + v);
  final int target = total.round();
  final List<int> shown = <int>[for (final double v in exact) v.floor()];
  int left = target - shown.fold(0, (int s, int v) => s + v);
  final List<int> order = List<int>.generate(exact.length, (int i) => i)
    ..sort((int a, int b) {
      final double fa = exact[a] - exact[a].floorToDouble();
      final double fb = exact[b] - exact[b].floorToDouble();
      final int byFraction = fb.compareTo(fa);
      if (byFraction != 0) return byFraction;
      final int byAmount = exact[b].compareTo(exact[a]);
      return byAmount != 0 ? byAmount : a.compareTo(b);
    });
  for (var i = 0; left > 0 && i < order.length; i++) {
    shown[order[i]] += 1;
    left -= 1;
  }
  for (var i = order.length - 1; left < 0 && i >= 0; i--) {
    shown[order[i]] -= 1;
    left += 1;
  }
  return shown;
}

/// نِسَب مئوية بتجمع 100 بالظبط، بنفس توزيع [roundedShares].
List<int> roundedPercents(List<double> exact) {
  final double total = exact.fold(0.0, (double s, double v) => s + v);
  if (total <= 0) return List<int>.filled(exact.length, 0);
  return roundedShares(<double>[
    for (final double v in exact) v / total * 100,
  ]);
}
