// الترتيب التنازلي للمصاريف: تصنيفات أو تجار، بقيمة ونسبة وشريط، ومجموع في
// الآخر، وبعده أكبر تلات معاملات في الشهر. ده العنصر الأساسي في صفحة
// التحليلات؛ الحلقة بقت عنصر صغير تحته.
import 'package:flutter/material.dart';

import 'app_colors.dart';
import 'categories.dart';
import 'design_tokens.dart';
import 'merchant_alias.dart';
import 'money_format.dart';
import 'spending.dart';

enum BreakdownMode { categories, merchants }

class AnalyticsBreakdown extends StatefulWidget {
  const AnalyticsBreakdown({super.key, required this.transactions});

  final List<Map<String, dynamic>> transactions;

  @override
  State<AnalyticsBreakdown> createState() => _AnalyticsBreakdownState();
}

class _BreakdownRow {
  const _BreakdownRow({
    required this.label,
    required this.amount,
    required this.share,
    this.icon,
    this.color,
  });

  final String label;
  final double amount;
  final double share;
  final IconData? icon;
  final Color? color;
}

class _AnalyticsBreakdownState extends State<AnalyticsBreakdown> {
  BreakdownMode _mode = BreakdownMode.categories;

  // القايمة اللي بتوصل هنا متفلترة أصلاً على الفترة المختارة
  // (spendingTransactionsIn في main)، فمفيش فلترة تانية على الشهر الحالي:
  // كانت بتخلي التفصيل يعرض الشهر الحالي مهما اخترت أمس أو الشهر اللي فات،
  // والهيدر فوقه بيقول رقم الفترة. اللي باقي هنا إن التحويل مش مصروف.
  List<Map<String, dynamic>> get _expenses =>
      spendingRows(widget.transactions);

  List<_BreakdownRow> _rows() {
    final Map<String, double> sums = <String, double>{};
    final Map<String, AppCategory> cats = <String, AppCategory>{};
    for (final Map<String, dynamic> tx in _expenses) {
      final double amount = (tx['amount'] as num).toDouble();
      if (_mode == BreakdownMode.categories) {
        final AppCategory c = categoryFor(tx['category']?.toString());
        sums[c.nameAr] = (sums[c.nameAr] ?? 0) + amount;
        cats[c.nameAr] = c;
      } else {
        final String key = merchantKey((tx['title'] ?? '').toString());
        final String name = key.isEmpty ? 'بدون اسم' : key;
        sums[name] = (sums[name] ?? 0) + amount;
      }
    }
    final double total = sums.values.fold(0.0, (double s, double v) => s + v);
    final List<_BreakdownRow> rows =
        sums.entries
            .map(
              (MapEntry<String, double> e) => _BreakdownRow(
                label: e.key,
                amount: e.value,
                share: total <= 0 ? 0 : e.value / total,
                icon: cats[e.key]?.icon,
                color: cats[e.key]?.color,
              ),
            )
            .toList()
          ..sort(
            (_BreakdownRow a, _BreakdownRow b) => b.amount.compareTo(a.amount),
          );
    return rows;
  }

  List<Map<String, dynamic>> _topTransactions() {
    final List<Map<String, dynamic>> sorted =
        List<Map<String, dynamic>>.from(_expenses)..sort(
          (Map<String, dynamic> a, Map<String, dynamic> b) =>
              (b['amount'] as num).compareTo(a['amount'] as num),
        );
    return sorted.take(3).toList();
  }

  String _dateOf(Map<String, dynamic> tx) {
    final DateTime? when = DateTime.tryParse(
      (tx['received_at'] ?? tx['created_at'] ?? '').toString(),
    );
    if (when == null) return '';
    String two(int v) => v.toString().padLeft(2, '0');
    return '${two(when.day)}/${two(when.month)}';
  }

