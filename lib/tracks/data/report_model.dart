/// أرقام التقرير: كل اللي التقرير بيعرضه محسوب هنا مرة واحدة، من نفس دوال
/// `spending.dart` اللي التحليلات والتقرير الشهري بيستخدموها.
///
/// الملف منطق بس: مفيش ويدجت ومفيش قاعدة بيانات. الاختبار بيقارن الأرقام
/// بالحركات اللي دخلت، والـPDF والـExcel بيقروا من الكائن ده، فمستحيل يبقى
/// للملف والمكتوب رقمين.
library;

import 'package:flutter/foundation.dart' show immutable;

import '../../analytics_range.dart' show DateRange;
import '../../categories.dart' show categoryFor;
import '../../spending.dart';
import 'labels.dart';
import 'period.dart';

/// سطر في جدول جوه التقرير: تصنيف أو متجر.
@immutable
class OraReportLine {
  const OraReportLine({
    required this.label,
    required this.amount,
    this.count = 0,
    this.sharePercent = 0,
  });

  final String label;
  final double amount;

  /// عدد الحركات اللي اتجمّعت في السطر ده.
  final int count;

  /// نسبة من إجمالي المصروف (0..100)، مقرّبة بحيث مجموع السطور = 100.
  final int sharePercent;
}

/// سطر حساب: صافي حركته في الفترة وعدد حركاته.
@immutable
class OraReportAccountLine {
  const OraReportAccountLine({
    required this.label,
    required this.net,
    required this.count,
  });

  final String label;

  /// صافي أثر الحركات على الحساب (إيداع بالموجب وخصم بالسالب، والتحويل بين
  /// حساباتك صفر زي ما `DatabaseService.balanceEffectOf` بيقول).
  final double net;
  final int count;
}

/// تقرير فترة واحدة، جاهز للعرض والطباعة والتصدير.
@immutable
class OraPeriodReport {
  const OraPeriodReport({
    required this.period,
    required this.transactionCount,
    required this.incomeCount,
    required this.expenseCount,
    required this.refundCount,
    required this.neutralCount,
    required this.undatedCount,
    required this.income,
    required this.expenseGross,
    required this.refund,
    required this.categories,
    required this.merchants,
    required this.accounts,
    required this.unlinkedCount,
    required this.firstAt,
    required this.lastAt,
    required this.unknowns,
  });

  final OraPeriod period;

  /// عدد الحركات اللي وقتها جوه الفترة، بأي نوع.
  final int transactionCount;
  final int incomeCount;
  final int expenseCount;
  final int refundCount;

  /// تحويلات بين حساباتك: مش دخل ومش مصروف.
  final int neutralCount;

  /// حركات في التطبيق من غير تاريخ خالص، فمستحيل تتحدد لفترة.
  final int undatedCount;

  final double income;
  final double expenseGross;
  final double refund;

  final List<OraReportLine> categories;
  final List<OraReportLine> merchants;
  final List<OraReportAccountLine> accounts;

  /// حركات في الفترة مش مربوطة بحساب، فمش داخلة في تقسيم الحسابات.
  final int unlinkedCount;

  final DateTime? firstAt;
  final DateTime? lastAt;

  /// اللي التقرير مش بيعرفه، بالعربي، بيتطبع في آخر كل تقرير.
  final List<String> unknowns;

  /// الصافي = الدخل − المصروف + الاسترداد (نفس معنى `PeriodTotals.net`).
  double get net => income - expenseGross + refund;

  /// فترة مفيهاش ولا حركة: التقرير بيقول كده، ومابيتولّدش ملف فاضي.
  bool get isEmpty => transactionCount == 0;

  /// فترة فيها حركات بس كلها تحويلات بين حساباتك: الأرقام كلها صفر وده مش خطأ.
  bool get hasNoMoney =>
      income == 0 && expenseGross == 0 && refund == 0 && transactionCount > 0;
}

