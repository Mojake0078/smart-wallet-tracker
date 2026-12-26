/// شاشة «تحليلات الفترة» — البند 40.
///
/// الفترة بتتختار من نفس الشريط اللي في صفحة التحليلات، والفرق هنا إن كل رقم
/// معاه رقم الفترة اللي قبله: الإجمالي، وكل تصنيف، وكل تاجر. الجملة اللي تحت
/// كل صف هي المقارنة نفسها («أقل بـ120 ج.م من الفترة السابقة») مكتوبة من
/// الصفين، مش محسوبة على الشاشة.
///
/// والتبديل بين «بالتصنيف» و«بالتاجر» مش زينة: التحليل بالفئة لوحده بيخفي
/// التاجر اللي شايل نص المصروف، والتحليل بالتاجر لوحده بيخفي إن الاتنين تحت
/// نفس الفئة.
library;

import 'package:flutter/material.dart';

import '../../analytics_range.dart';
import '../../app_colors.dart';
import '../../app_icons.dart';
import '../../money_format.dart';
import '../../period_selector.dart';
import 'insight_period_report.dart';
import 'insight_snapshot.dart';
import 'insight_ui.dart';

enum InsightBreakdownMode { categories, merchants }

class InsightPeriodScreen extends StatefulWidget {
  const InsightPeriodScreen({
    super.key,
    required this.load,
    this.initialRange = AnalyticsRange.thisMonth,
  });

  final Future<InsightSnapshot> Function() load;
  final AnalyticsRange initialRange;

  @override
  State<InsightPeriodScreen> createState() => _InsightPeriodScreenState();
}

class _InsightPeriodScreenState extends State<InsightPeriodScreen> {
  late final Future<InsightSnapshot> _snapshot = widget.load();
  late AnalyticsRange _range = widget.initialRange;
  InsightBreakdownMode _mode = InsightBreakdownMode.categories;

  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: TextDirection.rtl,
    child: Scaffold(
      appBar: AppBar(title: const Text('تحليلات الفترة')),
      body: FutureBuilder<InsightSnapshot>(
        future: _snapshot,
        builder: (BuildContext context, AsyncSnapshot<InsightSnapshot> async) {
          if (async.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          final InsightSnapshot? snapshot = async.data;
          if (snapshot == null) {
            return const Padding(
              padding: EdgeInsets.all(16),
              child: InsightEmptyState(
                title: 'مقدرناش نقرا بياناتك',
                note: 'جرّب تفتح الشاشة تاني.',
              ),
            );
          }
          return _body(context, snapshot);
        },
      ),
    ),
  );

