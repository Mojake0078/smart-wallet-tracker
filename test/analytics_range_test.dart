// حدود الفترات في التحليلات: السبت بداية الأسبوع، ونص الليل حد اليوم،
// والشهر بيتقلب على السنة. القيم هنا ثابتة (مش DateTime.now()) لأن الفرق بين
// «أمس» و«اليوم» ساعة واحدة، والاختبار اللي بيمشي على ساعة الماكينة بيعدّي
// طول اليوم وبيفشل أول ما حد يفتحه بعد نص الليل.
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/analytics_range.dart';
import 'package:smart_bank_tracker_egypt/spending.dart';

Map<String, dynamic> tx(
  String type,
  double amount,
  DateTime when, {
  String title = '',
  String rawSms = '',
  String category = 'other',
}) =>
    <String, dynamic>{
      'type': type,
      'amount': amount,
      'title': title,
      'raw_sms': rawSms,
      'category': category,
      'received_at': when.toIso8601String(),
      'created_at': when.toIso8601String(),
    };

void main() {
  // الاتنين 14 ديسمبر 2026 (الاثنين) الساعة 6:30 مساءً.
  final DateTime monday = DateTime(2026, 12, 14, 18, 30);

  group('بداية الأسبوع', () {
    test('السبت، مش الأحد', () {
      expect(kWeekStartsOn, DateTime.saturday);
      final DateRange week =
          resolveAnalyticsRange(AnalyticsRange.thisWeek, monday);
      // السبت 12 ديسمبر، والجمعة 18 آخر يوم، فالنهاية نص ليل السبت 19.
      expect(week.start, DateTime(2026, 12, 12));
      expect(week.endExclusive, DateTime(2026, 12, 19));
    });

    test('السبت نفسه بداية أسبوعه، والجمعة آخر يوم', () {
      final DateTime saturday = DateTime(2026, 12, 12, 9);
      expect(resolveAnalyticsRange(AnalyticsRange.thisWeek, saturday).start,
          DateTime(2026, 12, 12));
      final DateTime friday = DateTime(2026, 12, 18, 23, 59);
      expect(resolveAnalyticsRange(AnalyticsRange.thisWeek, friday).start,
          DateTime(2026, 12, 12));
      expect(resolveAnalyticsRange(AnalyticsRange.thisWeek, friday).endExclusive,
          DateTime(2026, 12, 19));
      // الجمعة دي نفسها آخر يوم في أسبوعها، مش أول يوم في اللي بعده.
      expect(resolveAnalyticsRange(AnalyticsRange.lastWeek, friday).start,
          DateTime(2026, 12, 5));
    });

    test('الأسبوع اللي فات بينتهي بالظبط عند بداية ده', () {
      final DateRange thisWeek =
          resolveAnalyticsRange(AnalyticsRange.thisWeek, monday);
      final DateRange lastWeek =
          resolveAnalyticsRange(AnalyticsRange.lastWeek, monday);
      expect(lastWeek.endExclusive, thisWeek.start);
      expect(lastWeek.start, DateTime(2026, 12, 5));
    });
  });

  group('اليوم وأمس', () {
    test('اليوم من نص الليل لنص الليل', () {
      final DateRange today =
          resolveAnalyticsRange(AnalyticsRange.today, monday);
      expect(today.start, DateTime(2026, 12, 14));
      expect(today.endExclusive, DateTime(2026, 12, 15));
    });

    test('أمس ينتهي بالظبط عند بداية اليوم', () {
      final DateRange yesterday =
          resolveAnalyticsRange(AnalyticsRange.yesterday, monday);
      expect(yesterday.start, DateTime(2026, 12, 13));
      expect(yesterday.endExclusive, DateTime(2026, 12, 14));
    });

    test('حركة 23:59:59 في يومها، وحركة نص الليل في اليوم الجديد', () {
      final DateRange today =
          resolveAnalyticsRange(AnalyticsRange.today, monday);
      expect(today.contains(DateTime(2026, 12, 14, 0, 0)), isTrue);
      expect(today.contains(DateTime(2026, 12, 14, 23, 59, 59)), isTrue);
      expect(today.contains(DateTime(2026, 12, 13, 23, 59, 59)), isFalse);
      expect(today.contains(DateTime(2026, 12, 15, 0, 0)), isFalse);
    });
  });

  group('الشهور', () {
    test('هذا الشهر والشهر اللي فاته', () {
      final DateRange thisMonth =
          resolveAnalyticsRange(AnalyticsRange.thisMonth, monday);
      final DateRange lastMonth =
          resolveAnalyticsRange(AnalyticsRange.lastMonth, monday);
      expect(thisMonth.start, DateTime(2026, 12, 1));
      expect(thisMonth.endExclusive, DateTime(2027, 1, 1));
      expect(lastMonth.start, DateTime(2026, 11, 1));
      expect(lastMonth.endExclusive, DateTime(2026, 12, 1));
    });

    test('يناير: الشهر اللي فاته ديسمبر من السنة اللي قبلها', () {
      final DateTime newYear = DateTime(2027, 1, 1, 9);
      final DateRange lastMonth =
          resolveAnalyticsRange(AnalyticsRange.lastMonth, newYear);
      expect(lastMonth.start, DateTime(2026, 12, 1));
      expect(lastMonth.endExclusive, DateTime(2027, 1, 1));
      expect(resolveAnalyticsRange(AnalyticsRange.thisMonth, newYear).start,
          DateTime(2027, 1, 1));
      // السبت 26 ديسمبر 2026، والأسبوع بينتهي 2 يناير 2027.
      expect(resolveAnalyticsRange(AnalyticsRange.thisWeek, newYear).start,
          DateTime(2026, 12, 26));
      expect(
          resolveAnalyticsRange(AnalyticsRange.thisWeek, newYear).endExclusive,
          DateTime(2027, 1, 2));
    });

    test('يوم فيه تغيير ساعة يفضل يوم كامل', () {
      // مصر بترجّع التوقيت الصيفي آخر جمعة في أبريل. اليوم ده 23 ساعة،
      // والفترة لازم تفضل من نص ليل لنص ليل، مش 24 ساعة بالظبط.
      final DateTime dstDay = DateTime(2026, 4, 24, 12);
      final DateRange today =
          resolveAnalyticsRange(AnalyticsRange.today, dstDay);
      expect(today.start, DateTime(2026, 4, 24));
      expect(today.endExclusive, DateTime(2026, 4, 25));
      expect(today.contains(DateTime(2026, 4, 24, 0, 30)), isTrue);
      expect(today.contains(DateTime(2026, 4, 25, 0, 30)), isFalse);
    });
  });

  group('أرقام الفترة', () {
    test('الاسترداد مش دخل، والتحويل بين الحسابات مش مصروف', () {
      final List<Map<String, dynamic>> rows = <Map<String, dynamic>>[
        tx('debit', 1000, DateTime(2026, 12, 14, 10)),
        tx('credit', 5000, DateTime(2026, 12, 14, 11), title: 'راتب'),
        tx('credit', 200, DateTime(2026, 12, 14, 12),
            title: 'استرداد من كارفور'),
        tx('transfer', 700, DateTime(2026, 12, 14, 13)),
        tx('debit', 150, DateTime(2026, 12, 13, 10)),
      ];
      final PeriodTotals today = periodTotals(
          rows, resolveAnalyticsRange(AnalyticsRange.today, monday));
      expect(today.income, 5000);
      expect(today.expenseGross, 1000);
      expect(today.refund, 200);
      expect(today.net, 4200);
      expect(today.hasNoData, isFalse);
      // التحويل بين الحسابات موجود كحركة، بس مش في أي رقم.
      expect(countInRange(rows, resolveAnalyticsRange(AnalyticsRange.today, monday)),
          4);
    });

    test('الشهر بيتحسب بنفس دوال الفترة: مفيش نسختين من القواعد', () {
      final List<Map<String, dynamic>> rows = <Map<String, dynamic>>[
        tx('debit', 1000, DateTime(2026, 12, 14, 10)),
        tx('credit', 5000, DateTime(2026, 12, 2, 11), title: 'راتب'),
        tx('credit', 200, DateTime(2026, 12, 3, 12), title: 'كاش باك'),
        tx('transfer', 700, DateTime(2026, 12, 4, 13)),
        tx('debit', 900, DateTime(2026, 11, 20, 10)),
      ];
      final PeriodTotals month = periodTotals(rows,
          resolveAnalyticsRange(AnalyticsRange.thisMonth, monday));
      expect(month.income, monthIncome(rows, now: monday));
      expect(month.expenseGross, monthSpending(rows, now: monday));
      expect(month.refund, monthRefund(rows, now: monday));
      expect(month.net, monthNet(rows, now: monday));
      expect(month.income, 5000);
      expect(month.expenseGross, 1000);
      expect(month.refund, 200);
    });

    test('فترة فاضية وفترة كلها تحويلات: الاتنين صفر، والفرق في عدد الحركات',
        () {
      final DateRange yesterday =
          resolveAnalyticsRange(AnalyticsRange.yesterday, monday);
      expect(periodTotals(<Map<String, dynamic>>[], yesterday).hasNoData, isTrue);
      expect(countInRange(<Map<String, dynamic>>[], yesterday), 0);

      final List<Map<String, dynamic>> neutralOnly = <Map<String, dynamic>>[
        tx('transfer', 700, DateTime(2026, 12, 13, 13)),
      ];
      final PeriodTotals totals = periodTotals(neutralOnly, yesterday);
      expect(totals.hasNoData, isTrue);
      expect(totals.net, 0);
      expect(countInRange(neutralOnly, yesterday), 1);
    });

    test('مصروف الفترة بالتصنيف', () {
      final List<Map<String, dynamic>> rows = <Map<String, dynamic>>[
        tx('debit', 100, DateTime(2026, 12, 14, 10), category: 'food'),
        tx('debit', 250, DateTime(2026, 12, 14, 11), category: 'food'),
        tx('debit', 400, DateTime(2026, 12, 14, 12), category: 'bills'),
        tx('debit', 900, DateTime(2026, 11, 20, 10), category: 'food'),
      ];
      final Map<String, double> spend = spendingByCategoryIn(
          rows, resolveAnalyticsRange(AnalyticsRange.today, monday));
      expect(spend['food'], 350);
      expect(spend['bills'], 400);
      expect(
          spendingTransactionsIn(
                  rows, resolveAnalyticsRange(AnalyticsRange.today, monday))
              .length,
          3);
    });
  });

  group('الأرقام المعروضة بتجمع لبعضها', () {
    test('كسر نص جنيه في المصروف مايكسرش جمع الكارت', () {
      // ده بالظبط اللي كان بيظهر: 3,000 − 1,605 + 200 = 1,595، والصافي
      // المكتوب كان 1,596.
      final PeriodTotals totals = periodTotals(<Map<String, dynamic>>[
        tx('credit', 3000, DateTime(2026, 12, 14, 9), title: 'راتب'),
        tx('debit', 1604.50, DateTime(2026, 12, 14, 10)),
        tx('credit', 200, DateTime(2026, 12, 14, 12), title: 'استرداد'),
      ], resolveAnalyticsRange(AnalyticsRange.today, monday));
      final RoundedTotals shown = roundedTotals(totals);
      expect(shown.net, 1596);
      expect(shown.income, 3000);
      expect(shown.expense, 1604);
      expect(shown.refund, 200);
      expect(shown.addsUp, isTrue);
      expect(shown.income - shown.expense + shown.refund, shown.net);
    });

    test('أي كسور: المعروض بيجمع لبعضه، وكل رقم قريب من حقيقته', () {
      final List<double> amounts = <double>[
        1240.50, 64.25, 300.75, 0.40, 0.60, 999.50, 1.49, 88.88, 400.10,
      ];
      for (final double expense in amounts) {
        for (final double refund in <double>[0, 0.40, 0.50, 200.30]) {
          final PeriodTotals totals = periodTotals(<Map<String, dynamic>>[
            tx('credit', 3000, DateTime(2026, 12, 14, 9), title: 'راتب'),
            tx('debit', expense, DateTime(2026, 12, 14, 10)),
            if (refund > 0)
              tx('credit', refund, DateTime(2026, 12, 14, 12),
                  title: 'كاش باك'),
          ], resolveAnalyticsRange(AnalyticsRange.today, monday));
          final RoundedTotals shown = roundedTotals(totals);
          expect(shown.addsUp, isTrue,
              reason: 'مصروف $expense واسترداد $refund');
          expect((shown.income - totals.income).abs() <= 1, isTrue);
          expect((shown.expense - totals.expenseGross).abs() <= 1, isTrue);
          expect((shown.refund - totals.refund).abs() <= 1, isTrue);
          expect(shown.net, totals.net.round());
          expect(shown.refund >= 0, isTrue);
        }
      }
    });

    test('فترة فاضية: كله صفر ومعروض بيجمع', () {
      final RoundedTotals shown = roundedTotals(const PeriodTotals.empty());
      expect(shown.income, 0);
      expect(shown.expense, 0);
      expect(shown.refund, 0);
      expect(shown.net, 0);
      expect(shown.addsUp, isTrue);
    });
  });

  group('الأسماء والاختيار', () {
    test('أسماء الفترات زي ما بتظهر للمستخدم', () {
      expect(AnalyticsRange.today.labelAr, 'اليوم');
      expect(AnalyticsRange.yesterday.labelAr, 'أمس');
      expect(AnalyticsRange.thisWeek.labelAr, 'هذا الأسبوع');
      expect(AnalyticsRange.lastWeek.labelAr, 'الأسبوع الماضي');
      expect(AnalyticsRange.thisMonth.labelAr, 'هذا الشهر');
      expect(AnalyticsRange.lastMonth.labelAr, 'الشهر الماضي');
      // ست فترات، وبالترتيب اللي في القايمة.
      expect(AnalyticsRange.values.length, 6);
      expect(AnalyticsRange.values.first, AnalyticsRange.today);
      expect(AnalyticsRange.values.last, AnalyticsRange.lastMonth);
    });

    test('الفترات الشهرية بس هي اللي بتشغّل مقارنة الشهور', () {
      expect(AnalyticsRange.thisMonth.isWholeMonth, isTrue);
      expect(AnalyticsRange.lastMonth.isWholeMonth, isTrue);
      for (final AnalyticsRange r in <AnalyticsRange>[
        AnalyticsRange.today,
        AnalyticsRange.yesterday,
        AnalyticsRange.thisWeek,
        AnalyticsRange.lastWeek,
      ]) {
        expect(r.isWholeMonth, isFalse, reason: '${r.name} مش شهر كامل');
      }
    });
  });
}
