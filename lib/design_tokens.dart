// توكنز نظام التصميم الشامل 2.0.0: مصدر واحد للمسافات والزوايا والألوان
// الدلالية في الثيمات الثلاثة. الشاشات تقرا من هنا أو من ColorScheme،
// ومفيش لون جديد يتكتب جوه شاشة.
import 'package:flutter/material.dart';

import 'money_format.dart';

/// مسافات النظام: 4/8/12/16/20/24/32.
class AppSpace {
  AppSpace._();
  static const double xs = 4;
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 20;
  static const double xxl = 24;
  static const double xxxl = 32;

  /// حشوة الشاشة الأفقية على الموبايل.
  static const double screen = 20;
}

/// زوايا النظام: بطل 28، كارت 24، صف 20، أيقونة 14، شريحة كبسولة.
class AppRadius {
  AppRadius._();
  static const double hero = 28;
  static const double card = 24;
  static const double row = 20;
  static const double iconTile = 14;
  static const double pill = 999;
}

/// ألوان دلالية لكل ثيم، فوق ColorScheme: البطل والمراجعة والدهبي والرسم.
@immutable
class DesignTokens extends ThemeExtension<DesignTokens> {
  const DesignTokens({
    required this.hero,
    required this.heroEnd,
    required this.onHero,
    required this.onHeroMuted,
    required this.onHeroGold,
    required this.onHeroIncome,
    required this.onHeroExpense,
    required this.gold,
    required this.goldDecorative,
    required this.reviewSurface,
    required this.reviewBorder,
    required this.chartIncome,
    required this.chartExpense,
    required this.chartGrid,
    required this.warning,
  });

  final Color hero;
  final Color heroEnd;
  final Color onHero;
  final Color onHeroMuted;

  /// درجات فاتحة فوق البطل بس: الدهبي الغامق #856927 فوق التدرج الأخضر
  /// تباينه 1.05–2.25:1، فالنص والأيقونة فوق البطل بياخدوا الدرجات دي
  /// المقاسة فوق طرفي التدرج في الثيمات الثلاثة (≥4.5:1، اختبار التوكنز).
  final Color onHeroGold;
  final Color onHeroIncome;
  final Color onHeroExpense;

  /// دهبي النص والأيقونة: مقاس التباين في كل ثيم.
  final Color gold;

  /// دهبي المساحات الزخرفية الكبيرة بس، مش نص.
  final Color goldDecorative;
  final Color reviewSurface;
  final Color reviewBorder;
  final Color chartIncome;
  final Color chartExpense;
  final Color chartGrid;
  final Color warning;

  /// فاتح دافئ: عاجي #F7F3EC، بطل أخضر عميق #173F35،
  /// دهبي نص #856927 (4.69:1 على الخلفية، 5.10:1 على السطح).
  static const DesignTokens light = DesignTokens(
    hero: Color(0xFF173F35),
    heroEnd: Color(0xFF0C5F57),
    onHero: Color(0xFFF7F3EC),
    onHeroMuted: Color(0xFFD7E8DE),
    onHeroGold: Color(0xFFFDE68A),
    onHeroIncome: Color(0xFFA7F3D0),
    onHeroExpense: Color(0xFFFECACA),
    gold: Color(0xFF856927),
    goldDecorative: Color(0xFFC49A3A),
    reviewSurface: Color(0xFFFFF6E0),
    reviewBorder: Color(0xFF856927),
    chartIncome: Color(0xFF0B7C56),
    chartExpense: Color(0xFFB91C1C),
    chartGrid: Color(0xFFE3DAC8),
    warning: Color(0xFF856927),
  );

  /// غامق تحليلي: خلفية #0B1315، أسطح #101C1F/#132024، أخضر بيانات #34D399.
  static const DesignTokens dark = DesignTokens(
    hero: Color(0xFF132024),
    heroEnd: Color(0xFF173F35),
    onHero: Color(0xFFE8F1EE),
    onHeroMuted: Color(0xFFD7E8DE),
    onHeroGold: Color(0xFFFDE68A),
    onHeroIncome: Color(0xFFA7F3D0),
    onHeroExpense: Color(0xFFFECACA),
    gold: Color(0xFFECC448),
    goldDecorative: Color(0xFFC49A3A),
    reviewSurface: Color(0xFF2A2413),
    reviewBorder: Color(0xFFECC448),
    chartIncome: Color(0xFF34D399),
    chartExpense: Color(0xFFF87171),
    chartGrid: Color(0xFF21413B),
    warning: Color(0xFFECC448),
  );

