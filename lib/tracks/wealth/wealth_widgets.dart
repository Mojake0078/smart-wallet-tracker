// عناصر مشتركة بين شاشات الثروة: الكارت، عنوان القسم، وسطر مبلغ.
//
// نفس شكل كروت الإعدادات في التطبيق (Material بلون `surfaceContainerLow`
// واستدارة 18) عشان الشاشات الجديدة ما تبانش غريبة جنب القديمة.
library;

import 'package:flutter/material.dart';

import '../../app_colors.dart';
import '../../money_format.dart';

/// كارت واحد في الشاشة.
class WealthCard extends StatelessWidget {
  const WealthCard({
    super.key,
    required this.children,
    this.padding = const EdgeInsets.fromLTRB(16, 14, 16, 14),
  });

  final List<Widget> children;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Material(
        color: Theme.of(context).colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(18),
        clipBehavior: Clip.antiAlias,
        child: Padding(
          padding: padding,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: children,
          ),
        ),
      ),
    );
  }
}

/// عنوان قسم فوق الكارت.
class WealthSectionTitle extends StatelessWidget {
  const WealthSectionTitle(this.title, {super.key, this.trailing});

  final String title;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(right: 4, bottom: 8, top: 4),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Text(
              title,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
          ),
          if (trailing != null) trailing!,
        ],
      ),
    );
  }
}

/// سطر: عنوان، تفصيل صغير تحته، والمبلغ في الآخر.
class AmountRow extends StatelessWidget {
  const AmountRow({
    super.key,
    required this.label,
    required this.amount,
    this.detail,
    this.trailing,
    this.amountStyle,
    this.onTap,
  });

  final String label;
  final double amount;
  final String? detail;
  final Widget? trailing;
  final TextStyle? amountStyle;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final Widget row = Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: <Widget>[
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  label,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                if (detail != null && detail!.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(
                      detail!,
                      style: TextStyle(
                        fontSize: 12,
                        color: AppColors.secondaryText(context),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          MoneyText(
            formatMoney(amount),
            style: amountStyle ?? const TextStyle(fontSize: 14),
          ),
          if (trailing != null) ...<Widget>[
            const SizedBox(width: 4),
            trailing!,
          ],
        ],
      ),
    );
    if (onTap == null) return row;
    return InkWell(onTap: onTap, child: row);
  }
}

/// سطر إجراء: أيقونة، عنوان، وسهم.
class ActionRow extends StatelessWidget {
  const ActionRow({
    super.key,
    required this.icon,
    required this.title,
    this.subtitle,
    this.onTap,
    this.trailing,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final VoidCallback? onTap;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: Icon(icon, color: Theme.of(context).colorScheme.primary),
      title: Text(title, style: const TextStyle(fontSize: 14)),
      subtitle: subtitle == null
          ? null
          : Text(
              subtitle!,
              style: TextStyle(
                fontSize: 12,
                color: AppColors.secondaryText(context),
              ),
            ),
      trailing: trailing,
      onTap: onTap,
    );
  }
}

/// شريط توزيع بسيط: اسم النوع، نسبته، ومبلغه.
class AllocationBar extends StatelessWidget {
  const AllocationBar({
    super.key,
    required this.label,
    required this.amount,
    required this.share,
    required this.color,
  });

  final String label;
  final double amount;
  final double share;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  label,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              Text(
                '${(share * 100).toStringAsFixed(0)}٪',
                style: TextStyle(
                  fontSize: 12,
                  color: AppColors.secondaryText(context),
                ),
              ),
              const SizedBox(width: 8),
              MoneyText(
                formatMoney(amount, decimals: false),
                style: const TextStyle(fontSize: 12),
              ),
            ],
          ),
          const SizedBox(height: 5),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: share.clamp(0.0, 1.0),
              minHeight: 6,
              backgroundColor: color.withValues(alpha: 0.16),
              valueColor: AlwaysStoppedAnimation<Color>(color),
            ),
          ),
        ],
      ),
    );
  }
}

/// لون ثابت لكل نوع أصل، عشان الشريط والمفتاح يبقوا نفس اللون في كل شاشة.
Color kindColor(BuildContext context, String kindLabel) {
  final bool dark = Theme.of(context).brightness == Brightness.dark;
  switch (kindLabel) {
    case 'نقد':
      return dark ? const Color(0xFF34D399) : const Color(0xFF0B7C56);
    case 'ذهب':
      return const Color(0xFFD4A017);
    case 'أسهم':
      return const Color(0xFF6366F1);
    case 'عقار':
      return const Color(0xFF0EA5E9);
    case 'شهادات':
      return const Color(0xFFF59E0B);
    default:
      return const Color(0xFF9CA3AF);
  }
}