  Widget _modeSwitch(BuildContext context) {
    Widget segment(BreakdownMode mode, String label) {
      final bool selected = _mode == mode;
      return Expanded(
        child: GestureDetector(
          key: Key('breakdown-mode-${mode.name}'),
          behavior: HitTestBehavior.opaque,
          onTap: () => setState(() => _mode = mode),
          child: Container(
            height: 48,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: selected
                  ? Theme.of(context).colorScheme.primary
                  : Colors.transparent,
              borderRadius: BorderRadius.circular(999),
            ),
            child: Text(
              label,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: selected
                    ? Theme.of(context).colorScheme.onPrimary
                    : AppColors.secondaryText(context),
              ),
            ),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: Theme.of(context).scaffoldBackgroundColor,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        children: <Widget>[
          segment(BreakdownMode.categories, 'التصنيفات'),
          segment(BreakdownMode.merchants, 'التجار'),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final List<_BreakdownRow> rows = _rows();
    // المعروض في كل صف والنسبة والإجمالي كلهم من تقريب واحد: الصفوف بتجمع
    // للإجمالي اللي تحتها، والإجمالي هو نفسه رقم المصروف في هيدر الفترة فوق.
    // قبل كده كل رقم كان بيتقرب لوحده، فالهيدر كان يقول 1,604 والصفوف 1,605.
    final List<int> shownAmounts = roundedShares(<double>[
      for (final _BreakdownRow r in rows) r.amount,
    ]);
    final List<int> shownPercents = roundedPercents(<double>[
      for (final _BreakdownRow r in rows) r.amount,
    ]);
    final int total = shownAmounts.fold(0, (int s, int v) => s + v);
    final List<Map<String, dynamic>> top = _topTransactions();

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: Border.all(color: Theme.of(context).colorScheme.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          _modeSwitch(context),
          const SizedBox(height: 14),
          if (rows.isEmpty)
            Text(
              'مفيش مصاريف متسجلة بعد، فمفيش ترتيب يتعرض.',
              style: TextStyle(
                fontSize: 12,
                color: AppColors.secondaryText(context),
              ),
            )
          else
            for (final _BreakdownRow row in rows) ...<Widget>[
              Row(
                children: <Widget>[
                  if (row.icon != null) ...<Widget>[
                    Icon(row.icon, size: 16, color: row.color),
                    const SizedBox(width: 8),
                  ],
                  Expanded(
                    child: Text(
                      row.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  MoneyText(
                    formatMoney(
                      shownAmounts[rows.indexOf(row)],
                      decimals: false,
                    ),
                    textDirection: TextDirection.ltr,
                    smallUnit: true,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(width: 8),
                  SizedBox(
                    width: 40,
                    child: Text(
                      '${shownPercents[rows.indexOf(row)]}%',
                      textDirection: TextDirection.ltr,
                      textAlign: TextAlign.end,
                      style: TextStyle(
                        fontSize: 11,
                        color: AppColors.secondaryText(context),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              ClipRRect(
                borderRadius: BorderRadius.circular(999),
                child: LinearProgressIndicator(
                  value: row.share.clamp(0.0, 1.0),
                  minHeight: 6,
                  backgroundColor: AppColors.secondaryText(context)
                      .withOpacity(0.15),
                  valueColor: AlwaysStoppedAnimation<Color>(
                    row.color ?? DesignTokens.of(context).chartIncome,
                  ),
                ),
              ),
              const SizedBox(height: 12),
            ],
          const Divider(height: 1),
          const SizedBox(height: 12),
          Row(
            children: <Widget>[
              Text(
                'الإجمالي',
                style: TextStyle(
                  fontSize: 12,
                  color: AppColors.secondaryText(context),
                ),
              ),
              const Spacer(),
              MoneyText(
                formatMoney(total, decimals: false),
                textDirection: TextDirection.ltr,
                smallUnit: true,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
          if (top.isNotEmpty) ...<Widget>[
            const SizedBox(height: 18),
            const Text(
              'أكبر 3 معاملات',
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 8),
            for (final Map<String, dynamic> tx in top)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Row(
                  children: <Widget>[
                    Expanded(
                      child: Text(
                        (tx['title'] ?? '').toString(),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 12.5),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      _dateOf(tx),
                      textDirection: TextDirection.ltr,
                      style: TextStyle(
                        fontSize: 11,
                        color: AppColors.secondaryText(context),
                      ),
                    ),
                    const SizedBox(width: 10),
                    MoneyText(
                      formatMoney(tx['amount'] as num, withCurrency: false),
                      textDirection: TextDirection.ltr,
                      smallUnit: true,
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ],
      ),
    );
  }
}
