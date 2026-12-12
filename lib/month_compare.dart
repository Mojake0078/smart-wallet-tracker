import 'package:flutter/material.dart';

import 'money_format.dart';
import 'transfer_rules.dart';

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

  /// المصروف قبل خصم الاسترداد — ده اللي بيتعرض في سطر «المصروف».
  final double expenseGross;

  /// الاسترداد والكاش باك اللي رجع في الشهر.
  final double refund;

  /// الصافي = الدخل − المصروف + الاسترداد.
  double get net => income - expenseGross + refund;

  /// شهر مفيهوش أي حركة مسجّلة، وده مش زي شهر صافي صفر.
  bool get hasNoData => income == 0 && expenseGross == 0 && refund == 0;

  String get label => kArabicMonths[month.month - 1];
}

/// إجمالي الدخل والمصروف والاسترداد لكل شهر في آخر [months] شهر،
/// الأقدم الأول والحالي الأخير.
///
/// [transactions] هي نفس قائمة التطبيق: كل عنصر فيه `type` و`amount`
/// و`created_at` (نص ISO 8601).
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
    // A move between his own accounts is neutral: it is neither income nor
    // spending, so it never lands in a month total.
    if (isNeutralTransfer(tx)) continue;
    // A message imported later (inbox sync) still belongs to the month it
    // happened in, so the event time wins over the import time.
    final raw = tx['received_at'] ?? tx['created_at'];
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

/// حصص فئات المصروف في شهر واحد، للدايرة اللي في الرئيسية.
///
/// الفئات متطابقة مع تصنيف الرسائل: طعام، تحويلات، فواتير، والباقي «تسوق
/// وأخرى». الشهر الافتراضي هو الشهر الحالي، والحصة صفر لما مفيش مصاريف —
/// مفيش أرقام وهمية بتتعرض بدل البيانات الناقصة.
class CategoryShares {
  const CategoryShares({
    required this.food,
    required this.transfers,
    required this.bills,
    required this.other,
  });

  final double food;
  final double transfers;
  final double bills;
  final double other;

  double get total => food + transfers + bills + other;

  bool get hasData => total > 0;

  /// حصة كل فئة من إجمالي مصروف الشهر، بترتيب: طعام، تحويلات، فواتير، أخرى.
  List<double> get percentages => hasData
      ? <double>[food / total, transfers / total, bills / total, other / total]
      : <double>[0, 0, 0, 0];
}

CategoryShares categoryShares(
  List<Map<String, dynamic>> transactions, {
  DateTime? now,
}) {
  final today = now ?? DateTime.now();
  double food = 0, transfers = 0, bills = 0, other = 0;
  for (final tx in transactions) {
    if (tx['type'] != 'debit') continue;
    final raw = tx['received_at'] ?? tx['created_at'];
    if (raw == null) continue;
    final when = DateTime.tryParse(raw.toString());
    if (when == null) continue;
    if (when.year != today.year || when.month != today.month) continue;
    final amount = (tx['amount'] as num?)?.toDouble() ?? 0;
    final category = (tx['category'] ?? '').toString();
    if (category.contains('طعام')) {
      food += amount;
    } else if (category.contains('تحويلات')) {
      transfers += amount;
    } else if (category.contains('فواتير')) {
      bills += amount;
    } else {
      other += amount;
    }
  }
  return CategoryShares(food: food, transfers: transfers, bills: bills, other: other);
}

