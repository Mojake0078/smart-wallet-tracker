// الأساس المشترك بين النسخ التلاتة: الألوان والثيم والقطع الصغيرة اللي
// بتتكرر في الشاشتين (شريط تقدّم، خانة تصنيف، عنوان قسم، شريط سفلي).
//
// كل نسخة بتبني هيكلها بنفسها — اللي هنا حاجات على مستوى الذرّة بس، عشان
// الفرق بين النسخ يبان في الترتيب مش في تفاصيل الأزرار.
import 'package:flutter/material.dart';

import '../app_icons.dart';
import '../app_theme.dart';
import '../categories.dart';

/// لوحة ألوان نسخة واحدة، في وضع واحد.
@immutable
class VariantPalette {
  const VariantPalette({
    required this.dark,
    required this.background,
    required this.surface,
    required this.surfaceAlt,
    required this.primary,
    required this.onPrimary,
    required this.heroInk,
    required this.heroTop,
    required this.heroBottom,
    required this.ink,
    required this.inkSoft,
    required this.line,
    required this.chip,
  });

  final bool dark;
  final Color background;
  final Color surface;
  final Color surfaceAlt;
  final Color primary;
  final Color onPrimary;

  /// لون النص فوق بلوك الهيرو (التدرّج). مش `onPrimary`، لأن `onPrimary`
  /// بيتبع لون الهوية: في الوضع الغامق الهوية فاتحة والنص فوقها غامق، بينما
  /// تدرّج الهيرو غامق في الوضعين فالنص فوقه لازم يفضل فاتح.
  final Color heroInk;

  final Color heroTop;
  final Color heroBottom;
  final Color ink;
  final Color inkSoft;
  final Color line;
  final Color chip;

  Brightness get brightness => dark ? Brightness.dark : Brightness.light;
}

/// نسخة ١ و٢: هوية محمد الخضرا (#10B981) — نفس أخضر التطبيق، فاتح وغامق.
const VariantPalette kV1Light = VariantPalette(
  dark: false,
  background: Color(0xFFF8FAFC),
  surface: Color(0xFFFFFFFF),
  surfaceAlt: Color(0xFFEEF2F6),
  primary: Color(0xFF10B981),
  onPrimary: Color(0xFFFFFFFF),
  heroInk: Color(0xFFFFFFFF),
  heroTop: Color(0xFF12A97B),
  heroBottom: Color(0xFF0A7A5C),
  ink: Color(0xFF0F172A),
  inkSoft: Color(0xFF52606D),
  line: Color(0xFFE2E8F0),
  chip: Color(0xFFF1F5F9),
);

const VariantPalette kV1Dark = VariantPalette(
  dark: true,
  background: Color(0xFF0B1315),
  surface: Color(0xFF132024),
  surfaceAlt: Color(0xFF18292E),
  primary: Color(0xFF34D399),
  onPrimary: Color(0xFF04150F),
  heroInk: Color(0xFFEAF7F1),
  heroTop: Color(0xFF12513F),
  heroBottom: Color(0xFF0B2F27),
  ink: Color(0xFFE9F1EF),
  inkSoft: Color(0xFF9CAAB0),
  line: Color(0xFF23343A),
  chip: Color(0xFF18292E),
);

/// نسخة ٢: نفس الهيكل بأزرق ORA. الأزرق اختيار مني (درجة أزرق واحدة
/// مظبوطة للتباين)، مش أصل من عندهم.
const VariantPalette kV2Light = VariantPalette(
  dark: false,
  background: Color(0xFFF6F8FC),
  surface: Color(0xFFFFFFFF),
  surfaceAlt: Color(0xFFEDF1F8),
  primary: Color(0xFF2563EB),
  onPrimary: Color(0xFFFFFFFF),
  heroInk: Color(0xFFFFFFFF),
  heroTop: Color(0xFF2F6BF0),
  heroBottom: Color(0xFF1A3FA8),
  ink: Color(0xFF0B1B3A),
  inkSoft: Color(0xFF5A6B85),
  line: Color(0xFFE1E7F2),
  chip: Color(0xFFEFF3FB),
);

