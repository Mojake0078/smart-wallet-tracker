/// تحليلات بالفئة والتاجر والفترة — البند 40.
///
/// الصفحة كانت بتعرض الفئة والتاجر للشهر الحالي بس، والمقارنة كانت بين شهرين
/// كاملين. الناقص كان حاجتين: تفصيل بالتاجر جوه الفترة المختارة، ومقارنة صريحة
/// بالفترة اللي قبلها بنفس الطول. الملف ده بيبني الاتنين من نفس الصفوف.
///
/// «الفترة السابقة» مش الشهر اللي فات دايماً: لو المستخدم شايف «هذا الأسبوع»
/// فالسابقة هي الأسبوع اللي قبله، ولو شايف «آخر ٣ شهور» على شكل شهر فالسابقة
/// هي الشهر اللي قبله. عشان كده الدالة `previousRangeOf` مكتوبة صريحة لكل
/// فترة، ومفيش طرح أيام في مكان تاني.
///
/// كل صف في التحليل بيشيل اللي قبله: المبلغ، ومبلغ الفترة السابقة، والفرق.
/// فالجملة «أقل بـ120 ج.م من الفترة السابقة» بتتحسب من نفس الصفين اللي
/// الشاشة بتعرضهم، مش من رقم إجمالي جانب.
library;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart' show Color, IconData;

import '../../analytics_range.dart';
import '../../categories.dart';
import '../../merchant_alias.dart';
import '../../money_format.dart';
import '../../spending.dart';
import 'insight_snapshot.dart';

/// صف واحد في التحليل: تصنيف أو تاجر، في الفترة وفي اللي قبلها.
@immutable
class InsightPeriodRow {
  const InsightPeriodRow({
    required this.key,
    required this.label,
    required this.amount,
    required this.previousAmount,
    required this.count,
    required this.previousCount,
    this.icon,
    this.color,
  });

  final String key;
  final String label;
  final double amount;
  final double previousAmount;
  final int count;
  final int previousCount;
  final IconData? icon;
  final Color? color;

  double get delta => amount - previousAmount;

  /// نسبة الصف من مصروف الفترة (٠ لما الفترة فاضية).
  double shareOf(double total) => total <= 0 ? 0 : amount / total;

  bool get isNewThisPeriod => previousAmount <= 0 && amount > 0;
  bool get disappeared => amount <= 0 && previousAmount > 0;
  bool get unchanged => delta.abs() < 0.5;

  /// المقارنة الصريحة بالفترة السابقة. النص هو اللي بيظهر تحت الصف.
  String get comparisonAr {
    if (isNewThisPeriod) {
      return 'جديد في الفترة دي — مكانش في الفترة السابقة';
    }
    if (disappeared) {
      return 'مكانش في الفترة دي — كان ${formatMoney(previousAmount)} في الفترة السابقة';
    }
    if (unchanged) {
      return 'زي الفترة السابقة (${formatMoney(previousAmount)})';
    }
    final String word = delta < 0 ? 'أقل بـ' : 'أكتر بـ';
    return '$word${formatMoney(delta.abs())} من الفترة السابقة '
        '(${formatMoney(previousAmount)})';
  }
}

/// التقرير كامل لفترة واحدة.
@immutable
class InsightPeriodReport {
  const InsightPeriodReport({
    required this.range,
    required this.current,
    required this.previous,
    required this.totals,
    required this.previousTotals,
    required this.currentCount,
    required this.previousCount,
    required this.byCategory,
    required this.byMerchant,
    this.reasonAr,
  });

  final AnalyticsRange range;
  final DateRange current;
  final DateRange previous;
  final PeriodTotals totals;
  final PeriodTotals previousTotals;
  final int currentCount;
  final int previousCount;
  final List<InsightPeriodRow> byCategory;
  final List<InsightPeriodRow> byMerchant;

  /// ليه مفيش أرقام: الفترتين فاضيين. ساعتها مفيش مقارنة، والشاشة بتقول كده.
  final String? reasonAr;

  bool get hasData => reasonAr == null;

