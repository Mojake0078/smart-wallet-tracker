/// الفترة اللي التقرير والتصدير بيتكلموا عنها.
///
/// التطبيق كان بيشتغل بالشهر (التحليلات والتقرير الشهري)، وده مقفول على ست
/// فترات جاهزة. التقرير هنا لأي فترة، فالمستخدم بيختار من فترات جاهزة أو
/// يكتب بداية ونهاية بنفسه.
///
/// الحدود زي `DateRange` في `analytics_range.dart`: البداية داخلة والنهاية
/// خارجة `[start, endExclusive)`. والحساب بـ`DateTime(y, m, d + n)` مش بطرح
/// مدة، عشان تغيير التوقيت الصيفي في مصر ما يزحلقش اليوم.
library;

import 'package:flutter/foundation.dart' show immutable;

import '../../month_compare.dart' show kArabicMonths;

/// «3 ديسمبر 2026».
String oraDateAr(DateTime date) =>
    '${date.day} ${kArabicMonths[date.month - 1]} ${date.year}';

/// فترة محسوبة: البداية داخلة والنهاية خارجة.
@immutable
class OraPeriod {
  const OraPeriod(this.start, this.endExclusive);

  /// الفترة اللي بتغطي اليوم اللي فيه [day] كله.
  factory OraPeriod.day(DateTime day) => OraPeriod(
    DateTime(day.year, day.month, day.day),
    DateTime(day.year, day.month, day.day + 1),
  );

  /// من أول [start] لآخر [end]، والاتنين داخلين.
  factory OraPeriod.between(DateTime start, DateTime end) => OraPeriod(
    DateTime(start.year, start.month, start.day),
    DateTime(end.year, end.month, end.day + 1),
  );

  final DateTime start;
  final DateTime endExclusive;

  bool contains(DateTime when) =>
      !when.isBefore(start) && when.isBefore(endExclusive);

  /// آخر يوم في الفترة، للعرض بس.
  DateTime get lastDay =>
      DateTime(endExclusive.year, endExclusive.month, endExclusive.day - 1);

  /// عدد الأيام اللي الفترة بتغطيها.
  int get dayCount {
    final DateTime a = DateTime.utc(start.year, start.month, start.day);
    final DateTime b = DateTime.utc(
      endExclusive.year,
      endExclusive.month,
      endExclusive.day,
    );
    return b.difference(a).inDays;
  }

  /// «من 1 ديسمبر 2026 إلى 31 ديسمبر 2026».
  String get labelAr => 'من ${oraDateAr(start)} إلى ${oraDateAr(lastDay)}';

  bool sameAs(OraPeriod other) =>
      start == other.start && endExclusive == other.endExclusive;
}

/// الفترات الجاهزة اللي المستخدم بيختار منها قبل ما يكتب فترة بنفسه.
enum OraPeriodPreset {
  thisMonth,
  lastMonth,
  last30Days,
  thisYear,
  lastYear,
  custom,
}

extension OraPeriodPresetInfo on OraPeriodPreset {
  String get labelAr {
    switch (this) {
      case OraPeriodPreset.thisMonth:
        return 'هذا الشهر';
      case OraPeriodPreset.lastMonth:
        return 'الشهر الماضي';
      case OraPeriodPreset.last30Days:
        return 'آخر 30 يوم';
      case OraPeriodPreset.thisYear:
        return 'هذا العام';
      case OraPeriodPreset.lastYear:
        return 'العام الماضي';
      case OraPeriodPreset.custom:
        return 'فترة مخصصة';
    }
  }
}

/// الفترة الفعلية لاختيار جاهز على الساعة [now].
OraPeriod oraPeriodFor(OraPeriodPreset preset, DateTime now) {
  switch (preset) {
    case OraPeriodPreset.thisMonth:
      return OraPeriod(
        DateTime(now.year, now.month, 1),
        DateTime(now.year, now.month + 1, 1),
      );
    case OraPeriodPreset.lastMonth:
      return OraPeriod(
        DateTime(now.year, now.month - 1, 1),
        DateTime(now.year, now.month, 1),
      );
    case OraPeriodPreset.last30Days:
      return OraPeriod(
        DateTime(now.year, now.month, now.day - 29),
        DateTime(now.year, now.month, now.day + 1),
      );
    case OraPeriodPreset.thisYear:
      return OraPeriod(DateTime(now.year, 1, 1), DateTime(now.year + 1, 1, 1));
    case OraPeriodPreset.lastYear:
      return OraPeriod(DateTime(now.year - 1, 1, 1), DateTime(now.year, 1, 1));
    case OraPeriodPreset.custom:
      return oraPeriodFor(OraPeriodPreset.thisMonth, now);
  }
}

/// كل الحركات من أول واحدة لآخر واحدة — لتصدير كل اللي في التطبيق.
///
/// لو مفيش حركات خالص، بيرجع فترة اليوم الحالي: التصدير بيقول «مفيش حركات»
/// بدل ما يكتب ملف فاضي.
OraPeriod oraAllTimePeriod(List<DateTime> stamps, DateTime now) {
  DateTime? first;
  DateTime? last;
  for (final DateTime when in stamps) {
    if (first == null || when.isBefore(first)) first = when;
    if (last == null || when.isAfter(last)) last = when;
  }
  if (first == null || last == null) return OraPeriod.day(now);
  return OraPeriod.between(first, last);
}
