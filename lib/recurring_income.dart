// الدخل المتكرر: اللي بيتكرر كل شهر في الحركات الداخلة، وبكام، وإمتى الجاي.
//
// الفكرة كلها إن ده **توقع** مش رصيد. التطبيق ما بيعرفش إن المرتب هينزل، هو
// شاف نفس الدخل بينزل في نفس اليوم من الشهر قبل كده، فبيقول «متوقع». عشان
// كده الرقم ده ما بينزلش في «تقدر تصرف النهاردة» أبدًا: الفلوس اللي لسه ما
// وصلتش مش فلوس في إيدك، والرقم اللي بيعتمد عليها بيكدب في أول شهر يتأخر.
// بيظهر في مسار الرصيد كخط لوحده، ولما الفلوس توصل بتبقى حركة حقيقية.
import 'commitments.dart';
import 'merchant_rules.dart';
import 'spending.dart';

/// حركة دخل واحدة اتشافت فعلًا.
class IncomeOccurrence {
  const IncomeOccurrence({required this.day, required this.amount});

  final DateTime day;
  final double amount;
}

/// دخل متكرر: اسم، ومبلغ، وفاصل بالأيام، واللي جاي متوقع إمتى.
class RecurringIncome {
  const RecurringIncome({
    required this.key,
    required this.label,
    required this.occurrences,
    required this.amount,
    required this.cadenceDays,
    required this.nextExpected,
    required this.confidence,
  });

  /// مفتاح التاجر اللي الحركات اتجمعت عليه (`ruleKeyFor`)، أو نص العنوان.
  final String key;
  final String label;

  /// الحركات اللي بنى عليها التوقع، الأقدم الأول.
  final List<IncomeOccurrence> occurrences;

  /// المبلغ المتوقع: وسيط المبالغ اللي شافها، مش المتوسط — حركة واحدة غريبة
  /// ما تسحبش التوقع معاها.
  final double amount;

  /// الفاصل بالأيام بين الحركات (وسيط الفواصل).
  final int cadenceDays;

  /// الحركة الجاية المتوقعة.
  final DateTime nextExpected;

  /// قد إيه إحنا واثقين: من عدد الحركات، وانتظام الفاصل، وثبات المبلغ.
  final double confidence;

  /// التوقع ده مبني على كام حركة. بيتعرض للمستخدم بالحرف: «على ٣ مرات».
  int get occurrenceCount => occurrences.length;

  /// «متأكد» لما الدليل قوي، «متوقع» في النص، «لسه بادي» لما يكون مرتين بس.
  String get confidenceText {
    // ٤ شهور نضيفة = متأكد. التلاتة لسه «متوقع»: مرتين مش دليل، وتلاتة
    // لسه ممكن تكون مصادفة، وأربعة نمط.
    if (confidence >= 0.7) return 'متأكد';
    if (confidence >= 0.5) return 'متوقع';
    return 'لسه بادي';
  }

  /// تذكير قبل اليوم المتوقع بيومين — نفس مهلة تذكير الاشتراكات.
  DateTime get reminderDay => nextExpected.subtract(const Duration(days: 2));

  /// ليه التذكير ممكن ما يشتغلش. الجملة دي بتتعرض للمستخدم، ومفيش تذكير
  /// «صامت»: التطبيق بيقول إنه مش هيقدر ينبّه بدل ما يسيب المستخدم يفتكره.
  String? get reminderBlocker {
    if (!nextExpected.isAfter(
      DateTime(nextExpected.year, nextExpected.month, nextExpected.day),
    )) {
      return 'اليوم المتوقع فات، فمفيش تذكير هيتجدول.';
    }
    return null;
  }
}

/// أقل عدد مرات عشان نعتبر الدخل متكرر.
const int kRecurringIncomeMinOccurrences = 2;

/// الفاصل المسموح: شهري. برّه المدى ده مش دخل متكرر بالمعنى اللي بنحسبه.
const int kRecurringIncomeMinCadence = 26;
const int kRecurringIncomeMaxCadence = 35;

