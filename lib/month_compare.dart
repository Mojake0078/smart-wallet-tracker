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

/// الحركات الداخلة اللي بترجّع فلوس اتصرفت قبل كده (استرداد، كاش باك،
/// إلغاء تفويض). دي مش دخل جديد، فبتتخصم من مصروف الشهر بدل ما تتضاف للدخل.
bool isRefundCredit(Map<String, dynamic> tx) {
  if (tx['type'] != 'credit') return false;
  final text = '${tx['title'] ?? ''} ${tx['raw_sms'] ?? ''}'.toLowerCase();
  return RegExp(
    r'(استرداد|رد مبلغ|لقد تم رد|تم رد|كاش باك|cashback|refund|reversal|'
    r'إلغاء تفويض|credited back|refund alert)',
  ).hasMatch(text);
}

/// إجمالي شهر واحد: الدخل، والمصروف قبل الاسترداد، والاسترداد، والصافي.
class MonthTotal {
  const MonthTotal(this.month, this.income, this.expenseGross, this.refund);

  /// أول يوم في الشهر.
  final DateTime month;

  /// الوارد اللي مش استرداد (راتب، تحويل وارد، إيداع، شيك).
  final double income;

  /// المصروف قبل خصم الاسترداد.
  final double expenseGross;

  /// الاسترداد والكاش باك اللي رجع في الشهر.
  final double refund;

  /// المصروف الصافي = المصروف ناقص الاسترداد.
  double get expense => expenseGross - refund;

  /// الصافي = الدخل ناقص المصروف الصافي. سالب يعني الشهر صرف أكتر ما دخل.
  double get net => income - expense;

  /// شهر مفيهوش أي حركة مسجّلة، وده مش زي شهر صافي صفر.
  bool get hasNoData => income == 0 && expenseGross == 0 && refund == 0;

  String get label => kArabicMonths[month.month - 1];
}

/// إجمالي الدخل والمصروف لكل شهر في آخر [months] شهر، الأقدم الأول والحالي الأخير.
///
/// [transactions] هي نفس قائمة التطبيق: كل عنصر فيه `type` و`amount`
/// و`created_at` (نص ISO 8601). الدخل هو الحركات من نوع `credit`،
/// والمصروف من نوع `debit` — نفس تعريف كارت الرصيد في التطبيق، عشان
/// رقم الدخل هنا يطابق رقم "إضافة" هناك.
List<MonthTotal> monthlyTotals(
  List<Map<String, dynamic>> transactions, {
  required int months,
  DateTime? now,
}) {
  final today = now ?? DateTime.now();
  final income = <DateTime, double>{};
  final expense = <DateTime, double>{};
  final refund = <DateTime, double>{};
  final order = <DateTime>[];
  for (var i = months - 1; i >= 0; i--) {
    final m = DateTime(today.year, today.month - i);
    income[m] = 0;
    expense[m] = 0;
    refund[m] = 0;
    order.add(m);
  }
  for (final tx in transactions) {
    final raw = tx['created_at'];
    if (raw == null) continue;
    final when = DateTime.tryParse(raw.toString());
    if (when == null) continue;
    final key = DateTime(when.year, when.month);
    if (!income.containsKey(key)) continue;
    final amount = (tx['amount'] as num?)?.toDouble() ?? 0;
    if (tx['type'] == 'credit') {
      if (isRefundCredit(tx)) {
        refund[key] = refund[key]! + amount;
      } else {
        income[key] = income[key]! + amount;
      }
    } else if (tx['type'] == 'debit') {
      expense[key] = expense[key]! + amount;
    }
  }
  return order
      .map((m) => MonthTotal(m, income[m]!, expense[m]!, refund[m]!))
      .toList();
}

