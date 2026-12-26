// اكتشاف الاشتراكات: قراءة بس، واقتراح بس. مفيش اشتراك بيتعمل من غير ما
// المستخدم يقول «أيوه».
//
// الدليل المطلوب قبل ما نقترح اشتراك (كله لازم يتوفر):
//  ١. تلات خصومات على الأقل لنفس المتجر (مفتاح واحد من `ruleKeyFor`). اتنين
//     مش كفاية: نفس المحل مرتين في شهر حاجة عادية، مش اشتراك.
//  ٢. المسافة بين الخصومات شهرية: الوسيط بين 26 و35 يوم، وكل فاصل بين 24 و40
//     يوم. لو فيه فاصل طويل أو قصير، دي مش سلسلة شهرية.
//  ٣. المبالغ قريبة: كل مبلغ في حدود 5% من الوسيط (وبحد أدنى 1 جنيه للتقريب).
//     اشتراك بيغيّر سعره كل شهر مش اشتراك ثابت، ومش بنقترحه.
//  ٤. مش حركة محايدة ولا استرداد، والمفتاح مش فاضي ولا عنوان عملية عام
//     («خصم من الحساب» مش اسم خدمة).
//
// الناتج اقتراحات بتتعرض في شاشة، ومحدش بياخد أثر غير لما المستخدم يثبّتها.
import 'merchant_rules.dart';
import 'operation_label.dart';
import 'spending.dart';

/// اشتراك مقترح من السجل.
class SubscriptionSuggestion {
  const SubscriptionSuggestion({
    required this.merchantKey,
    required this.label,
    required this.amount,
    required this.occurrences,
    required this.lastChargedAt,
    required this.nextExpectedAt,
  });

  final String merchantKey;

  /// الاسم اللي بيتعرض (أغلب عنوان اتكتب على الخصومات).
  final String label;

  /// الوسيط، مش آخر مبلغ: رقم واحد ثابت يقدر المستخدم يقارنه.
  final double amount;
  final int occurrences;
  final DateTime lastChargedAt;

  /// آخر خصم + الوسيط بين الفواصل، بيتعرض كـ«متوقع».
  final DateTime nextExpectedAt;
}

const int kSubscriptionMinOccurrences = 3;
const int kSubscriptionMinGapDays = 24;
const int kSubscriptionMaxGapDays = 40;
const int kSubscriptionMedianMinDays = 26;
const int kSubscriptionMedianMaxDays = 35;
const double kSubscriptionAmountTolerance = 0.05;
const double kSubscriptionAmountFloor = 1.0;

DateTime? _txDate(Map<String, dynamic> tx) =>
    DateTime.tryParse('${tx['received_at'] ?? tx['created_at'] ?? ''}');

double _median(List<double> values) {
  if (values.isEmpty) return 0;
  final List<double> sorted = List<double>.of(values)..sort();
  final int mid = sorted.length ~/ 2;
  return sorted.length.isOdd
      ? sorted[mid]
      : (sorted[mid - 1] + sorted[mid]) / 2;
}

/// الاقتراحات من سجل المعاملات. [dismissed] مفاتيح المستخدم قال عليها «مش
/// اشتراك»، فمابترجعش تاني.
List<SubscriptionSuggestion> detectSubscriptions(
  List<Map<String, dynamic>> transactions, {
  Set<String> dismissed = const <String>{},
  DateTime? now,
}) {
  final Map<String, List<Map<String, dynamic>>> byMerchant =
      <String, List<Map<String, dynamic>>>{};
  for (final Map<String, dynamic> tx in transactions) {
    if (tx['type'] != 'debit') continue;
    if (isNeutralMovement(tx) || isRefundCredit(tx)) continue;
    final String title = (tx['title'] ?? '').toString();
    // عنوان عملية عام مش اسم خدمة، فمينفعش يكون اشتراك.
    if (title.isEmpty || isOperationTitle(title)) continue;
    final String? key = ruleKeyFor(title);
    if (key == null || key.isEmpty) continue;
    if (dismissed.contains(key)) continue;
    byMerchant.putIfAbsent(key, () => <Map<String, dynamic>>[]).add(tx);
  }

  final List<SubscriptionSuggestion> out = <SubscriptionSuggestion>[];
  byMerchant.forEach((String key, List<Map<String, dynamic>> rows) {
    if (rows.length < kSubscriptionMinOccurrences) return;
    final List<Map<String, dynamic>> sorted =
        List<Map<String, dynamic>>.of(rows)..sort(
          (a, b) =>
              (_txDate(a) ?? DateTime(0)).compareTo(_txDate(b) ?? DateTime(0)),
        );
    final List<DateTime> dates = <DateTime>[
      for (final Map<String, dynamic> row in sorted)
        if (_txDate(row) != null) _txDate(row)!,
    ];
    if (dates.length < kSubscriptionMinOccurrences) return;

    final List<double> gaps = <double>[
      for (var i = 1; i < dates.length; i++)
        dates[i].difference(dates[i - 1]).inHours / 24.0,
    ];
    if (gaps.any(
      (double g) => g < kSubscriptionMinGapDays || g > kSubscriptionMaxGapDays,
    )) {
      return;
    }
    final double medianGap = _median(gaps);
    if (medianGap < kSubscriptionMedianMinDays ||
        medianGap > kSubscriptionMedianMaxDays) {
      return;
    }

    final List<double> amounts = <double>[
      for (final Map<String, dynamic> row in sorted)
        (row['amount'] as num).toDouble(),
    ];
    final double medianAmount = _median(amounts);
    if (medianAmount <= 0) return;
    final double tolerance = (medianAmount * kSubscriptionAmountTolerance)
        .clamp(kSubscriptionAmountFloor, double.infinity);
    if (amounts.any((double a) => (a - medianAmount).abs() > tolerance)) return;

    final Map<String, int> labelCounts = <String, int>{};
    for (final Map<String, dynamic> row in sorted) {
      final String title = (row['title'] ?? '').toString();
      labelCounts[title] = (labelCounts[title] ?? 0) + 1;
    }
    final String label =
        (labelCounts.entries.toList()
              ..sort((a, b) => b.value.compareTo(a.value)))
            .first
            .key;

    out.add(
      SubscriptionSuggestion(
        merchantKey: key,
        label: label,
        amount: medianAmount,
        occurrences: dates.length,
        lastChargedAt: dates.last,
        nextExpectedAt: dates.last.add(Duration(days: medianGap.round())),
      ),
    );
  });
  out.sort((a, b) => b.amount.compareTo(a.amount));
  return out;
}