  /// مقارنة المصروف بالفترة السابقة، بالجملة.
  String get expenseComparisonAr {
    final double delta = totals.expenseGross - previousTotals.expenseGross;
    if (previousTotals.expenseGross <= 0 && totals.expenseGross <= 0) {
      return 'مفيش مصاريف في الفترتين.';
    }
    if (previousTotals.expenseGross <= 0) {
      return 'مفيش مصاريف في الفترة السابقة، فمفيش مقارنة للمصروف.';
    }
    if (delta.abs() < 0.5) {
      return 'المصروف زي الفترة السابقة بالظبط '
          '(${formatMoney(previousTotals.expenseGross)}).';
    }
    final String word = delta < 0 ? 'أقل بـ' : 'أكتر بـ';
    return 'المصروف $word${formatMoney(delta.abs())} من الفترة السابقة '
        '(${formatMoney(previousTotals.expenseGross)}).';
  }

  /// مقارنة الدخل بالفترة السابقة، بنفس الطريقة.
  String get incomeComparisonAr {
    final double delta = totals.income - previousTotals.income;
    if (previousTotals.income <= 0 && totals.income <= 0) {
      return 'مفيش دخل مسجّل في الفترتين.';
    }
    if (previousTotals.income <= 0) {
      return 'مفيش دخل مسجّل في الفترة السابقة.';
    }
    if (delta.abs() < 0.5) {
      return 'الدخل زي الفترة السابقة (${formatMoney(previousTotals.income)}).';
    }
    final String word = delta < 0 ? 'أقل بـ' : 'أكتر بـ';
    return 'الدخل $word${formatMoney(delta.abs())} من الفترة السابقة '
        '(${formatMoney(previousTotals.income)}).';
  }

  /// نص الفترة اللي بتقارن بيها، عشان الشاشة تقول «مقارنة بـ…».
  String get previousLabelAr => switch (range) {
    AnalyticsRange.today => 'أمس',
    AnalyticsRange.yesterday => 'أول أمس',
    AnalyticsRange.thisWeek => 'الأسبوع الماضي',
    AnalyticsRange.lastWeek => 'الأسبوع اللي قبله',
    AnalyticsRange.thisMonth => 'الشهر الماضي',
    AnalyticsRange.lastMonth => 'الشهر اللي قبله',
  };
}

DateTime _shiftDays(DateTime when, int days) =>
    DateTime(when.year, when.month, when.day + days);

/// الفترة اللي بتتقارن بيها [range]، بنفس الطول ومباشرة قبلها.
DateRange previousRangeOf(AnalyticsRange range, DateTime now) {
  switch (range) {
    case AnalyticsRange.today:
      return resolveAnalyticsRange(AnalyticsRange.yesterday, now);
    case AnalyticsRange.yesterday:
      final DateTime today = insightDayStart(now);
      return DateRange(_shiftDays(today, -2), _shiftDays(today, -1));
    case AnalyticsRange.thisWeek:
      return resolveAnalyticsRange(AnalyticsRange.lastWeek, now);
    case AnalyticsRange.lastWeek:
      final DateRange lastWeek = resolveAnalyticsRange(
        AnalyticsRange.lastWeek,
        now,
      );
      return DateRange(_shiftDays(lastWeek.start, -7), lastWeek.start);
    case AnalyticsRange.thisMonth:
      return resolveAnalyticsRange(AnalyticsRange.lastMonth, now);
    case AnalyticsRange.lastMonth:
      final DateRange lastMonth = resolveAnalyticsRange(
        AnalyticsRange.lastMonth,
        now,
      );
      return DateRange(
        DateTime(lastMonth.start.year, lastMonth.start.month - 1, 1),
        lastMonth.start,
      );
  }
}