/// كارت مقارنة الشهور: دخل ومصروف وصافي لكل شهر، والمقارنة على الصافي.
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
    final muted =
        theme.textTheme.bodySmall?.color?.withOpacity(0.65) ?? theme.hintColor;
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
          _headline(current, muted),
          const SizedBox(height: 12),
          _comparison(current, previous, muted),
          const SizedBox(height: 14),
          _rangePicker(theme, muted),
          const SizedBox(height: 16),
          _bars(totals, muted),
          const SizedBox(height: 12),
          _differenceLine(totals, muted),
        ],
      ),
    );
  }

  String _money(double v) => '${v.toStringAsFixed(0)} ج.م';

  Widget _headline(MonthTotal current, Color muted) {
    final net = current.net;
    final color = current.hasNoData ? muted : (net < 0 ? _red : _green);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'صافي ${current.label}',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(fontSize: 12, color: muted),
        ),
        const SizedBox(height: 2),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: AlignmentDirectional.centerStart,
          child: Text(
            current.hasNoData ? 'مفيش بيانات' : _money(net),
            textDirection: TextDirection.ltr,
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.bold,
              color: color,
            ),
          ),
        ),
      ],
    );
  }

  Widget _comparison(MonthTotal current, MonthTotal? previous, Color muted) {
    if (previous == null || previous.hasNoData) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: _green.withOpacity(0.10),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          children: [
            const Icon(Icons.info_outline, size: 14, color: _green),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                previous == null
                    ? 'مفيش شهر سابق للمقارنة'
                    : 'مفيش بيانات لشهر ${previous.label}',
                maxLines: 2,
                style: TextStyle(fontSize: 11, color: muted),
              ),
            ),
          ],
        ),
      );
    }

    return Column(
      children: [
        _deltaRow('الدخل', current.income, previous.income, previous.label,
            muted,
            upIsGood: true),
        const SizedBox(height: 6),
        _deltaRow('المصروف', current.expense, previous.expense,
            previous.label, muted,
            upIsGood: false),
        if (current.refund > 0 || previous.refund > 0) ...[
          const SizedBox(height: 6),
          _deltaRow('استرداد وكاش باك', current.refund, previous.refund,
              previous.label, muted,
              upIsGood: true),
        ],
        const SizedBox(height: 6),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
          decoration: BoxDecoration(
            color:
                (current.net < previous.net ? _red : _green).withOpacity(0.10),
            borderRadius: BorderRadius.circular(10),
          ),
          child: _deltaRow(
              'الصافي', current.net, previous.net, previous.label, muted,
              upIsGood: true, bold: true),
        ),
      ],
    );
  }

  Widget _deltaRow(
    String label,
    double value,
    double previousValue,
    String previousLabel,
    Color muted, {
    required bool upIsGood,
    bool bold = false,
  }) {
    final diff = value - previousValue;
    final Color deltaColor;
    if (diff == 0) {
      deltaColor = muted;
    } else if (diff > 0) {
      deltaColor = upIsGood ? _green : _red;
    } else {
      deltaColor = upIsGood ? _red : _green;
    }
    final sign = diff > 0 ? '+' : (diff < 0 ? '-' : '');
    final deltaText =
        diff == 0 ? 'زي $previousLabel' : '$sign${diff.abs().toStringAsFixed(0)}';

    return Row(
      children: [
        Expanded(
          flex: 5,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: AlignmentDirectional.centerStart,
            child: Text(
              label,
              maxLines: 1,
              style: TextStyle(
                fontSize: 11,
                color: muted,
                fontWeight: bold ? FontWeight.bold : FontWeight.normal,
              ),
            ),
          ),
        ),
        const SizedBox(width: 6),
        Expanded(
          flex: 3,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: AlignmentDirectional.centerEnd,
            child: Text(
              value.toStringAsFixed(0),
              textDirection: TextDirection.ltr,
              maxLines: 1,
              style: TextStyle(
                fontSize: bold ? 13 : 12,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ),
        const SizedBox(width: 6),
        Expanded(
          flex: 4,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: AlignmentDirectional.centerEnd,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  diff > 0
                      ? Icons.arrow_upward
                      : (diff < 0 ? Icons.arrow_downward : Icons.drag_handle),
                  size: 12,
                  color: deltaColor,
                ),
                const SizedBox(width: 2),
                Text(
                  deltaText,
                  textDirection: TextDirection.ltr,
                  maxLines: 1,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                    color: deltaColor,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _rangePicker(ThemeData theme, Color muted) {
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

  Widget _bars(List<MonthTotal> totals, Color muted) {
    var maxValue = 0.0;
    for (final t in totals) {
      if (t.income > maxValue) maxValue = t.income;
      if (t.expense > maxValue) maxValue = t.expense;
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            _legendDot(_green, 'دخل', muted),
            const SizedBox(width: 12),
            _legendDot(_red, 'مصروف', muted),
          ],
        ),
        const SizedBox(height: 10),
        LayoutBuilder(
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
                      maxValue: maxValue,
                      isCurrent: i == totals.length - 1,
                      muted: muted,
                    ),
                  ),
              ],
            );
          },
        ),
      ],
    );
  }

  Widget _legendDot(Color color, String label, Color muted) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 4),
        Text(label, style: TextStyle(fontSize: 10, color: muted)),
      ],
    );
  }

  Widget _monthColumn(
    MonthTotal total, {
    required double maxValue,
    required bool isCurrent,
    required Color muted,
  }) {
    final ratioIn =
        maxValue <= 0 ? 0.0 : (total.income / maxValue).clamp(0.0, 1.0);
    final ratioOut =
        maxValue <= 0 ? 0.0 : (total.expense / maxValue).clamp(0.0, 1.0);

    return Column(
      children: [
        SizedBox(
          height: 64,
          child: total.hasNoData
              ? Center(
                  child: Text(
                    'مفيش\nبيانات',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 9, height: 1.2, color: muted),
                  ),
                )
              : Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    _bar(10, 6 + 58 * ratioIn, _green,
                        faded: !isCurrent),
                    const SizedBox(width: 3),
                    _bar(10, 6 + 58 * ratioOut, _red,
                        faded: !isCurrent),
                  ],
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
            total.hasNoData ? '—' : total.net.toStringAsFixed(0),
            textDirection: TextDirection.ltr,
            maxLines: 1,
            style: TextStyle(
              fontSize: 11,
              fontWeight: isCurrent ? FontWeight.bold : FontWeight.normal,
              color: total.hasNoData
                  ? muted
                  : (total.net < 0 ? _red : (isCurrent ? _green : null)),
            ),
          ),
        ),
      ],
    );
  }

  Widget _bar(double width, double height, Color color, {required bool faded}) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: faded ? color.withOpacity(0.38) : color,
        borderRadius: const BorderRadius.vertical(
          top: Radius.circular(4),
          bottom: Radius.circular(2),
        ),
      ),
    );
  }

  Widget _differenceLine(List<MonthTotal> totals, Color muted) {
    final withData = totals.where((t) => !t.hasNoData).toList();
    if (withData.length < 2) {
      return Text(
        'محتاج شهرين على الأقل فيهم بيانات عشان يبان الفرق',
        style: TextStyle(fontSize: 11, height: 1.45, color: muted),
      );
    }
    var high = withData.first;
    var low = withData.first;
    for (final t in withData) {
      if (t.net > high.net) high = t;
      if (t.net < low.net) low = t;
    }
    final spread = high.net - low.net;
    final text = spread <= 0
        ? 'كل الشهور في المدى بنفس الصافي'
        : 'أعلى صافي ${high.label} ${high.net.toStringAsFixed(0)} ج.م · '
            'أقل صافي ${low.label} ${low.net.toStringAsFixed(0)} ج.م · '
            'الفرق ${spread.toStringAsFixed(0)} ج.م';

    return Text(
      text,
      textAlign: TextAlign.start,
      style: TextStyle(fontSize: 11, height: 1.45, color: muted),
    );
  }
}
