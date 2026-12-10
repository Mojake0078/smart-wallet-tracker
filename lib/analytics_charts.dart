// Two charts for the analytics numbers: expense by month, and expense by
// category. New file; lib/main.dart is untouched.
//
// The styling here is deliberately plain: the shapes and the numbers are the
// work, the colours and typography belong to the design pass. Everything is
// drawn from a MonthSummary, so a chart cannot show a number the analytics did
// not compute.

import 'package:flutter/material.dart';

import 'analytics.dart';
import 'wallet_amount_format.dart';
import 'month_compare.dart' show kArabicMonths;

const Color _ink = Color(0xFF0B1220);
const Color _muted = Color(0xFF94A3B8);
const Color _accent = Color(0xFF10B981);
const Color _accentSoft = Color(0xFF1E3A8A);

class MonthlyExpenseBars extends StatelessWidget {
  const MonthlyExpenseBars({super.key, required this.series, this.height = 150});

  final List<MonthSummary> series;
  final double height;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: _ink, borderRadius: BorderRadius.circular(18)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const Text('المصروف الصافي آخر 12 شهر',
              style: TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.bold)),
          const SizedBox(height: 10),
          SizedBox(
            height: height,
            child: CustomPaint(
              // The painter draws its own labels, so it cannot inherit the
              // theme: without this the month names render in whatever default
              // font the platform picks, which in a test is a box font.
              painter: _MonthlyBarsPainter(series, DefaultTextStyle.of(context).style),
              child: const SizedBox.expand(),
            ),
          ),
        ],
      ),
    );
  }
}

/// Left edge of the bar for [index] out of a row that reads right to left.
///
/// The app runs in RTL, but a CustomPainter does not inherit Directionality:
/// without this the oldest month sits on the left, which reads as the newest
/// month in Arabic. Index 0 is the first month of the series and belongs at the
/// right edge.
double slotLeftFor(int index, double slot, double barWidth, double width) =>
    width - slot * (index + 1) + (slot - barWidth) / 2;

class _MonthlyBarsPainter extends CustomPainter {
  _MonthlyBarsPainter(this.series, this.labelStyle);

  final List<MonthSummary> series;
  final TextStyle labelStyle;

  @override
  void paint(Canvas canvas, Size size) {
    if (series.isEmpty) return;
    final labelBand = 18.0;
    final chartHeight = size.height - labelBand;
    final maxValue = series
        .map((MonthSummary m) => m.expenseNet)
        .fold<double>(0, (double a, double b) => a > b ? a : b);
    final slot = size.width / series.length;
    final barWidth = slot * 0.56;

    final barPaint = Paint()..color = _accent;
    final emptyPaint = Paint()..color = _accentSoft;
    final TextStyle monthStyle = labelStyle.copyWith(color: _muted, fontSize: 8);

    for (var i = 0; i < series.length; i++) {
      final MonthSummary m = series[i];
      final double ratio = maxValue == 0 ? 0 : m.expenseNet / maxValue;
      final double barHeight = chartHeight * ratio;
      final double left = slotLeftFor(i, slot, barWidth, size.width);
      final Rect rect = Rect.fromLTWH(left, chartHeight - barHeight, barWidth, barHeight);
      canvas.drawRRect(
        RRect.fromRectAndRadius(rect, const Radius.circular(4)),
        m.expenseNet > 0 ? barPaint : emptyPaint,
      );
      final TextPainter label = TextPainter(
        text: TextSpan(text: kArabicMonths[m.month.month - 1].substring(0, 3), style: monthStyle),
        textDirection: TextDirection.rtl,
      )..layout(maxWidth: slot);
      label.paint(canvas,
          Offset(slotLeftFor(i, slot, barWidth, size.width) + (barWidth - label.width) / 2, chartHeight + 4));
    }
  }

  @override
  bool shouldRepaint(covariant _MonthlyBarsPainter oldDelegate) =>
      oldDelegate.series != series || oldDelegate.labelStyle != labelStyle;
}

class CategoryBars extends StatelessWidget {
  const CategoryBars({super.key, required this.byCategory, this.limit = 5});

  final Map<String, double> byCategory;
  final int limit;

  @override
  Widget build(BuildContext context) {
    final entries = byCategory.entries.where((MapEntry<String, double> e) => e.value > 0).toList()
      ..sort((MapEntry<String, double> a, MapEntry<String, double> b) => b.value.compareTo(a.value));
    final shown = entries.take(limit).toList();
    final total = entries.fold<double>(0, (double s, MapEntry<String, double> e) => s + e.value);

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: _ink, borderRadius: BorderRadius.circular(18)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const Text('المصروف على الفئات',
              style: TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.bold)),
          const SizedBox(height: 10),
          for (final MapEntry<String, double> e in shown) ...<Widget>[
            Row(
              children: <Widget>[
                Expanded(
                  child: Text(e.key,
                      style: const TextStyle(color: Colors.white, fontSize: 12),
                      overflow: TextOverflow.visible),
                ),
                // Two widgets, not one string: in RTL a single
                // "759.00 (55.0%)" is reordered and reads as "(55.0%) 759.00".
                Text(formatWalletAmount(e.value),
                    style: const TextStyle(color: Colors.white, fontSize: 12)),
                const SizedBox(width: 6),
                Text('${total == 0 ? 0 : (e.value / total * 100).toStringAsFixed(1)}%',
                    style: const TextStyle(color: _muted, fontSize: 11)),
              ],
            ),
            const SizedBox(height: 4),
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                value: total == 0 ? 0 : e.value / entries.first.value,
                minHeight: 6,
                backgroundColor: _accentSoft,
                valueColor: const AlwaysStoppedAnimation<Color>(_accent),
              ),
            ),
            const SizedBox(height: 10),
          ],
        ],
      ),
    );
  }
}
