/// العناصر المشتركة بين شاشات «الفهم والتحليل».
///
/// كل شاشة في المسار بتستخدم نفس الكارت ونفس سطر الشرح ونفس الحالة الفاضية،
/// عشان الأربع شاشات يبقوا شكل واحد. الألوان من الثيم، والنصوص الثانوية من
/// `AppColors.secondaryText` (اللي بتعدّي حد التباين في الثيمين).
library;

import 'package:flutter/material.dart';

import '../../app_colors.dart';
import '../../app_icons.dart';

/// كارت بحواف مدوّرة زي باقي التطبيق (مفيش زاوية حادة في أي شاشة).
class InsightCard extends StatelessWidget {
  const InsightCard({super.key, required this.child, this.padding});

  final Widget child;
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        padding: padding ?? const EdgeInsets.fromLTRB(16, 14, 16, 14),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surfaceContainerLow,
          borderRadius: BorderRadius.circular(20),
        ),
        child: child,
      );
}

/// عنوان قسم فوق الكروت.
class InsightSectionTitle extends StatelessWidget {
  const InsightSectionTitle(this.text, {super.key, this.trailing});

  final String text;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(4, 18, 4, 8),
        child: Row(
          children: <Widget>[
            Expanded(
              child: Text(
                text,
                style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
              ),
            ),
            if (trailing != null) trailing!,
          ],
        ),
      );
}

/// سطر شرح صغير تحت الكارت.
class InsightNote extends StatelessWidget {
  const InsightNote(this.text, {super.key, this.icon});

  final String text;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final Color muted = AppColors.secondaryText(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 6, 4, 0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          if (icon != null) ...<Widget>[
            Icon(icon, size: 14, color: muted),
            const SizedBox(width: 6),
          ],
          Expanded(
            child: Text(
              text,
              style: TextStyle(fontSize: 11.5, height: 1.5, color: muted),
            ),
          ),
        ],
      ),
    );
  }
}

/// حالة فاضية: الشاشة مفتوحة وبتقول ليه مفيش حاجة، مش صفحة بيضا.
class InsightEmptyState extends StatelessWidget {
  const InsightEmptyState({
    super.key,
    required this.title,
    required this.note,
    this.icon = AppIcons.info,
  });

  final String title;
  final String note;
  final IconData icon;

  @override
  Widget build(BuildContext context) => InsightCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                Icon(icon, size: 20, color: AppColors.secondaryText(context)),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    title,
                    style: const TextStyle(
                        fontSize: 14, fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              note,
              style: TextStyle(
                fontSize: 12.5,
                height: 1.6,
                color: AppColors.secondaryText(context),
              ),
            ),
          ],
        ),
      );
}

/// شريط نسبة رقيق تحت صف في التحليل.
class InsightShareBar extends StatelessWidget {
  const InsightShareBar({
    super.key,
    required this.share,
    required this.color,
  });

  final double share;
  final Color color;

  @override
  Widget build(BuildContext context) => ClipRRect(
        borderRadius: BorderRadius.circular(99),
        child: Container(
          height: 6,
          color: Theme.of(context).colorScheme.surfaceContainerHighest,
          child: FractionallySizedBox(
            alignment: AlignmentDirectional.centerStart,
            widthFactor: share.clamp(0.0, 1.0),
            child: ColoredBox(color: color),
          ),
        ),
      );
}

/// رقم صغير جنب عنوان (نسبة، عدد، حالة).
class InsightChip extends StatelessWidget {
  const InsightChip({super.key, required this.text, this.color});

  final String text;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final Color tint = color ?? AppColors.secondaryText(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: tint.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(99),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w600,
          color: tint,
        ),
      ),
    );
  }
}
