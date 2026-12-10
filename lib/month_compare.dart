import 'package:flutter/material.dart';

/// أسماء الشهور بالعربي، من يناير (0) لديسمبر (11).
const List<String> kArabicMonths = <String>[
  'يناير',
  'فبراير',
  'مارس',
  'أبريل',
  'مايو',
  'يونيو',
  'يوليو',
  'أغسطس',
  'سبتمبر',
  'أكتوبر',
  'نوفمبر',
  'ديسمبر',
];

/// إجمالي مصاريف شهر واحد.
class MonthTotal {
  const MonthTotal(this.month, this.expense);

  /// أول يوم في الشهر.
  final DateTime month;
  final double expense;

  String get label => kArabicMonths[month.month - 1];
}

/// إجمالي المصاريف لكل شهر في آخر [months] شهر، الأقدم الأول والحالي الأخير.
///
/// [transactions] هي نفس قائمة التطبيق: كل عنصر فيه `type` و`amount`
/// و`created_at` (نص ISO 8601). المصاريف هي الحركات من نوع `debit`.
List<MonthTotal> monthlyTotals(
  List<Map<String, dynamic>> transactions, {
  required int months,
  DateTime? now,
}) {
  final today = now ?? DateTime.now();
  final buckets = <DateTime, double>{};
  final order = <DateTime>[];
  for (var i = months - 1; i >= 0; i--) {
    final m = DateTime(today.year, today.month - i);
    buckets[m] = 0;
    order.add(m);
  }
  for (final tx in transactions) {
    if (tx['type'] != 'debit') continue;
    final raw = tx['created_at'];
    if (raw == null) continue;
    final when = DateTime.tryParse(raw.toString());
    if (when == null) continue;
    final key = DateTime(when.year, when.month);
    if (buckets.containsKey(key)) {
      buckets[key] = buckets[key]! + (tx['amount'] as num).toDouble();
    }
  }
  return order.map((m) => MonthTotal(m, buckets[m]!)).toList();
}

/// كارت مقارنة المصاريف بين الشهور.
///
/// يعرض إجمالي الشهر الحالي، وسطر مقارنة بالشهر اللي فاته، واختيار المدى
/// (٣ أو ٤ أو ٦ شهور) مع إجمالي كل شهر جنب بعض والفرق بين أعلى شهر وأقل شهر.
class MonthCompareCard extends StatefulWidget {
  const MonthCompareCard({
    super.key,
    required this.transactions,
    this.now,
  });

  final List<Map<String, dynamic>> transactions;

  /// تاريخ ثابت للاختبارات، وبياخد تاريخ الجهاز في التطبيق.
  final DateTime? now;

  @override
  State<MonthCompareCard> createState() => _MonthCompareCardState();
}

class _MonthCompareCardState extends State<MonthCompareCard> {
  static const Color _green = Color(0xFF10B981);
  static const Color _red = Color(0xFFF87171);
  static const List<int> _ranges = <int>[3, 4, 6];

