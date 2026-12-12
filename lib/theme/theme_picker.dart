// اختيار الثيم جوه الإعدادات: أربع بطاقات، كل واحدة بتعرض ألوانها الحقيقية.
//
// الاختيار بيغيّر التطبيق كله من فوق (MaterialApp + AppThemeScope)، فالشاشة
// دي مش بتعمل أي حاجة غير إنها تنادي onChanged.
import 'package:flutter/material.dart';

import 'app_theme_tokens.dart';
import 'theme_registry.dart';

class ThemePicker extends StatelessWidget {
  const ThemePicker({
    super.key,
    required this.selected,
    required this.onChanged,
    required this.brightness,
  });

  final AppThemeId selected;
  final ValueChanged<AppThemeId> onChanged;
  final Brightness brightness;

  @override
  Widget build(BuildContext context) {
    final AppThemeTokens current = context.tokens;
    return Column(
      children: <Widget>[
        for (final ThemePickerEntry entry in themePickerEntries(brightness))
          _ThemeTile(
            // مفتاح لكل ثيم: اختبار الجهاز بيدوس عليه بالاسم، ومحتاجش
            // يخمّن مكانه في الشجرة.
            key: Key('theme-tile-${entry.id.name}'),
            entry: entry,
            tokens: tokensFor(entry.id, brightness),
            selected: entry.id == selected,
            current: current,
            onTap: () => onChanged(entry.id),
          ),
      ],
    );
  }
}

class _ThemeTile extends StatelessWidget {
  const _ThemeTile({
    super.key,
    required this.entry,
    required this.tokens,
    required this.selected,
    required this.current,
    required this.onTap,
  });

  final ThemePickerEntry entry;
  final AppThemeTokens tokens;
  final bool selected;
  final AppThemeTokens current;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(
          children: <Widget>[
            _Swatches(tokens: tokens),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(entry.nameAr,
                      style: current.text(current.type.row, current.colours.text)),
                  const SizedBox(height: 2),
                  Text(tokens.suitsAr,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: current.text(current.type.meta, current.colours.muted)),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Icon(
              selected ? Icons.check_circle : Icons.circle_outlined,
              size: 22,
              color: selected ? current.colours.primary : current.colours.muted,
            ),
          ],
        ),
      ),
    );
  }
}

/// ثلاث دوائر: الخلفية، الأساسي، ووجه الكارت. من غير صور ولا أصول.
class _Swatches extends StatelessWidget {
  const _Swatches({required this.tokens});

  final AppThemeTokens tokens;

  @override
  Widget build(BuildContext context) {
    Widget dot(Color colour) => Container(
          width: 16,
          height: 16,
          decoration: BoxDecoration(
            color: colour,
            shape: BoxShape.circle,
            border: Border.all(color: tokens.colours.border, width: 1),
          ),
        );
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        dot(tokens.colours.cardFace),
        Transform.translate(offset: const Offset(-4, 0), child: dot(tokens.colours.primary)),
        Transform.translate(offset: const Offset(-8, 0), child: dot(tokens.colours.bg)),
      ],
    );
  }
}
