// ربط رسالة البنك بالاشتراك المثبّت.
//
// اللي كان موجود قبل الملف ده: `detectSubscriptions` (lib/subscriptions.dart)
// بيقترح اشتراك من السجل، والمستخدم بيثبّته فيبقى صف في جدول `subscriptions`.
// لكن الخصم الشهري اللي بيوصل بعد كده كان بيتسجل معاملة عادية، ومفيش حاجة
// تقول إنه خصم الاشتراك ده — لا في الصف ولا في الشاشة.
//
// القواعد هنا كلها شروط، وأي واحدة تفشل معناها «مش خصم اشتراك»:
//  ١. خصم بس. دخل أو تحويل بين حساباتك أو استرداد مش خصم اشتراك.
//  ٢. نفس مفتاح المتجر اللي الاقتراح اتبنى عليه (`ruleKeyFor`)، مش تشابه نص:
//     «NETFLIX.COM» و«Netflix» مفتاح واحد، و«AMAZON» مش «AMAZON PRIME».
//  ٣. الاشتراك مفعّل. اللي المستخدم قافله من الشاشة مش بيتربط عليه.
//  ٤. المبلغ بره السماحية مش بيترفض بصمت: بيتربط وبيتعلم «المبلغ اتغيّر»
//     عشان يبان في الشاشة. اشتراك زاد سعره من غير ما حد يقول حاجة هو بالظبط
//     اللي المستخدم عايز يعرفه.
//
// والقاعدة الأخيرة: «الجاي» بيتقدّم للأمام بس. رسالة قديمة اتستوردت من
// الصندوق مابترجّعش تاريخ الخصم الجاي لورا.
import 'merchant_rules.dart';
import 'operation_label.dart';
import 'spending.dart';

/// السماحية في المبلغ، بنفس قاعدة الاقتراح (`kSubscriptionAmountTolerance`)
/// وبحد أدنى جنيه للتقريب: ٥٪ من المتوقع، أو جنيه، أيهم أكبر.
double subscriptionAmountTolerance(double expected) =>
    (expected.abs() * 0.05).clamp(1.0, double.infinity);

/// خصم اتطابق مع اشتراك مثبّت.
class SubscriptionChargeMatch {
  const SubscriptionChargeMatch({
    required this.subscriptionId,
    required this.merchantKey,
    required this.expectedAmount,
    required this.actualAmount,
    required this.cadenceDays,
    required this.currentNextDue,
  });

  final int subscriptionId;
  final String merchantKey;

  /// المبلغ المثبّت على الاشتراك وقت الخصم.
  final double expectedAmount;
  final double actualAmount;
  final int cadenceDays;
  final DateTime? currentNextDue;

  /// الفرق أكبر من السماحية: بيتسجل، بس بيتعلم عشان يبان.
  bool get amountChanged =>
      (actualAmount - expectedAmount).abs() >
      subscriptionAmountTolerance(expectedAmount);
}

bool _isEnabled(Map<String, dynamic> subscription) {
  final Object? column = subscription['enabled'];
  return column == null || (column as num).toInt() != 0;
}

/// الخصم ده خصم أنهي اشتراك؟ `null` يعني مفيش تطابق، والمعاملة بتفضل زي ما هي.
SubscriptionChargeMatch? matchChargeToSubscription(
  Map<String, dynamic> transaction,
  Iterable<Map<String, dynamic>> subscriptions,
) {
  if (transaction['type'] != 'debit') return null;
  if (isNeutralMovement(transaction) || isRefundCredit(transaction))
    return null;
  final String title = '${transaction['title'] ?? ''}';
  // عنوان عملية عام («خصم من الحساب») مش اسم خدمة، فمينفعش يبقى اشتراك.
  if (title.isEmpty || isOperationTitle(title)) return null;
  final String? key = ruleKeyFor(title);
  if (key == null) return null;
  final double actual = (transaction['amount'] as num?)?.toDouble() ?? 0;
  if (actual <= 0) return null;
  for (final Map<String, dynamic> subscription in subscriptions) {
    if ('${subscription['merchant_key'] ?? ''}' != key) continue;
    if (!_isEnabled(subscription)) continue;
    final double expected = (subscription['amount'] as num?)?.toDouble() ?? 0;
    if (expected <= 0) continue;
    return SubscriptionChargeMatch(
      subscriptionId: (subscription['id'] as num).toInt(),
      merchantKey: key,
      expectedAmount: expected,
      actualAmount: actual,
      cadenceDays: (subscription['cadence_days'] as num?)?.toInt() ?? 30,
      currentNextDue: DateTime.tryParse('${subscription['next_due_at'] ?? ''}'),
    );
  }
  return null;
}

/// تاريخ الخصم الجاي بعد ما الخصم [chargedAt] اتسجل.
///
/// بيتقدّم للأمام بس: لو المحسوب أقدم من المخزّن، المخزّن بيفضل زي ما هو.
/// السبب إن الاستيراد القديم بيدخل رسايل قديمة، وخصم من سنة مش معناه إن
/// الاشتراك جاي الشهر اللي فات.
DateTime? advancedNextDue({
  required DateTime? current,
  required DateTime chargedAt,
  required int cadenceDays,
}) {
  final int days = cadenceDays > 0 ? cadenceDays : 30;
  final DateTime candidate = chargedAt.add(Duration(days: days));
  if (current == null) return candidate;
  return candidate.isAfter(current) ? candidate : null;
}