/// تفاوت الفاصل المسموح بالأيام (المرتب يوم ٢٥ ممكن ييجي ٢٤ أو ٢٦).
const int kRecurringIncomeCadenceTolerance = 4;

/// تفاوت المبلغ المسموح: ١٥٪. أوسع من كده يبقى مش نفس الدخل.
const double kRecurringIncomeAmountTolerance = 0.15;

double _median(List<double> values) {
  final List<double> sorted = List<double>.of(values)..sort();
  if (sorted.isEmpty) return 0;
  final int middle = sorted.length ~/ 2;
  if (sorted.length.isOdd) return sorted[middle];
  return (sorted[middle - 1] + sorted[middle]) / 2;
}

/// الحركات اللي تصلح تكون دخل: إضافة، مش تحويل بين حساباتك، ومش استرداد.
///
/// نفس تصنيف `spending.dart` — الاسترداد فلوس رجعت من مصروف، مش دخل جديد،
/// والتحويل بين حساباتك مش دخل أصلًا.
bool countsAsIncome(Map<String, dynamic> tx) {
  if (tx['type'] != 'credit') return false;
  if (isNeutralMovement(tx)) return false;
  if (isRefundCredit(tx)) return false;
  return ((tx['amount'] as num?)?.toDouble() ?? 0) > 0;
}

/// الدخل المتكرر من الحركات.
///
/// الشروط، وكلها مقصودة تبقى صريحة:
///   • نفس المفتاح (اسم التاجر بعد التطبيع) — مش نفس المبلغ في أي حاجة.
///   • الفاصل بين الحركات شهري (٢٦–٣٥ يوم، بتفاوت ٤ أيام).
///   • المبلغ جوّه ١٥٪ من الوسيط.
///   • مرتين على الأقل، وإلا ده مش نمط، ده حركة.
List<RecurringIncome> detectRecurringIncome(
  List<Map<String, dynamic>> transactions, {
  DateTime? now,
}) {
  final DateTime today = dayStart(now ?? forecastClock());
  final Map<String, List<IncomeOccurrence>> byKey =
      <String, List<IncomeOccurrence>>{};
  final Map<String, String> labels = <String, String>{};

  for (final Map<String, dynamic> tx in transactions) {
    if (!countsAsIncome(tx)) continue;
    final DateTime? when = DateTime.tryParse(
      '${tx['received_at'] ?? tx['created_at'] ?? ''}',
    );
    if (when == null) continue;
    final DateTime day = dayStart(when);
    if (day.isAfter(today)) continue;
    final String title = '${tx['title'] ?? ''}'.trim();
    final String key = ruleKeyFor(title) ?? title.toLowerCase();
    if (key.isEmpty) continue;
    labels.putIfAbsent(key, () => title);
    byKey
        .putIfAbsent(key, () => <IncomeOccurrence>[])
        .add(
          IncomeOccurrence(
            day: day,
            amount: (tx['amount'] as num?)?.toDouble() ?? 0,
          ),
        );
  }

  final List<RecurringIncome> out = <RecurringIncome>[];
  for (final MapEntry<String, List<IncomeOccurrence>> entry in byKey.entries) {
    final List<IncomeOccurrence> items = entry.value
      ..sort(
        (IncomeOccurrence a, IncomeOccurrence b) => a.day.compareTo(b.day),
      );
    if (items.length < kRecurringIncomeMinOccurrences) continue;

    final List<int> gaps = <int>[
      for (int i = 1; i < items.length; i++)
        items[i].day.difference(items[i - 1].day).inDays,
    ];
    final double medianGap = _median(
      gaps.map((int g) => g.toDouble()).toList(),
    );
    if (medianGap < kRecurringIncomeMinCadence ||
        medianGap > kRecurringIncomeMaxCadence) {
      continue;
    }
    final bool gapsHold = gaps.every(
      (int gap) => (gap - medianGap).abs() <= kRecurringIncomeCadenceTolerance,
    );
    if (!gapsHold) continue;

    final List<double> amounts = items
        .map((IncomeOccurrence o) => o.amount)
        .toList();
    final double medianAmount = _median(amounts);
    if (medianAmount <= 0) continue;
    final bool amountsHold = amounts.every(
      (double amount) =>
          (amount - medianAmount).abs() <=
          medianAmount * kRecurringIncomeAmountTolerance,
    );
    if (!amountsHold) continue;

    // الثقة: مرتين = ٠٫٥، وكل مرة زيادة +٠٫١٢، ونقص بسيط لو الفاصل مش منتظم
    // بالظبط. السقف ٠٫٩ لأن التوقع عمره ما يبقى يقين.
    final double jitter = gaps.isEmpty
        ? 0
        : gaps
                  .map((int g) => (g - medianGap).abs())
                  .reduce((a, b) => a > b ? a : b) /
              kRecurringIncomeCadenceTolerance;
    final double confidence = (0.5 + 0.12 * (items.length - 2) - 0.08 * jitter)
        .clamp(0.2, 0.9)
        .toDouble();

    out.add(
      RecurringIncome(
        key: entry.key,
        label: labels[entry.key] ?? entry.key,
        occurrences: items,
        amount: medianAmount,
        cadenceDays: medianGap.round(),
        // الشهر الجاي بنفس اليوم، مش +٣٠ يوم.
        nextExpected: nextIncomeDay(
          RecurringIncome(
            key: entry.key,
            label: labels[entry.key] ?? entry.key,
            occurrences: items,
            amount: medianAmount,
            cadenceDays: medianGap.round(),
            nextExpected: items.last.day,
            confidence: 0,
          ),
          items.last.day,
        ),
        confidence: confidence,
      ),
    );
  }

  out.sort(
    (RecurringIncome a, RecurringIncome b) =>
        a.nextExpected.compareTo(b.nextExpected),
  );
  return out;
}