  Widget _body(BuildContext context, InsightSnapshot snapshot) {
    final InsightPeriodReport report = buildPeriodReport(snapshot, _range);
    final List<InsightPeriodRow> rows = _mode == InsightBreakdownMode.categories
        ? report.byCategory
        : report.byMerchant;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: <Widget>[
        PeriodSelector(
          range: _range,
          transactions: snapshot.transactions,
          now: snapshot.now,
          onChanged: (AnalyticsRange picked) => setState(() => _range = picked),
        ),
        const SizedBox(height: 10),
        if (!report.hasData)
          InsightCard(
            key: const Key('insight-period-empty'),
            child: Text(
              report.reasonAr ?? '',
              style: TextStyle(
                fontSize: 12.5,
                height: 1.6,
                color: AppColors.secondaryText(context),
              ),
            ),
          )
        else ...<Widget>[
          _totalsCard(context, report),
          const InsightSectionTitle('التفصيل'),
          _modeSwitch(context),
          const SizedBox(height: 10),
          if (rows.isEmpty)
            InsightCard(
              child: Text(
                'مفيش مصاريف في الفترة دي. المقارنة بالفترة السابقة موجودة تحت.',
                style: TextStyle(
                  fontSize: 12.5,
                  height: 1.6,
                  color: AppColors.secondaryText(context),
                ),
              ),
            )
          else
            for (int i = 0; i < rows.length; i++)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: _rowCard(
                  context,
                  rows[i],
                  report.totals.expenseGross,
                  i,
                ),
              ),
          const InsightNote(
            'المقارنة بالفترة اللي قبلها بنفس الطول، وبتشمل اللي اختفى كمان: '
            'الصف اللي مكانش في الفترة دي بيبان باللي كان بيه.',
            icon: AppIcons.info,
          ),
        ],
      ],
    );
  }

  Widget _totalsCard(BuildContext context, InsightPeriodReport report) {
    final Color muted = AppColors.secondaryText(context);
    final Color credit = AppColors.credit(context);
    final Color debit = AppColors.debit(context);
    return InsightCard(
      key: const Key('insight-period-totals'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  '${report.range.labelAr} مقابل ${report.previousLabelAr}',
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              InsightChip(text: '${report.currentCount} حركة', color: muted),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: <Widget>[
              _totalColumn(context, 'دخل', report.totals.income, credit),
              _totalColumn(context, 'مصروف', report.totals.expenseGross, debit),
              _totalColumn(
                context,
                'الصافي',
                report.totals.net,
                report.totals.net >= 0 ? credit : debit,
              ),
            ],
          ),
          const SizedBox(height: 10),
          Divider(color: Theme.of(context).dividerColor.withValues(alpha: 0.4)),
          const SizedBox(height: 6),
          Text(
            report.expenseComparisonAr,
            key: const Key('insight-period-expense-comparison'),
            style: const TextStyle(fontSize: 12.5, height: 1.6),
          ),
          const SizedBox(height: 4),
          Text(
            report.incomeComparisonAr,
            style: TextStyle(fontSize: 12, height: 1.6, color: muted),
          ),
        ],
      ),
    );
  }

  Widget _totalColumn(
    BuildContext context,
    String label,
    double amount,
    Color color,
  ) {
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            label,
            style: TextStyle(
              fontSize: 11,
              color: AppColors.secondaryText(context),
            ),
          ),
          const SizedBox(height: 2),
          MoneyText(
            formatMoney(amount, decimals: false),
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
        ],
      ),
    );
  }

  Widget _modeSwitch(BuildContext context) {
    Widget segment(InsightBreakdownMode mode, String label, Key key) {
      final bool selected = _mode == mode;
      return Expanded(
        child: GestureDetector(
          key: key,
          behavior: HitTestBehavior.opaque,
          onTap: () => setState(() => _mode = mode),
          child: Container(
            height: 38,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: selected
                  ? const Color(0xFF10B981)
                  : Theme.of(context).colorScheme.surfaceContainerLow,
              borderRadius: BorderRadius.circular(999),
            ),
            child: Text(
              label,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: selected
                    ? Colors.white
                    : AppColors.secondaryText(context),
              ),
            ),
          ),
        ),
      );
    }

    return Row(
      children: <Widget>[
        segment(
          InsightBreakdownMode.categories,
          'بالتصنيف',
          const Key('insight-period-mode-categories'),
        ),
        const SizedBox(width: 8),
        segment(
          InsightBreakdownMode.merchants,
          'بالتاجر',
          const Key('insight-period-mode-merchants'),
        ),
      ],
    );
  }

  Widget _rowCard(
    BuildContext context,
    InsightPeriodRow row,
    double total,
    int index,
  ) {
    final Color muted = AppColors.secondaryText(context);
    final Color color = row.color ?? AppColors.debit(context);
    final int percent = (row.shareOf(total) * 100).round();
    return InsightCard(
      key: Key('insight-period-row-$index'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              if (row.icon != null) ...<Widget>[
                Icon(row.icon, size: 16, color: color),
                const SizedBox(width: 6),
              ],
              Expanded(
                child: Text(
                  row.label,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              MoneyText(
                formatMoney(row.amount, decimals: false),
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          InsightShareBar(share: row.shareOf(total), color: color),
          const SizedBox(height: 8),
          Row(
            children: <Widget>[
              InsightChip(text: '$percent%', color: muted),
              const SizedBox(width: 6),
              InsightChip(text: '${row.count} عملية', color: muted),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            row.comparisonAr,
            key: Key('insight-period-comparison-$index'),
            style: TextStyle(fontSize: 11.5, height: 1.5, color: muted),
          ),
        ],
      ),
    );
  }
}
