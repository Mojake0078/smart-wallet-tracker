import 'package:flutter/material.dart';

import 'analytics_range.dart';
import 'app_colors.dart';
import 'money_format.dart';
import 'month_compare.dart' show kArabicMonths;
import 'spending.dart';

/// شريط الفترة في أول صفحة التحليلات، والقايمة اللي بيفتحها.
///
/// الشريط بيقول الفترة الحالية بس؛ الأرقام في الهيدر تحته. والقايمة بتعرض
/// الست فترات، وكل واحدة جنبها صافيها هي، عشان المستخدم يشوف الفرق قبل ما
/// يختار بدل ما يختار ويقارن بعينه. الرقم بيتحسب وقت فتح القايمة، مش مع كل
/// إعادة بناء للصفحة.
class PeriodSelector extends StatelessWidget {
  const PeriodSelector({
    super.key,
    required this.range,
    required this.transactions,
    required this.now,
    required this.onChanged,
  });

  final AnalyticsRange range;
  final List<Map<String, dynamic>> transactions;
  final DateTime now;
  final ValueChanged<AnalyticsRange> onChanged;

  @override
  Widget build(BuildContext context) {
    final Color muted = AppColors.secondaryText(context);
    return Material(
      color: Theme.of(context).colorScheme.surfaceContainerLow,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        key: const Key('analytics-period-bar'),
        borderRadius: BorderRadius.circular(20),
        onTap: () => _open(context),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
          child: Row(
            children: <Widget>[
              Icon(Icons.calendar_month_outlined, size: 18, color: muted),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      'الفترة',
                      style: TextStyle(fontSize: 11, color: muted),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      range.labelAr,
                      key: const Key('analytics-period-label'),
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(Icons.keyboard_arrow_down_rounded, size: 22, color: muted),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _open(BuildContext context) async {
    final AnalyticsRange? picked = await showModalBottomSheet<AnalyticsRange>(
      context: context,
      // القايمة ست صفوف بقى، وحد الارتفاع الافتراضي (9/16 من الشاشة) بيقطع
      // آخر صف على الموبايلات القصيرة. من غير السطر ده «الشهر الماضي» بيبقى
      // تحت الحد وبره متناول الإيد.
      isScrollControlled: true,
      backgroundColor: Theme.of(context).colorScheme.surfaceContainerLow,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (BuildContext sheetContext) => Directionality(
        textDirection: TextDirection.rtl,
        child: SafeArea(
          child: ListView(
            key: const Key('analytics-period-sheet'),
            shrinkWrap: true,
            children: <Widget>[
              const Padding(
                padding: EdgeInsets.fromLTRB(20, 20, 20, 4),
                child: Text(
                  'الفترة',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
                child: Text(
                  'الرقم جنب كل فترة هو صافيها: الدخل ناقص المصروف زائد الاسترداد.',
                  style: TextStyle(
                    fontSize: 11,
                    color: AppColors.secondaryText(context),
                  ),
                ),
              ),
              for (final AnalyticsRange r in AnalyticsRange.values)
                _row(sheetContext, r),
              const SizedBox(height: 8),
            ],
          ),
        ),
      ),
    );
    if (picked != null && picked != range) onChanged(picked);
  }

  Widget _row(BuildContext sheetContext, AnalyticsRange r) {
    final DateRange span = resolveAnalyticsRange(r, now);
    final PeriodTotals totals = periodTotals(transactions, span);
    final bool selected = r == range;
    final Color muted = AppColors.secondaryText(sheetContext);
    final Color amountColor = totals.hasNoData
        ? muted
        : (totals.net < 0
              ? AppColors.debit(sheetContext)
              : AppColors.credit(sheetContext));
    return ListTile(
      key: Key('analytics-period-${r.name}'),
      selected: selected,
      // صفوف مضغوطة عشان الستة يبانوا مع بعض من غير سكرول.
      visualDensity: VisualDensity.compact,
      selectedTileColor: const Color(0x1410B981),
      leading: Icon(
        selected ? Icons.check_circle : Icons.circle_outlined,
        size: 20,
        color: selected ? const Color(0xFF10B981) : muted,
      ),
      title: Text(
        r.labelAr,
        style: TextStyle(
          fontWeight: selected ? FontWeight.bold : FontWeight.normal,
        ),
      ),
      subtitle: Text(
        // التاريخ جنب كل فترة مش زينة: هو اللي بيوضّح إن الأسبوع عندنا
        // بيبدأ السبت، بدل ما المستخدم يخمّن.
        totals.hasNoData
            ? '${formatRangeSpan(r, span)} · مفيش حركات'
            : formatRangeSpan(r, span),
        style: TextStyle(fontSize: 11, color: muted),
      ),
      trailing: MoneyText(
        _amountText(totals),
        textDirection: TextDirection.ltr,
        style: TextStyle(
          color: amountColor,
          fontWeight: FontWeight.bold,
          fontSize: 14,
        ),
      ),
      onTap: () => Navigator.pop(sheetContext, r),
    );
  }

  /// الصفر بيتكتب «0» من غير إشارة: «+0» شكله رقم اتحسب، وده بالظبط اللي
  /// مش عايزين نوهّمه بيه.
  static String _amountText(PeriodTotals totals) {
    if (totals.net == 0) return formatMoney(0, decimals: false);
    final String sign = totals.net < 0 ? '-' : '+';
    return '$sign${formatMoney(totals.net.abs(), decimals: false)}';
  }
}

/// تاريخ الفترة بالعربي: يوم واحد، أو أسبوع بحدود، أو شهر باسمه.
String formatRangeSpan(AnalyticsRange range, DateRange span) {
  String day(DateTime d) => '${d.day} ${kArabicMonths[d.month - 1]}';
  switch (range) {
    case AnalyticsRange.today:
    case AnalyticsRange.yesterday:
      return day(span.start);
    case AnalyticsRange.thisWeek:
    case AnalyticsRange.lastWeek:
      // آخر يوم في الفترة هو النهاية ناقص يوم، لأن النهاية نص ليل.
      final DateTime last = DateTime(
        span.endExclusive.year,
        span.endExclusive.month,
        span.endExclusive.day - 1,
      );
      return '${day(span.start)} – ${day(last)}';
    case AnalyticsRange.thisMonth:
    case AnalyticsRange.lastMonth:
      return '${kArabicMonths[span.start.month - 1]} ${span.start.year}';
  }
}