const VariantPalette kV2Dark = VariantPalette(
  dark: true,
  background: Color(0xFF0A0F1C),
  surface: Color(0xFF131A2A),
  surfaceAlt: Color(0xFF182033),
  primary: Color(0xFF7BA6FF),
  onPrimary: Color(0xFF06122B),
  heroInk: Color(0xFFEAF0FF),
  heroTop: Color(0xFF22407F),
  heroBottom: Color(0xFF14265A),
  ink: Color(0xFFE8EEF9),
  inkSoft: Color(0xFF9AA8C0),
  line: Color(0xFF232C42),
  chip: Color(0xFF1A2234),
);

/// نسخة ٣: تصميمي — ورق فاتح هادي وأخضر غامق للقراية، من غير تدرّج كبير.
/// (الأخضر الغامق مش بني، ومفيش أي زاوية حادة.)
const VariantPalette kV3Light = VariantPalette(
  dark: false,
  background: Color(0xFFF7F8F7),
  surface: Color(0xFFFFFFFF),
  surfaceAlt: Color(0xFFEFF3F0),
  primary: Color(0xFF0E7C66),
  onPrimary: Color(0xFFFFFFFF),
  heroInk: Color(0xFFFFFFFF),
  heroTop: Color(0xFF0E7C66),
  heroBottom: Color(0xFF0B5F4E),
  ink: Color(0xFF101413),
  inkSoft: Color(0xFF5A625E),
  line: Color(0xFFE3E7E4),
  chip: Color(0xFFEDF1EE),
);

const VariantPalette kV3Dark = VariantPalette(
  dark: true,
  background: Color(0xFF0C100F),
  surface: Color(0xFF141A18),
  surfaceAlt: Color(0xFF1A2320),
  primary: Color(0xFF4ADE9E),
  onPrimary: Color(0xFF04150F),
  heroInk: Color(0xFFECF1EE),
  heroTop: Color(0xFF155B4B),
  heroBottom: Color(0xFF0D3A30),
  ink: Color(0xFFECF1EE),
  inkSoft: Color(0xFF9BAAA3),
  line: Color(0xFF232C29),
  chip: Color(0xFF1A2320),
);

/// ثيم النسخة: ثيم التطبيق نفسه (نفس الخط ومقاسات Material 3) واللي بيتغيّر
/// فيه لون الهوية والخلفية والكارت.
ThemeData variantTheme(VariantPalette palette) {
  final ThemeData base = palette.dark ? AppTheme.dark() : AppTheme.light();
  final ColorScheme scheme = base.colorScheme.copyWith(
    brightness: palette.brightness,
    primary: palette.primary,
    onPrimary: palette.onPrimary,
    surface: palette.background,
    surfaceContainerLow: palette.surface,
    outlineVariant: palette.line,
  );
  return base.copyWith(
    colorScheme: scheme,
    scaffoldBackgroundColor: palette.background,
  );
}

/// شريط تقدّم مدوّر. [value] من 0 لـ1.
class VariantProgress extends StatelessWidget {
  const VariantProgress({
    super.key,
    required this.value,
    required this.track,
    required this.fill,
    this.height = 9,
  });

  final double value;
  final Color track;
  final Color fill;
  final double height;

  @override
  Widget build(BuildContext context) {
    final double fraction = value.isNaN ? 0 : value.clamp(0.0, 1.0);
    return ClipRRect(
      borderRadius: BorderRadius.circular(height),
      child: SizedBox(
        height: height,
        child: Stack(
          children: <Widget>[
            Positioned.fill(child: ColoredBox(color: track)),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: FractionallySizedBox(
                widthFactor: fraction,
                child: SizedBox(
                  height: height,
                  child: ColoredBox(color: fill),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// خانة التصنيف: نفس أيقونة ولون التصنيف اللي في باقي التطبيق.
class CategoryAvatar extends StatelessWidget {
  const CategoryAvatar({super.key, required this.category, this.size = 38});

  final AppCategory category;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: category.color.withOpacity(0.14),
        borderRadius: BorderRadius.circular(size * 0.34),
      ),
      child: Icon(category.icon, size: size * 0.52, color: category.color),
    );
  }
}

/// عنوان قسم، ومعاه فعل على الشمال لو فيه.
class SectionHeader extends StatelessWidget {
  const SectionHeader({
    super.key,
    required this.title,
    required this.palette,
    this.action,
    this.actionIcon,
  });

  final String title;
  final VariantPalette palette;
  final String? action;
  final IconData? actionIcon;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(16, 6, 16, 10),
      child: Row(
        children: <Widget>[
          Text(
            title,
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: palette.ink,
            ),
          ),
          const Spacer(),
          if (action != null)
            Row(
              children: <Widget>[
                Text(
                  action!,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: palette.primary,
                  ),
                ),
                if (actionIcon != null) ...<Widget>[
                  const SizedBox(width: 2),
                  Icon(actionIcon, size: 14, color: palette.primary),
                ],
              ],
            ),
        ],
      ),
    );
  }
}

/// خط فاصل بشعرة واحدة.
class Hairline extends StatelessWidget {
  const Hairline({super.key, required this.color, this.indent = 0});