/// بيبني التقرير: إجماليات الفترة، وإجماليات اللي قبلها، وتفصيل بالفئة
/// وبالتاجر، وكل صف معاه مقارنته.
InsightPeriodReport buildPeriodReport(
  InsightSnapshot snapshot,
  AnalyticsRange range,
) {
  final DateRange current = resolveAnalyticsRange(range, snapshot.now);
  final DateRange previous = previousRangeOf(range, snapshot.now);

  final PeriodTotals totals = periodTotals(snapshot.transactions, current);
  final PeriodTotals previousTotals = periodTotals(
    snapshot.transactions,
    previous,
  );
  final int currentCount = countInRange(snapshot.transactions, current);
  final int previousCount = countInRange(snapshot.transactions, previous);

  final List<Map<String, dynamic>> currentRows = insightSpendingRows(
    snapshot,
    current,
  );
  final List<Map<String, dynamic>> previousRows = insightSpendingRows(
    snapshot,
    previous,
  );

  // الفئة: المعرّف الأساسي للتصنيف، عشان «food» و«أكل» ما يبقوش صفين.
  final Map<String, double> categoryNow = <String, double>{};
  final Map<String, double> categoryBefore = <String, double>{};
  final Map<String, int> categoryCountNow = <String, int>{};
  final Map<String, int> categoryCountBefore = <String, int>{};
  for (final Map<String, dynamic> row in currentRows) {
    final String id = categoryFor(row['category']?.toString()).id;
    categoryNow[id] = (categoryNow[id] ?? 0) + insightAmount(row);
    categoryCountNow[id] = (categoryCountNow[id] ?? 0) + 1;
  }
  for (final Map<String, dynamic> row in previousRows) {
    final String id = categoryFor(row['category']?.toString()).id;
    categoryBefore[id] = (categoryBefore[id] ?? 0) + insightAmount(row);
    categoryCountBefore[id] = (categoryCountBefore[id] ?? 0) + 1;
  }

  // التاجر: الاسم الموحّد، والصف اللي مالهوش اسم بيتجمع في «بدون اسم».
  final Map<String, double> merchantNow = <String, double>{};
  final Map<String, double> merchantBefore = <String, double>{};
  final Map<String, int> merchantCountNow = <String, int>{};
  final Map<String, int> merchantCountBefore = <String, int>{};
  for (final Map<String, dynamic> row in currentRows) {
    final String key = _merchantLabel(row);
    merchantNow[key] = (merchantNow[key] ?? 0) + insightAmount(row);
    merchantCountNow[key] = (merchantCountNow[key] ?? 0) + 1;
  }
  for (final Map<String, dynamic> row in previousRows) {
    final String key = _merchantLabel(row);
    merchantBefore[key] = (merchantBefore[key] ?? 0) + insightAmount(row);
    merchantCountBefore[key] = (merchantCountBefore[key] ?? 0) + 1;
  }

  final List<InsightPeriodRow> byCategory = <InsightPeriodRow>[
    for (final String id in <String>{
      ...categoryNow.keys,
      ...categoryBefore.keys,
    })
      InsightPeriodRow(
        key: id,
        label: categoryFor(id).label,
        amount: categoryNow[id] ?? 0,
        previousAmount: categoryBefore[id] ?? 0,
        count: categoryCountNow[id] ?? 0,
        previousCount: categoryCountBefore[id] ?? 0,
        icon: categoryFor(id).icon,
        color: categoryFor(id).color,
      ),
  ]..sort(_byAmountThenPrevious);

  final List<InsightPeriodRow> byMerchant = <InsightPeriodRow>[
    for (final String key in <String>{
      ...merchantNow.keys,
      ...merchantBefore.keys,
    })
      InsightPeriodRow(
        key: key,
        label: key,
        amount: merchantNow[key] ?? 0,
        previousAmount: merchantBefore[key] ?? 0,
        count: merchantCountNow[key] ?? 0,
        previousCount: merchantCountBefore[key] ?? 0,
      ),
  ]..sort(_byAmountThenPrevious);

  final bool empty =
      totals.hasNoData &&
      previousTotals.hasNoData &&
      currentRows.isEmpty &&
      previousRows.isEmpty;

  return InsightPeriodReport(
    range: range,
    current: current,
    previous: previous,
    totals: totals,
    previousTotals: previousTotals,
    currentCount: currentCount,
    previousCount: previousCount,
    byCategory: byCategory,
    byMerchant: byMerchant,
    reasonAr: empty
        ? 'مفيش حركات في الفترة دي ولا في اللي قبلها، فمفيش حاجة نقارنها. '
              'اختار فترة تانية أو استورد رسايل أقدم.'
        : null,
  );
}

String _merchantLabel(Map<String, dynamic> row) {
  final String key = merchantKey((row['title'] ?? '').toString());
  return key.isEmpty ? 'بدون اسم' : key;
}

int _byAmountThenPrevious(InsightPeriodRow a, InsightPeriodRow b) {
  final int byNow = b.amount.compareTo(a.amount);
  if (byNow != 0) return byNow;
  final int byBefore = b.previousAmount.compareTo(a.previousAmount);
  if (byBefore != 0) return byBefore;
  return a.label.compareTo(b.label);
}