  /// كحلي ليلي: قيم NavyPalette الحالية كما هي، دهبي #ECC448 للمختار والمفتاحي.
  static const DesignTokens navy = DesignTokens(
    hero: Color(0xFF1C2E44),
    heroEnd: Color(0xFF121B2A),
    onHero: Color(0xFFEEF3F9),
    onHeroMuted: Color(0xFFB9CBE8),
    onHeroGold: Color(0xFFFDE68A),
    onHeroIncome: Color(0xFFA7F3D0),
    onHeroExpense: Color(0xFFFECACA),
    gold: Color(0xFFECC448),
    goldDecorative: Color(0xFFC49A3A),
    reviewSurface: Color(0xFF263240),
    reviewBorder: Color(0xFFECC448),
    chartIncome: Color(0xFF73D094),
    chartExpense: Color(0xFFF87171),
    chartGrid: Color(0xFF334962),
    warning: Color(0xFFECC448),
  );

  static DesignTokens of(BuildContext context) =>
      Theme.of(context).extension<DesignTokens>() ??
      (Theme.of(context).brightness == Brightness.dark ? dark : light);

  @override
  DesignTokens copyWith({
    Color? hero,
    Color? heroEnd,
    Color? onHero,
    Color? onHeroMuted,
    Color? onHeroGold,
    Color? onHeroIncome,
    Color? onHeroExpense,
    Color? gold,
    Color? goldDecorative,
    Color? reviewSurface,
    Color? reviewBorder,
    Color? chartIncome,
    Color? chartExpense,
    Color? chartGrid,
    Color? warning,
  }) {
    return DesignTokens(
      hero: hero ?? this.hero,
      heroEnd: heroEnd ?? this.heroEnd,
      onHero: onHero ?? this.onHero,
      onHeroMuted: onHeroMuted ?? this.onHeroMuted,
      onHeroGold: onHeroGold ?? this.onHeroGold,
      onHeroIncome: onHeroIncome ?? this.onHeroIncome,
      onHeroExpense: onHeroExpense ?? this.onHeroExpense,
      gold: gold ?? this.gold,
      goldDecorative: goldDecorative ?? this.goldDecorative,
      reviewSurface: reviewSurface ?? this.reviewSurface,
      reviewBorder: reviewBorder ?? this.reviewBorder,
      chartIncome: chartIncome ?? this.chartIncome,
      chartExpense: chartExpense ?? this.chartExpense,
      chartGrid: chartGrid ?? this.chartGrid,
      warning: warning ?? this.warning,
    );
  }

  @override
  DesignTokens lerp(ThemeExtension<DesignTokens>? other, double t) {
    if (other is! DesignTokens) return this;
    Color c(Color a, Color b) => Color.lerp(a, b, t) ?? a;
    return DesignTokens(
      hero: c(hero, other.hero),
      heroEnd: c(heroEnd, other.heroEnd),
      onHero: c(onHero, other.onHero),
      onHeroMuted: c(onHeroMuted, other.onHeroMuted),
      onHeroGold: c(onHeroGold, other.onHeroGold),
      onHeroIncome: c(onHeroIncome, other.onHeroIncome),
      onHeroExpense: c(onHeroExpense, other.onHeroExpense),
      gold: c(gold, other.gold),
      goldDecorative: c(goldDecorative, other.goldDecorative),
      reviewSurface: c(reviewSurface, other.reviewSurface),
      reviewBorder: c(reviewBorder, other.reviewBorder),
      chartIncome: c(chartIncome, other.chartIncome),
      chartExpense: c(chartExpense, other.chartExpense),
      chartGrid: c(chartGrid, other.chartGrid),
      warning: c(warning, other.warning),
    );
  }
}

