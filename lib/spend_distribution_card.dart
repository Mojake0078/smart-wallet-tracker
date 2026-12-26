// كارت توزيع المصاريف على التصنيفات (الحلقة + اللجند). اتقال من lib/main.dart
// في بند ٥٦ مرحلة ٧ كودجت مستقلة بباراميترات صريحة بدل ما يقرا حقول الـState.
import 'package:flutter/material.dart';

import 'app_colors.dart';
import 'categories.dart';
import 'category_ring_painter.dart';
import 'design_tokens.dart';

class SpendDistributionCard extends StatelessWidget {
  const SpendDistributionCard({
    super.key,
    required this.slices,
    required this.percents,
    required this.totalCat,
  });

  /// التصنيفات اللي ليها مصروف في الفترة، مرتّبة تنازلي.
  final List<AppCategory> slices;

  /// نسبة كل تصنيف، بنفس تقريب الصفوف (بتجمع ١٠٠ بالظبط).
  final List<int> percents;

  /// إجمالي الخصومات في الفترة، عشان نعرف نكتب «—» بدل نسبة لما يكون صفر.
  final double totalCat;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: Border.all(
          color: Theme.of(context).colorScheme.outlineVariant,
        ),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final ring = SizedBox(
            width: 100,
            height: 100,
            child: CustomPaint(
              painter: CategoryRingPainter(
                percentages: percents.map((int p) => p / 100).toList(),
                colors: slices.map((AppCategory c) => c.color).toList(),
              ),
            ),
          );
          final legend = Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              for (var i = 0; i < slices.length; i++)
                _legendItem(
                  context,
                  slices[i].nameAr,
                  totalCat > 0 ? '${percents[i]}%' : '—',
                  slices[i].color,
                  icon: slices[i].icon,
                ),
              if (slices.isEmpty)
                Text(
                  'مفيش مصاريف متسجلة في الفترة دي، فمفيش توزيع يتعرض.',
                  style: TextStyle(
                    fontSize: 11,
                    color: AppColors.secondaryText(context),
                  ),
                ),
            ],
          );
          if (constraints.maxWidth < 250) {
            return Column(
              children: [ring, const SizedBox(height: 14), legend],
            );
          }
          return Row(
            children: [
              ring,
              const SizedBox(width: 16),
              Expanded(child: legend),
            ],
          );
        },
      ),
    );
  }

  Widget _legendItem(
    BuildContext context,
    String title,
    String percent,
    Color color, {
    IconData? icon,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Flexible(
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (icon != null)
                  Icon(icon, size: 13, color: color)
                else
                  Container(
                    width: 10,
                    height: 10,
                    decoration: BoxDecoration(
                      color: color,
                      shape: BoxShape.circle,
                    ),
                  ),
                const SizedBox(width: 8),
                Flexible(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: AlignmentDirectional.centerStart,
                    child: Text(title, style: const TextStyle(fontSize: 12)),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 6),
          Text(
            percent,
            style: TextStyle(
              color: AppColors.secondaryText(context),
              fontWeight: FontWeight.bold,
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }
}