  int _range = 3;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodySmall?.color?.withOpacity(0.65) ??
        theme.hintColor;
    final totals = monthlyTotals(
      widget.transactions,
      months: _range,
      now: widget.now,
    );
    final current = totals.last;
    final previous = totals.length > 1 ? totals[totals.length - 2] : null;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildHeadline(context, current, previous, muted),
          const SizedBox(height: 14),
          _buildRangePicker(theme, muted),
          const SizedBox(height: 16),
          _buildBars(context, totals, muted),
          const SizedBox(height: 12),
          _buildDifferenceLine(context, totals, muted),
        ],
      ),
    );
  }

  Widget _buildHeadline(
    BuildContext context,
    MonthTotal current,
    MonthTotal? previous,
    Color muted,
  ) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'إجمالي مصاريف ${current.label}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 12, color: muted),
              ),
              const SizedBox(height: 2),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: AlignmentDirectional.centerStart,
                child: Text(
                  '${current.expense.toStringAsFixed(0)} ج.م',
                  textDirection: TextDirection.ltr,
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        Flexible(child: _buildComparisonPill(current, previous)),
      ],
    );
  }

  Widget _buildComparisonPill(MonthTotal current, MonthTotal? previous) {
    String text;
    Color color;
    IconData icon;

    if (previous == null || previous.expense <= 0) {
      text = previous == null
          ? 'مفيش شهر سابق'
          : 'مفيش بيانات لشهر ${previous.label}';
      color = _green;
      icon = Icons.remove;
    } else {
      final diff = current.expense - previous.expense;
      final pct = (diff.abs() / previous.expense * 100).round();
      if (pct == 0) {
        text = 'زي شهر ${previous.label}';
        color = _green;
        icon = Icons.drag_handle;
      } else if (diff < 0) {
        text = 'أقل $pct٪ من ${previous.label}';
        color = _green;
        icon = Icons.arrow_downward;
      } else {
        text = 'أكثر $pct٪ من ${previous.label}';
        color = _red;
        icon = Icons.arrow_upward;
      }
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: color.withOpacity(0.14),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withOpacity(0.45)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: color),
          const SizedBox(width: 4),
          Flexible(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: AlignmentDirectional.centerStart,
              child: Text(
                text,
                maxLines: 1,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                  color: color,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRangePicker(ThemeData theme, Color muted) {
    return Row(
      children: [
        Text('المدى', style: TextStyle(fontSize: 11, color: muted)),
        const SizedBox(width: 8),
        for (final r in _ranges) ...[
          Expanded(
            child: Padding(
              padding: const EdgeInsetsDirectional.only(end: 6),
              child: _rangeChip(theme, r, selected: r == _range),
            ),
          ),
        ],
      ],
    );
  }

  Widget _rangeChip(ThemeData theme, int months, {required bool selected}) {
    return Semantics(
      selected: selected,
      button: true,
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: () => setState(() => _range = months),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 7, horizontal: 6),
          decoration: BoxDecoration(
            color: selected
                ? _green.withOpacity(0.18)
                : theme.disabledColor.withOpacity(0.10),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: selected ? _green : theme.dividerColor.withOpacity(0.5),
              width: selected ? 1.2 : 1,
            ),
          ),
          child: Center(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                '$months شهور',
                maxLines: 1,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: selected ? FontWeight.bold : FontWeight.normal,
                  color: selected ? _green : null,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildBars(
    BuildContext context,
    List<MonthTotal> totals,
    Color muted,
  ) {
    var maxExpense = 0.0;
    for (final t in totals) {
      if (t.expense > maxExpense) maxExpense = t.expense;
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        const spacing = 8.0;
        final perColumn = ((constraints.maxWidth - spacing * 2) / 3)
            .clamp(52.0, double.infinity);
        return Wrap(
          spacing: spacing,
          runSpacing: 12,
          children: [
            for (var i = 0; i < totals.length; i++)
              SizedBox(
                width: perColumn,
                child: _monthColumn(
                  totals[i],
                  maxExpense: maxExpense,
                  isCurrent: i == totals.length - 1,
                  muted: muted,
                ),
              ),
          ],
        );
      },
    );
  }

  Widget _monthColumn(
    MonthTotal total, {
    required double maxExpense,
    required bool isCurrent,
    required Color muted,
  }) {
    final ratio = maxExpense <= 0 ? 0.0 : (total.expense / maxExpense).clamp(0.0, 1.0);
    return Column(
      children: [
        SizedBox(
          height: 64,
          child: Align(
            alignment: Alignment.bottomCenter,
            child: Container(
              width: 22,
              height: 6 + 58 * ratio,
              decoration: BoxDecoration(
                color: isCurrent ? _green : _green.withOpacity(0.32),
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(6),
                  bottom: Radius.circular(3),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 6),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            total.label,
            maxLines: 1,
            style: TextStyle(
              fontSize: 10,
              color: isCurrent ? _green : muted,
              fontWeight: isCurrent ? FontWeight.bold : FontWeight.normal,
            ),
          ),
        ),
        const SizedBox(height: 2),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            total.expense.toStringAsFixed(0),
            textDirection: TextDirection.ltr,
            maxLines: 1,
            style: TextStyle(
              fontSize: 11,
              fontWeight: isCurrent ? FontWeight.bold : FontWeight.normal,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildDifferenceLine(
    BuildContext context,
    List<MonthTotal> totals,
    Color muted,
  ) {
    var high = totals.first;
    var low = totals.first;
    for (final t in totals) {
      if (t.expense > high.expense) high = t;
      if (t.expense < low.expense) low = t;
    }
    final spread = high.expense - low.expense;
    final text = spread <= 0
        ? 'كل الشهور في المدى بنفس الإجمالي'
        : 'أعلى شهر ${high.label} ${high.expense.toStringAsFixed(0)} ج.م · '
            'أقل شهر ${low.label} ${low.expense.toStringAsFixed(0)} ج.م · '
            'الفرق ${spread.toStringAsFixed(0)} ج.م';

    return Text(
      text,
      textAlign: TextAlign.start,
      style: TextStyle(fontSize: 11, height: 1.45, color: muted),
    );
  }
}
