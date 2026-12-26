/// الفترة اللي صفحة التحليلات بتتكلم عنها.
///
/// التطبيق كان شهر واحد بس: الهيدر والحلقة والترتيب كلهم على الشهر الحالي،
/// ومفيش أي تجميع باليوم ولا بالأسبوع في أي مكان. دلوقتي المستخدم بيختار
/// فترة من ستة، والرقم اللي في الهيدر لازم يبقى رقم الفترة اللي هو شايفها،
/// مش رقم الشهر اللي الفترة جواه.
///
/// كل الحساب هنا بتوقيت الجهاز، وبياخد [now] كوسيط بدل ما يقرا الساعة بنفسه:
/// الحدود بين الفترات (نص الليل، أول الأسبوع، أول الشهر) هي اللي بتتختبر،
/// فالساعة لازم تبقى ثابتة في الاختبار.
library;

/// أول يوم في الأسبوع عندنا: السبت.
///
/// الأسبوع في مصر بيبدأ السبت والويكند الجمعة والسبت، وده اللي تقويم الجهاز
/// بيعرضه بالعربي. الرقم ده مش تفصيلة صغيرة: «هذا الأسبوع» معناها السبت..الجمعة،
/// ولو حسبناها من الأحد كان كل رقم في الفترة دي اتغيّر. عشان كده هو ثابت
/// مسمّى هنا، ومش `DateTime.weekday` متفرقة في الشاشة.
const int kWeekStartsOn = DateTime.saturday;

/// الفترات اللي المستخدم بيختار منها، بنفس ترتيب القايمة.
enum AnalyticsRange {
  today,
  yesterday,
  thisWeek,
  lastWeek,
  thisMonth,
  lastMonth,
}

extension AnalyticsRangeInfo on AnalyticsRange {
  /// الاسم اللي بيتعرض في شريط الفترة وفي القايمة.
  String get labelAr {
    switch (this) {
      case AnalyticsRange.today:
        return 'اليوم';
      case AnalyticsRange.yesterday:
        return 'أمس';
      case AnalyticsRange.thisWeek:
        return 'هذا الأسبوع';
      case AnalyticsRange.lastWeek:
        return 'الأسبوع الماضي';
      case AnalyticsRange.thisMonth:
        return 'هذا الشهر';
      case AnalyticsRange.lastMonth:
        return 'الشهر الماضي';
    }
  }

  /// هل الفترة دي شهر كامل؟ مقارنة الشهور في التحليلات بتشتغل بالشهر،
  /// وبتظهر بس لما الفترة المختارة شهر.
  bool get isWholeMonth =>
      this == AnalyticsRange.thisMonth || this == AnalyticsRange.lastMonth;
}

/// فترة محسوبة: البداية داخلة والنهاية خارجة، يعني `[start, endExclusive)`.
///
/// النهاية مش «آخر لحظة في الفترة» عن قصد: يوم كامل = نص الليل بتاع اليوم
/// اللي بعده، فالحركة الساعة 23:59:59 بتقع في يومها، واللي الساعة 00:00
/// بتقع في اليوم الجديد من غير ما نطرح ثانية ولا نقرّب.
class DateRange {
  const DateRange(this.start, this.endExclusive);

  final DateTime start;
  final DateTime endExclusive;

  bool contains(DateTime when) =>
      !when.isBefore(start) && when.isBefore(endExclusive);

  @override
  String toString() => '[$start, $endExclusive)';
}

/// بيحوّل اختيار المستخدم لفترة فعلية على الساعة [now].
///
/// الأيام والشهور بتتحسب بـ `DateTime(y, m, d + n)` مش بطرح Duration، عشان
/// التوقيت الصيفي في مصر: يوم فيه تغيير ساعة مش 24 ساعة بالظبط، وطرح 24 ساعة
/// منه بيرجّع الساعة 23:00 أو 01:00 بدل نص الليل.
DateRange resolveAnalyticsRange(AnalyticsRange range, DateTime now) {
  final DateTime today = DateTime(now.year, now.month, now.day);
  final DateTime tomorrow = DateTime(now.year, now.month, now.day + 1);
  switch (range) {
    case AnalyticsRange.today:
      return DateRange(today, tomorrow);
    case AnalyticsRange.yesterday:
      return DateRange(DateTime(now.year, now.month, now.day - 1), today);
    case AnalyticsRange.thisWeek:
      final DateTime weekStart = _weekStart(today);
      return DateRange(weekStart, _addDays(weekStart, 7));
    case AnalyticsRange.lastWeek:
      final DateTime weekStart = _addDays(_weekStart(today), -7);
      return DateRange(weekStart, _addDays(weekStart, 7));
    case AnalyticsRange.thisMonth:
      return DateRange(
        DateTime(now.year, now.month, 1),
        DateTime(now.year, now.month + 1, 1),
      );
    case AnalyticsRange.lastMonth:
      return DateRange(
        DateTime(now.year, now.month - 1, 1),
        DateTime(now.year, now.month, 1),
      );
  }
}

/// أول يوم في الأسبوع اللي فيه [day]، على أساس [kWeekStartsOn].
DateTime _weekStart(DateTime day) {
  final int back = (day.weekday - kWeekStartsOn + 7) % 7;
  return DateTime(day.year, day.month, day.day - back);
}

DateTime _addDays(DateTime day, int days) =>
    DateTime(day.year, day.month, day.day + days);

/// الساعة اللي شاشة التحليلات بتحسب بيها الفترة.
///
/// في التطبيق دي ساعة الجهاز. الاختبارات بتثبّتها بـ [debugAnalyticsNow]،
/// لأن كل اللقطات والحدود (السبت، أول الشهر) لازم تبقى ثابتة مهما كان اليوم
/// اللي الاختبار بيشتغل فيه.
DateTime analyticsNow() => debugAnalyticsNow ?? DateTime.now();

/// تاريخ مثبّت للاختبارات بس. بيتحط في أول الاختبار ويتصفّر في آخره.
DateTime? debugAnalyticsNow;
