// مكوّنات صغيرة بتتشارك بين شاشات المسار.
//
// كلها من نفس مكوّنات التطبيق (AppColors، الأيقونات، خط المبالغ)، عشان الشاشات
// الجديدة ما تبانش من تطبيق تاني.
library;

import 'package:flutter/material.dart';

import '../../app_colors.dart';
import '../../app_icons.dart';

/// عنوان قسم جوه شاشة.
class OraSectionTitle extends StatelessWidget {
  const OraSectionTitle(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(4, 18, 4, 8),
        child: Text(
          text,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: AppColors.secondaryText(context),
          ),
        ),
      );
}

/// كارت بحواف مدوّرة زي باقي التطبيق.
class OraCard extends StatelessWidget {
  const OraCard({super.key, required this.child, this.padding});

  final Widget child;
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) => Material(
        // Material مش Container: الصفوف اللي جوه الكارت (ListTile) بترسم
        // خلفيتها ودوساتها على أقرب Material، ولو الكارت DecoratedBox الدوسة
        // بتختفي. وده كمان اللي بيخلي الحواف المدوّرة تقص اللي جواها.
        color: Theme.of(context).colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(20),
        clipBehavior: Clip.antiAlias,
        child: Padding(
          padding: padding ?? const EdgeInsets.all(16),
          child: child,
        ),
      );
}

/// سبب مكتوب، مش رقم مخمّن: صندوق كهرماني بيقول للمستخدم إيه اللي ناقص وليه.
class OraReasonBox extends StatelessWidget {
  const OraReasonBox(this.text, {super.key, this.tone = OraReasonTone.note});

  final String text;
  final OraReasonTone tone;

  @override
  Widget build(BuildContext context) {
    final bool dark = Theme.of(context).brightness == Brightness.dark;
    final Color accent = switch (tone) {
      // الملاحظة معلومة مش تحذير. الأصفر بيقول «خد بالك»، والكلام هنا
      // بيوصف إزاي الملف اتقرا — فبياخد لون النص الثانوي وخلاص.
      OraReasonTone.note => Theme.of(context).textTheme.bodySmall?.color ??
          Theme.of(context).hintColor,
      OraReasonTone.problem => dark ? const Color(0xFFF87171) : const Color(0xFFB91C1C),
    };
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: accent.withValues(alpha: dark ? 0.14 : 0.08),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Icon(
            tone == OraReasonTone.problem ? AppIcons.warning : AppIcons.info,
            size: 16,
            color: accent,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: TextStyle(fontSize: 12, height: 1.5, color: accent),
            ),
          ),
        ],
      ),
    );
  }
}

enum OraReasonTone { note, problem }

/// سطر «اسم: قيمة» جوه كارت.
class OraFactRow extends StatelessWidget {
  const OraFactRow(this.label, this.value, {super.key, this.valueColor});

  final String label;
  final String value;
  final Color? valueColor;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                color: AppColors.secondaryText(context),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                value,
                textAlign: TextAlign.start,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: valueColor,
                ),
              ),
            ),
          ],
        ),
      );
}
