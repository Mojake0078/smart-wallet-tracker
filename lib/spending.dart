// قواعد صرف واحدة للتحليلات: مين بيتحسب مصروف، ومين دخل، والاسترداد بيروح فين.
// كل رقم في صفحة التحليلات — كارت الشهر والحلقة والترتيب وكارت مقارنة الشهور —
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

import 'categories.dart';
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

/// هل الحركة دي واقعة في الشهر اللي فيه [month]؟
bool _inMonth(Map<String, dynamic> tx, DateTime month) {
  final Object? raw = tx['received_at'] ?? tx['created_at'];
  final DateTime? when = DateTime.tryParse(raw?.toString() ?? '');
  if (when == null) return false;
  return when.year == month.year && when.month == month.month;
}

/// هل المعاملة دي مصروف في الشهر اللي فيه [now]؟
///
/// خصم، في الشهر الحالي، ومش حركة محايدة. التصنيف مش شرط: التحويل لشخص تاني
/// مصروف حقيقي وبيتصنّف «تحويلات» زي الحركة المحايدة.
bool countsAsSpending(Map<String, dynamic> tx, {DateTime? now}) =>
    tx['type'] == 'debit' &&
    !isNeutralMovement(tx) &&
    _inMonth(tx, now ?? DateTime.now());

/// المعاملات اللي بتحسب مصروف الشهر، بنفس الترتيب اللي جاي بيها.
List<Map<String, dynamic>> spendingTransactions(
  List<Map<String, dynamic>> transactions, {
  DateTime? now,
}) =>
    transactions
        .where((Map<String, dynamic> tx) => countsAsSpending(tx, now: now))
        .toList();

/// إجمالي المصروف على كل تصنيف في الشهر، بالمعرّف الأساسي للتصنيف.
Map<String, double> spendingByCategory(
  List<Map<String, dynamic>> transactions, {
  DateTime? now,
}) {
  final Map<String, double> totals = <String, double>{};
  for (final Map<String, dynamic> tx in spendingTransactions(transactions, now: now)) {
    final String id = categoryFor(tx['category']?.toString()).id;
    totals[id] = (totals[id] ?? 0) + (tx['amount'] as num).toDouble();
  }
  return totals;
}

/// دخل الشهر: الإيداعات اللي مش استرداد ومش حركة محايدة.
///
/// الاسترداد مش دخل، والتحويل الوارد من حساب تاني بتاعك مش دخل كمان: الاتنين
/// مش فلوس جديدة دخلت من برّه.
double monthIncome(List<Map<String, dynamic>> transactions, {DateTime? now}) {
  final DateTime month = now ?? DateTime.now();
  return transactions.where((Map<String, dynamic> tx) {
    if (tx['type'] != 'credit') return false;
    if (!_inMonth(tx, month)) return false;
    if (isNeutralMovement(tx)) return false;
    return !isRefundCredit(tx);
  }).fold(0.0, (double sum, Map<String, dynamic> tx) =>
      sum + (tx['amount'] as num).toDouble());
}

/// مصروف الشهر: إجمالي خصومات الشهر، من غير الحركات المحايدة، وقبل خصم
/// الاسترداد. ده نفس الرقم اللي في الحلقة والترتيب تحتها.
double monthSpending(List<Map<String, dynamic>> transactions, {DateTime? now}) =>
    spendingTransactions(transactions, now: now).fold(0.0,
        (double sum, Map<String, dynamic> tx) =>
            sum + (tx['amount'] as num).toDouble());

/// الاسترداد والكاش باك اللي رجع في الشهر. بيتخصم من المصروف في الصافي.
double monthRefund(List<Map<String, dynamic>> transactions, {DateTime? now}) {
  final DateTime month = now ?? DateTime.now();
  return transactions.where((Map<String, dynamic> tx) {
    if (!_inMonth(tx, month)) return false;
    if (isNeutralMovement(tx)) return false;
    return isRefundCredit(tx);
  }).fold(0.0, (double sum, Map<String, dynamic> tx) =>
      sum + (tx['amount'] as num).toDouble());
}

/// الصافي = الدخل − المصروف + الاسترداد.
double monthNet(List<Map<String, dynamic>> transactions, {DateTime? now}) =>
    monthIncome(transactions, now: now) -
    monthSpending(transactions, now: now) +
    monthRefund(transactions, now: now);