/// عنوان قسم موحد: 18 SemiBold، وإجراء اختياري «عرض الكل» بهدف لمس 48.
class SectionHeader extends StatelessWidget {
  const SectionHeader({super.key, required this.title, this.actionLabel, this.onAction});

  final String title;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: <Widget>[
        Expanded(
          child: Text(
            title,
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
          ),
        ),
        if (actionLabel != null && onAction != null)
          TextButton(
            onPressed: onAction,
            style: TextButton.styleFrom(
              minimumSize: const Size(48, 48),
              foregroundColor: DesignTokens.of(context).gold,
            ),
            child: Text(actionLabel!),
          ),
      ],
    );
  }
}

/// سطح البطل في الصور المرجعية: تدرج عميق وخط بياني ذهبي/أخضر خفيف
/// ورا الرقم، من غير ما يزاحم النص. الزخرفة IgnorePointer دايمًا.
class DesignHeroShell extends StatelessWidget {
  const DesignHeroShell({super.key, required this.child, this.padding = const EdgeInsets.all(20)});
  final Widget child;
  final EdgeInsets padding;
  @override
  Widget build(BuildContext context) {
    final DesignTokens tokens = DesignTokens.of(context);
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(colors: <Color>[tokens.hero, tokens.heroEnd], begin: Alignment.topRight, end: Alignment.bottomLeft),
        borderRadius: BorderRadius.circular(AppRadius.hero),
        boxShadow: <BoxShadow>[BoxShadow(color: tokens.hero.withValues(alpha: 0.32), blurRadius: 20, offset: const Offset(0, 10))],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(AppRadius.hero),
        child: Stack(children: <Widget>[
          Positioned.fill(child: IgnorePointer(child: CustomPaint(painter: _HeroLinePainter(tokens.onHeroGold, tokens.onHeroIncome)))),
          Padding(padding: padding, child: child),
        ]),
      ),
    );
  }
}

class _HeroLinePainter extends CustomPainter {
  _HeroLinePainter(this.gold, this.green);
  final Color gold;
  final Color green;
  @override
  void paint(Canvas canvas, Size size) {
    void line(List<double> ys, Color color, double alpha) {
      final Path path = Path();
      for (int i = 0; i < ys.length; i++) {
        final double x = size.width * i / (ys.length - 1);
        final double y = size.height * ys[i];
        if (i == 0) { path.moveTo(x, y); } else {
          final double px = size.width * (i - 1) / (ys.length - 1);
          final double py = size.height * ys[i - 1];
          path.quadraticBezierTo(px, py, (px + x) / 2, (py + y) / 2);
        }
      }
      canvas.drawPath(path, Paint()..color = color.withValues(alpha: alpha)..style = PaintingStyle.stroke..strokeWidth = 1.6);
      final Path fill = Path.from(path)..lineTo(size.width, size.height)..lineTo(0, size.height)..close();
      canvas.drawPath(fill, Paint()..color = color.withValues(alpha: alpha * 0.35));
    }
    line(<double>[0.78, 0.62, 0.72, 0.48, 0.58, 0.34, 0.44], green, 0.28);
    line(<double>[0.88, 0.74, 0.82, 0.60, 0.70, 0.50, 0.58], gold, 0.20);
  }
  @override
  bool shouldRepaint(_HeroLinePainter old) => old.gold != gold || old.green != green;
}

/// بطاقة رقم صغيرة جنب أختها (دخل/مصروف) زي الصور: أيقونة دائرية،
/// عنوان صغير، رقم كبير ملوّن، وخط زخرفي خفيف تحت.
class DesignStatCard extends StatelessWidget {
  const DesignStatCard({super.key, required this.label, required this.value, required this.icon, required this.color, this.valueKey});
  final String label;
  final String value;
  final IconData icon;
  final Color color;
  final Key? valueKey;
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: Border.all(color: Theme.of(context).colorScheme.outlineVariant),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: <Widget>[
        Row(children: <Widget>[
          Expanded(child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.onSurfaceVariant))),
          Container(width: 30, height: 30, decoration: BoxDecoration(color: color.withValues(alpha: 0.14), shape: BoxShape.circle), child: Icon(icon, size: 16, color: color)),
        ]),
        const SizedBox(height: 6),
        FittedBox(fit: BoxFit.scaleDown, alignment: AlignmentDirectional.centerStart,
          child: MoneyText(value, key: valueKey, textDirection: TextDirection.ltr, style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800, color: color))),
        const SizedBox(height: 8),
        SizedBox(height: 14, width: double.infinity, child: CustomPaint(painter: _SparkPainter(color))),
      ]),
    );
  }
}