/// اليوم اللي بعده بشهر لو الفاصل شهري، أو +الفاصل لو مش شهري.
///
/// الفاصل الشهري بيمشي بالشهر مش بـ٣٠ يوم: المرتب يوم ٢٥ بينزل يوم ٢٥ كل شهر،
/// ولو حسبناها +٣٠ كان التوقع بيتزحلق يوم كل شهر ويبان غلط بعد تلات شهور.
DateTime nextIncomeDay(RecurringIncome income, DateTime current) {
  if (income.cadenceDays < kRecurringIncomeMinCadence ||
      income.cadenceDays > kRecurringIncomeMaxCadence) {
    return dayStart(current.add(Duration(days: income.cadenceDays)));
  }
  final int year = current.month == 12 ? current.year + 1 : current.year;
  final int month = current.month == 12 ? 1 : current.month + 1;
  final int lastDay = DateTime(year, month + 1, 0).day;
  return DateTime(year, month, current.day > lastDay ? lastDay : current.day);
}

/// الدخل المتوقع اللي هيقع في مدى [from]..[to]، يوم بيوم.
///
/// بيتكرر بالفاصل اللي اتشاف لحد آخر المدى. الحركة اللي فات معادها ما
/// بتتحسبش: «متوقع» معناها جاي، مش «كان المفروض».
Map<DateTime, double> expectedIncomeByDay(
  List<RecurringIncome> incomes, {
  required DateTime from,
  required DateTime to,
}) {
  final DateTime start = dayStart(from);
  final DateTime end = dayStart(to);
  final Map<DateTime, double> out = <DateTime, double>{};
  for (final RecurringIncome income in incomes) {
    DateTime day = dayStart(income.nextExpected);
    int guard = 0;
    while (!day.isAfter(end) && guard < 40) {
      guard++;
      if (!day.isBefore(start)) {
        out[day] = (out[day] ?? 0) + income.amount;
      }
      day = nextIncomeDay(income, day);
    }
  }
  return out;
}