  final Color color;
  final double indent;

  @override
  Widget build(BuildContext context) => Padding(
        padding: EdgeInsetsDirectional.only(start: indent),
        child: Container(height: 1, color: color),
      );
}

/// الشريط السفلي بنفس تبويبات التطبيق التلاتة، وفعل مرتفع في النص.
///
/// الفعل المرتفع بياخد خانة رابعة، لأن التطبيق عنده تلات تبويبات بس: معنى
/// كده إن الفعل مش في النص بالظبط — وده واحد من تكاليف هيكل ORA على تطبيق
/// بتلات تبويبات.
class RaisedCenterBar extends StatelessWidget {
  const RaisedCenterBar({
    super.key,
    required this.palette,
    required this.selected,
    this.onAdd,
  });

  final VariantPalette palette;
  final int selected;

  /// الفعل المرتفع في النص. null يعني الشريط للعرض بس.
  final VoidCallback? onAdd;

  @override
  Widget build(BuildContext context) {
    final List<({IconData icon, String label})> tabs =
        <({IconData icon, String label})>[
      (icon: AppIcons.house, label: 'الرئيسية'),
      (icon: AppIcons.chartLineUp, label: 'التحليلات'),
      (icon: AppIcons.gearSix, label: 'الإعدادات'),
    ];
    final List<Widget> cells = <Widget>[];
    for (int i = 0; i < tabs.length; i++) {
      cells.add(Expanded(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: <Widget>[
            Icon(
              tabs[i].icon,
              size: 21,
              color: i == selected ? palette.primary : palette.inkSoft,
            ),
            const SizedBox(height: 3),
            Text(
              tabs[i].label,
              style: TextStyle(
                fontSize: 10,
                fontWeight: i == selected ? FontWeight.w700 : FontWeight.w500,
                color: i == selected ? palette.primary : palette.inkSoft,
              ),
            ),
          ],
        ),
      ));
      // الفعل المرتفع بعد التبويب التاني: التبويبين الأولانيين على اليمين،
      // والفعل، وبعده التبويب التالت.
      if (i == 1) {
        cells.add(SizedBox(
          width: 66,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[
              GestureDetector(
                onTap: onAdd,
                child: Container(
                  width: 52,
                  height: 52,
                  decoration: BoxDecoration(
                    color: palette.primary,
                    shape: BoxShape.circle,
                    boxShadow: <BoxShadow>[
                      BoxShadow(
                        color: palette.primary.withOpacity(0.34),
                        blurRadius: 14,
                        offset: const Offset(0, 6),
                      ),
                    ],
                  ),
                  child: Icon(Icons.add, size: 26, color: palette.onPrimary),
                ),
              ),
            ],
          ),
        ));
      }
    }

    return SizedBox(
      height: 82,
      child: Stack(
        alignment: Alignment.topCenter,
        children: <Widget>[
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: Container(
              height: 68,
              decoration: BoxDecoration(
                color: palette.surface,
                borderRadius:
                    const BorderRadius.vertical(top: Radius.circular(24)),
                boxShadow: <BoxShadow>[
                  BoxShadow(
                    color: Colors.black.withOpacity(palette.dark ? 0.42 : 0.06),
                    blurRadius: 18,
                    offset: const Offset(0, -4),
                  ),
                ],
              ),
              child: Row(children: cells),
            ),
          ),
        ],
      ),
    );
  }
}
