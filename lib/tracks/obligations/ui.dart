// قطع الواجهة المشتركة بين شاشات المسار.
//
// كل حاجة هنا بتاخد ألوانها من الثيم، فالشاشات بتطلع شغالة في الوضعين
// (نهاري وليلي) من غير ما كل شاشة تختار ألوان لوحدها. الزوايا مستديرة زي
// قاعدة التصميم (مفيش زاوية حادة): 16 للكروت والشيتس، 10 للحاجات اللي بتتلمس.
import 'package:flutter/material.dart';

import '../../app_icons.dart';
import '../../money_format.dart';

const double kOraCardRadius = 16;
const double kOraTileRadius = 10;

/// صفحة بشريط عنوان عربي واتجاه من اليمين للشمال.
class OraScreen extends StatelessWidget {
  const OraScreen({
    super.key,
    required this.title,
    required this.child,
    this.actions,
    this.floatingAction,
  });

  final String title;
  final Widget child;
  final List<Widget>? actions;
  final Widget? floatingAction;

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        appBar: AppBar(title: Text(title), actions: actions),
        floatingActionButton: floatingAction,
        body: SafeArea(child: child),
      ),
    );
  }
}

/// كارت أبيض/غامق بزوايا مستديرة.
class OraCard extends StatelessWidget {
  const OraCard({super.key, required this.child, this.padding, this.color});

  final Widget child;
  final EdgeInsetsGeometry? padding;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final ColorScheme colors = Theme.of(context).colorScheme;
    return Container(
      decoration: BoxDecoration(
        color: color ?? colors.surfaceContainerLow,
        borderRadius: BorderRadius.circular(kOraCardRadius),
        border: Border.all(
          color: colors.outlineVariant.withValues(alpha: 0.35),
        ),
      ),
      padding: padding ?? const EdgeInsets.all(14),
      child: child,
    );
  }
}

/// عنوان قسم صغير فوق الكروت.
class OraSectionTitle extends StatelessWidget {
  const OraSectionTitle(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    final ColorScheme colors = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(right: 4, bottom: 8, top: 4),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w800,
          color: colors.onSurfaceVariant,
        ),
      ),
    );
  }
}

/// مبلغ بنفس تنسيق التطبيق: الخط والأرقام من `money_format.dart`.
class OraMoney extends StatelessWidget {
  const OraMoney(
    this.value, {
    super.key,
    this.size = 16,
    this.color,
    this.weight = FontWeight.w700,
    this.withCurrency = true,
  });

  final num value;
  final double size;
  final Color? color;
  final FontWeight weight;
  final bool withCurrency;

  @override
  Widget build(BuildContext context) {
    final ColorScheme colors = Theme.of(context).colorScheme;
    return Text(
      formatMoney(value, withCurrency: withCurrency),
      textDirection: TextDirection.rtl,
      style: moneyStyle(
        TextStyle(
          fontSize: size,
          fontWeight: weight,
          color: color ?? colors.onSurface,
        ),
      ),
    );
  }
}

/// شريحة صغيرة (مدفوع / متأخر / متوقف…).
class OraPill extends StatelessWidget {
  const OraPill(this.text, {super.key, required this.color, this.icon});

  final String text;
  final Color color;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          if (icon != null) ...<Widget>[
            Icon(icon, size: 12, color: color),
            const SizedBox(width: 3),
          ],
          Text(
            text,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

/// حالة فاضية: أيقونة وجملة تقول إيه الناقص، مش شاشة بيضا.
class OraEmptyState extends StatelessWidget {
  const OraEmptyState({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
  });

  final IconData icon;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    final ColorScheme colors = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 40, horizontal: 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(icon, size: 42, color: colors.onSurfaceVariant),
          const SizedBox(height: 12),
          Text(
            title,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w800,
              color: colors.onSurface,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            subtitle,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 12,
              height: 1.5,
              color: colors.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

/// سطر توضيحي تحت الأرقام.
class OraNote extends StatelessWidget {
  const OraNote(this.text, {super.key, this.icon = AppIcons.info, this.color});

  final String text;
  final IconData icon;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final ColorScheme colors = Theme.of(context).colorScheme;
    final Color tone = color ?? colors.onSurfaceVariant;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Icon(icon, size: 14, color: tone),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            text,
            style: TextStyle(fontSize: 11.5, height: 1.5, color: tone),
          ),
        ),
      ],
    );
  }
}

/// شيت من تحت بزوايا مستديرة من فوق.
Future<T?> showOraSheet<T>(
  BuildContext context, {
  required WidgetBuilder builder,
  bool isScrollControlled = true,
}) {
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: isScrollControlled,
    showDragHandle: true,
    backgroundColor: Theme.of(context).colorScheme.surfaceContainerLow,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(kOraCardRadius)),
    ),
    builder: (BuildContext sheetContext) => Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(sheetContext).viewInsets.bottom,
      ),
      child: builder(sheetContext),
    ),
  );
}

/// خانة نص عربية بزوايا مستديرة.
class OraField extends StatelessWidget {
  const OraField({
    super.key,
    required this.controller,
    required this.label,
    this.keyboardType,
    this.hint,
    this.prefix,
    this.onChanged,
  });

  final TextEditingController controller;
  final String label;
  final TextInputType? keyboardType;
  final String? hint;
  final String? prefix;
  final ValueChanged<String>? onChanged;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: TextField(
        controller: controller,
        keyboardType: keyboardType,
        onChanged: onChanged,
        textDirection: TextDirection.rtl,
        decoration: InputDecoration(
          labelText: label,
          hintText: hint,
          prefixText: prefix,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(kOraTileRadius),
          ),
        ),
      ),
    );
  }
}

/// زر أساسي بعرض الشاشة.
class OraPrimaryButton extends StatelessWidget {
  const OraPrimaryButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      child: FilledButton.icon(
        onPressed: onPressed,
        icon: Icon(icon ?? AppIcons.checkCircle, size: 18),
        label: Text(label),
        style: FilledButton.styleFrom(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(kOraTileRadius),
          ),
          padding: const EdgeInsets.symmetric(vertical: 14),
        ),
      ),
    );
  }
}