/// كارت مقارنة الشهور: دخل ومصروف واسترداد وصافي لكل شهر، والمقارنة على الصافي.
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
  static const List<int> _ranges = <int>[3, 4, 6];

  int _range = 3;

  // الدارك محتاج ألوان أفتح عشان تبان على الكارت الغامق.
  Color _incomeColor = const Color(0xFF10B981);
  Color _expenseColor = const Color(0xFFEF4444);
  // على الخلفية الغامقة الشفافية المنخفضة بتخلي العمود يختفي، فبنرفعها.
  double _fadedOpacity = 0.38;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    _incomeColor = dark ? const Color(0xFF34D399) : const Color(0xFF10B981);
    _expenseColor = dark ? const Color(0xFFFB7185) : const Color(0xFFEF4444);
    _fadedOpacity = dark ? 0.62 : 0.38;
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

  Widget _headline(MonthTotal current, Color muted) {
    final color =
        current.hasNoData ? muted : (current.net < 0 ? _expenseColor : _incomeColor);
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
            current.hasNoData ? 'مفيش بيانات' : formatMoney(current.net, decimals: false),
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
          color: _incomeColor.withOpacity(0.10),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          children: [
            Icon(Icons.info_outline, size: 14, color: _incomeColor),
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

    final hasRefund = current.refund > 0 || previous.refund > 0;
    return Column(
      children: [
        _deltaRow('الدخل', current.income, previous.income, previous.label,
            muted,
            typeColor: _incomeColor),
        const SizedBox(height: 6),
        _deltaRow('المصروف', current.expenseGross, previous.expenseGross,
            previous.label, muted,
            typeColor: _expenseColor),
        if (hasRefund) ...[
          const SizedBox(height: 6),
          _deltaRow(
              'استرداد وكاش باك', current.refund, previous.refund,
              previous.label, muted,
              typeColor: _incomeColor, deduction: true),
        ],
        const SizedBox(height: 6),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
          decoration: BoxDecoration(
            color: (current.net < 0 ? _expenseColor : _incomeColor)
                .withOpacity(0.10),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Column(
            children: [
              _deltaRow(
                  'الصافي', current.net, previous.net, previous.label, muted,
                  colorBySign: true, bold: true),
              const SizedBox(height: 4),
              _formulaLine(current, muted),
            ],
          ),
        ),
      ],
    );
  }

  /// المعادلة بالأرقام نفسها، عشان اللي يجمع بنفسه يوصل لنفس النتيجة.
  Widget _formulaLine(MonthTotal current, Color muted) {
    String plain(num v) => formatMoney(v, withCurrency: false, decimals: false);
    final income = plain(current.income);
    final expense = plain(current.expenseGross);
    final net = plain(current.net);
    final formula = current.refund > 0
        ? '$income − $expense + ${plain(current.refund)} = $net'
        : '$income − $expense = $net';
    return Align(
      alignment: AlignmentDirectional.centerEnd,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        alignment: AlignmentDirectional.centerEnd,
        child: Text(
          formula,
          textDirection: TextDirection.ltr,
          maxLines: 1,
          style: TextStyle(fontSize: 10, color: muted),
        ),
      ),
    );
  }

  Widget _deltaRow(
    String label,
    double value,
    double previousValue,
    String previousLabel,
    Color muted, {
    Color? typeColor,
    bool colorBySign = false,
    bool bold = false,
    bool deduction = false,
  }) {
    final diff = value - previousValue;
    // اللون بيحدد النوع مش اتجاه التغيير: الدخل أخضر، المصروف أحمر،
    // والاسترداد أخضر. الاتجاه بيتقال بالسهم والإشارة. الصافي بس هو
    // اللي لونه بيتحدد بالإشارة.
    final Color valueColor;
    final Color deltaColor;
    if (typeColor != null) {
      valueColor = typeColor;
      deltaColor = typeColor;
    } else if (colorBySign) {
      valueColor = value < 0 ? _expenseColor : _incomeColor;
      deltaColor = diff < 0 ? _expenseColor : _incomeColor;
    } else {
      valueColor = muted;
      deltaColor = muted;
    }
    final sign = diff > 0 ? '+' : (diff < 0 ? '-' : '');
    final deltaText = diff == 0
        ? 'زي $previousLabel'
        : '$sign${formatMoney(diff.abs(), withCurrency: false, decimals: false)}';
    final valueText = deduction
        ? '−${formatMoney(value, withCurrency: false, decimals: false)}'
        : formatMoney(value, withCurrency: false, decimals: false);

    final previousText =
        'كان ${formatMoney(previousValue, withCurrency: false, decimals: false)} في $previousLabel';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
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
              valueText,
              textDirection: TextDirection.ltr,
              maxLines: 1,
              style: TextStyle(
                fontSize: bold ? 13 : 12,
                fontWeight: FontWeight.bold,
                color: valueColor,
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
        ),
        const SizedBox(height: 1),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: AlignmentDirectional.centerStart,
          child: Text(
            previousText,
            maxLines: 1,
            style: TextStyle(fontSize: 9.5, color: muted),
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
                ? _incomeColor.withOpacity(0.18)
                : theme.disabledColor.withOpacity(0.10),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color:
                  selected ? _incomeColor : theme.dividerColor.withOpacity(0.5),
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
                  color: selected ? _incomeColor : null,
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
      if (t.expenseGross > maxValue) maxValue = t.expenseGross;
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            _legendDot(_incomeColor, 'دخل', muted),
            const SizedBox(width: 12),
            _legendDot(_expenseColor, 'مصروف', muted),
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
        maxValue <= 0 ? 0.0 : (total.expenseGross / maxValue).clamp(0.0, 1.0);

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
                    _bar(10, 6 + 58 * ratioIn, _incomeColor,
                        faded: !isCurrent),
                    const SizedBox(width: 3),
                    _bar(10, 6 + 58 * ratioOut, _expenseColor,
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
              color: isCurrent ? _incomeColor : muted,
              fontWeight: isCurrent ? FontWeight.bold : FontWeight.normal,
            ),
          ),
        ),
        const SizedBox(height: 2),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            total.hasNoData ? '—' : formatMoney(total.net, withCurrency: false, decimals: false),
            textDirection: TextDirection.ltr,
            maxLines: 1,
            style: TextStyle(
              fontSize: 11,
              fontWeight: isCurrent ? FontWeight.bold : FontWeight.normal,
              color: total.hasNoData
                  ? muted
                  : (total.net < 0
                      ? _expenseColor
                      : (isCurrent ? _incomeColor : null)),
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
        color: faded ? color.withOpacity(_fadedOpacity) : color,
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
        : 'أعلى صافي ${high.label} ${formatMoney(high.net, decimals: false)} · '
            'أقل صافي ${low.label} ${formatMoney(low.net, decimals: false)} · '
            'الفرق ${formatMoney(spread, decimals: false)}';

    return Text(
      text,
      textAlign: TextAlign.start,
      style: TextStyle(fontSize: 11, height: 1.45, color: muted),
    );
  }
}