/// بيبني تقرير الفترة من كل الحركات ومن الحسابات.
///
/// [transactions] كل صفوف جدول `transactions` زي ما `getTransactions` بترجّعها،
/// و[accounts] صفوف جدول `accounts`. الترتيب مش مهم: الدالة بتفلتر بالفترة.
OraPeriodReport buildOraPeriodReport(
  List<Map<String, dynamic>> transactions,
  List<Map<String, dynamic>> accounts,
  OraPeriod period, {
  int topMerchants = 8,
}) {
  final PeriodTotals totals = periodTotals(
    transactions,
    DateRange(period.start, period.endExclusive),
  );

  int incomeCount = 0;
  int expenseCount = 0;
  int refundCount = 0;
  int neutralCount = 0;
  int undatedCount = 0;
  int unlinked = 0;
  DateTime? first;
  DateTime? last;

  // صافي كل حساب في الفترة، من نفس قاعدة أثر الحركة على الرصيد.
  final Map<int, double> accountNet = <int, double>{};
  final Map<int, int> accountCount = <int, int>{};
  final Map<String, double> merchantTotals = <String, double>{};
  final Map<String, int> merchantCounts = <String, int>{};

  for (final Map<String, dynamic> tx in transactions) {
    final DateTime? when = oraWhenOf(tx);
    if (when == null) {
      undatedCount++;
      continue;
    }
    if (!period.contains(when)) continue;
    if (first == null || when.isBefore(first)) first = when;
    if (last == null || when.isAfter(last)) last = when;

    final double amount = (tx['amount'] as num?)?.toDouble() ?? 0;
    final String type = '${tx['type'] ?? ''}';
    final bool neutral = isNeutralMovement(tx);
    final bool refund = isRefundCredit(tx);
    if (neutral) {
      neutralCount++;
    } else if (refund) {
      refundCount++;
    } else if (type == 'credit') {
      incomeCount++;
    } else {
      expenseCount++;
    }

    final Object? rawAccount = tx['account_id'];
    if (rawAccount is num) {
      final int id = rawAccount.toInt();
      final double effect = oraBalanceEffect(type, amount);
      accountNet[id] = (accountNet[id] ?? 0) + effect;
      accountCount[id] = (accountCount[id] ?? 0) + 1;
    } else {
      unlinked++;
    }

    // أكبر المتاجر بتتحسب من حركات المصروف بس، زي التقرير الشهري.
    if (type == 'debit' && !neutral) {
      final String label = '${tx['title'] ?? ''}'.trim();
      final String key = label.isEmpty ? '—' : label;
      merchantTotals[key] = (merchantTotals[key] ?? 0) + amount;
      merchantCounts[key] = (merchantCounts[key] ?? 0) + 1;
    }
  }

  // التصنيفات: نفس دالة التحليلات، عشان الشاشة والتقرير ما يختلفوش.
  final Map<String, double> byCategory = spendingByCategoryIn(
    transactions,
    DateRange(period.start, period.endExclusive),
  );
  final List<MapEntry<String, double>> categoryEntries =
      byCategory.entries.toList()
        ..sort((MapEntry<String, double> a, MapEntry<String, double> b) {
          final int byAmount = b.value.compareTo(a.value);
          return byAmount != 0 ? byAmount : a.key.compareTo(b.key);
        });

  final List<double> categoryAmounts = <double>[
    for (final MapEntry<String, double> entry in categoryEntries) entry.value,
  ];
  final List<int> categoryPercents = roundedPercents(categoryAmounts);
  final List<OraReportLine> categories = <OraReportLine>[
    for (int i = 0; i < categoryEntries.length; i++)
      OraReportLine(
        label: categoryFor(categoryEntries[i].key).label,
        amount: categoryEntries[i].value,
        sharePercent: categoryPercents[i],
      ),
  ];

  final List<MapEntry<String, double>> merchantEntries =
      merchantTotals.entries.toList()
        ..sort((MapEntry<String, double> a, MapEntry<String, double> b) {
          final int byAmount = b.value.compareTo(a.value);
          return byAmount != 0 ? byAmount : a.key.compareTo(b.key);
        });
  final List<OraReportLine> merchants = <OraReportLine>[
    for (final MapEntry<String, double> entry in merchantEntries.take(
      topMerchants,
    ))
      OraReportLine(
        label: entry.key,
        amount: entry.value,
        count: merchantCounts[entry.key] ?? 0,
      ),
  ];

  final List<OraReportAccountLine> accountLines = <OraReportAccountLine>[];
  for (final Map<String, dynamic> account in accounts) {
    final Object? rawId = account['id'];
    if (rawId is! num) continue;
    final int id = rawId.toInt();
    final int count = accountCount[id] ?? 0;
    final bool closed = account['closed_at'] != null;
    // الحساب اللي مالوش حركات في الفترة ومش مقفول بيتعرض بصفر: المستخدم
    // محتاج يشوف إنه موجود ومحصلش عليه حاجة، مش إنه اختفى.
    if (count == 0 && closed) continue;
    accountLines.add(
      OraReportAccountLine(
        label: oraAccountLabel(account),
        net: accountNet[id] ?? 0,
        count: count,
      ),
    );
  }
  accountLines.sort((OraReportAccountLine a, OraReportAccountLine b) {
    final int byCount = b.count.compareTo(a.count);
    return byCount != 0 ? byCount : a.label.compareTo(b.label);
  });

  final List<String> unknowns = <String>[
    'التقرير بيقرا الحركات المسجّلة في التطبيق بس. أي حركة ما وصلتش رسالة، أو '
        'المحلّل ما قراهاش، مش محسوبة هنا.',
    'المبالغ زي ما الرسالة كتبتها. التطبيق مابيحوّلش عملة، فلو رسالة بعملة '
        'تانية، رقمها داخل هنا على إنه جنيه.',
  ];
  if (unlinked > 0) {
    unknowns.add(
      '${oraCountLabel(unlinked, 'حركة', 'حركتين', 'حركات')} في '
      'الفترة مش مربوطة بحساب، فمش داخلة في تقسيم الحسابات اللي تحت.',
    );
  }
  if (undatedCount > 0) {
    unknowns.add(
      '${oraCountLabel(undatedCount, 'حركة', 'حركتين', 'حركات')} '
      'في التطبيق من غير تاريخ، فمستحيل تتحدد لفترة، ومش داخلة في أي تقرير.',
    );
  }
  if (neutralCount > 0) {
    unknowns.add(
      '${oraCountLabel(neutralCount, 'تحويل', 'تحويلين', 'تحويلات')} '
      'بين حساباتك: مش دخل ومش مصروف، فمش داخل في الصافي.',
    );
  }
  if (totals.refund > 0) {
    unknowns.add(
      'الاسترداد مش دخل: بيتخصم من المصروف في الصافي، زي شاشة '
      'التحليلات.',
    );
  }
  if (totals.hasNoData &&
      !period.contains(DateTime.now()) &&
      incomeCount + expenseCount + refundCount > 0) {
    unknowns.add('مفيش دخل ولا مصروف في الفترة دي رغم إن فيها حركات.');
  }

  return OraPeriodReport(
    period: period,
    transactionCount: incomeCount + expenseCount + refundCount + neutralCount,
    incomeCount: incomeCount,
    expenseCount: expenseCount,
    refundCount: refundCount,
    neutralCount: neutralCount,
    undatedCount: undatedCount,
    income: totals.income,
    expenseGross: totals.expenseGross,
    refund: totals.refund,
    categories: categories,
    merchants: merchants,
    accounts: accountLines,
    unlinkedCount: unlinked,
    firstAt: first,
    lastAt: last,
    unknowns: unknowns,
  );
}

/// أثر الحركة على رصيد الحساب. نفس قاعدة `DatabaseService.balanceEffectOf`،
/// بس هنا عشان الحساب يبقى في مكان واحد يقراه التقرير والاختبار.
double oraBalanceEffect(String type, double amount) {
  if (type == 'credit') return amount;
  if (type == 'transfer') return 0;
  return -amount;
}