class _SparkPainter extends CustomPainter {
  _SparkPainter(this.color);
  final Color color;
  @override
  void paint(Canvas canvas, Size size) {
    final List<double> ys = <double>[0.8, 0.55, 0.7, 0.35, 0.5, 0.2];
    final Path path = Path();
    for (int i = 0; i < ys.length; i++) {
      final double x = size.width * i / (ys.length - 1);
      final double y = size.height * ys[i];
      if (i == 0) { path.moveTo(x, y); } else { path.lineTo(x, y); }
    }
    canvas.drawPath(path, Paint()..color = color.withValues(alpha: 0.55)..style = PaintingStyle.stroke..strokeWidth = 1.6);
  }
  @override
  bool shouldRepaint(_SparkPainter old) => old.color != color;
}

/// رسم أعمدة/خط بسيط لشاشة التحليلات: قيم حقيقية من الشاشة،
/// وقمة معلّمة بنقطة، وبديل نصي لقارئ الشاشة من المستدعي.
class DesignLineChart extends StatelessWidget {
  const DesignLineChart({super.key, required this.values, required this.color, this.height = 150});
  final List<double> values;
  final Color color;
  final double height;
  @override
  Widget build(BuildContext context) {
    return SizedBox(height: height, width: double.infinity,
      child: CustomPaint(painter: _LineChartPainter(values, color, DesignTokens.of(context).chartGrid)));
  }
}

class _LineChartPainter extends CustomPainter {
  _LineChartPainter(this.values, this.color, this.grid);
  final List<double> values;
  final Color color;
  final Color grid;
  @override
  void paint(Canvas canvas, Size size) {
    final Paint gridPaint = Paint()..color = grid.withValues(alpha: 0.7)..strokeWidth = 1;
    for (int i = 0; i < 4; i++) {
      final double y = size.height * i / 3;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
    }
    if (values.isEmpty) return;
    final double maxV = values.reduce((double a, double b) => a > b ? a : b);
    final double denom = maxV <= 0 ? 1 : maxV;
    final List<Offset> pts = <Offset>[
      for (int i = 0; i < values.length; i++)
        Offset(values.length == 1 ? size.width / 2 : size.width * i / (values.length - 1),
            size.height - 8 - (size.height - 20) * (values[i] / denom)),
    ];
    final Path path = Path()..moveTo(pts.first.dx, pts.first.dy);
    for (int i = 1; i < pts.length; i++) {
      final Offset prev = pts[i - 1];
      final Offset pt = pts[i];
      path.quadraticBezierTo(prev.dx, prev.dy, (prev.dx + pt.dx) / 2, (prev.dy + pt.dy) / 2);
    }
    path.lineTo(pts.last.dx, pts.last.dy);
    final Path fill = Path.from(path)..lineTo(size.width, size.height)..lineTo(0, size.height)..close();
    canvas.drawPath(fill, Paint()..color = color.withValues(alpha: 0.22));
    canvas.drawPath(path, Paint()..color = color..style = PaintingStyle.stroke..strokeWidth = 2.4..strokeCap = StrokeCap.round);
    int peak = 0;
    for (int i = 1; i < values.length; i++) { if (values[i] > values[peak]) peak = i; }
    if (maxV > 0) {
      canvas.drawCircle(pts[peak], 5, Paint()..color = color);
      canvas.drawCircle(pts[peak], 5, Paint()..color = Colors.white..style = PaintingStyle.stroke..strokeWidth = 2);
    }
  }
  @override
  bool shouldRepaint(_LineChartPainter old) => old.values != values || old.color != color;
}
