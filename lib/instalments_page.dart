// شاشات الاشتراكات والأقساط، من مواصفة صاحب المشروع المعتمدة (نسخة ١٣ ديسمبر).
//
// القواعد اللي الشاشات مبنية عليها في instalments.dart. اللي المواصفة سايباه
// مفتوح (قسم ٨) مبيتقررش هنا: الشاشات بتعرض الحالة المرسومة بس، واللي مش
// مرسوم بيتقال صريح في مكانه.
import 'package:flutter/material.dart';

import 'app_icons.dart';
import 'arabic_plural.dart';
import 'categories.dart';
import 'design_tokens.dart';
import 'instalment_provider_picker.dart';
import 'instalment_providers.dart';
import 'instalments.dart';
import 'money_format.dart';

/// ألوان شاشة الأقساط، مقروءة من الثيم الحالي مش من بالتة ثابتة.
///
/// قبل 2.0.1 كانت الشاشة شايلة بالتة غامقة ثابتة (نفس درجات المواصفة)،
/// فكانت بتفضل غامقة حتى في الثيم الفاتح. دلوقتي [apply] بيقرا اللون من
/// ColorScheme وتوكنز التصميم، والشاشة بتنديها في أول build — فالشكل واحد
/// والتلاتة بيغيّروا اللون بس.
///
/// ليه مش getter بياخد context؟ لأن الشاشة فيها ~١٥٠ استخدام للألوان جوه
/// تعبيرات const، وأي حل بياخد context كان هيحوّل معظمها لغير const. الحل
/// هنا بيحدّث القيم مرة واحدة في أعلى الشجرة، وكل استخدام تحتيه بيقرا
/// القيمة المحدّثة.
class InstTokens {
  InstTokens._();

  /// خلفية الشاشة.
  static Color bg = const Color(0xFF0B1315);

  /// سطح الكارت.
  static Color surface = const Color(0xFF132024);

  /// سطح أغمق درجة.
  static Color surfaceAlt = const Color(0xFF0F1B1E);

  /// الحدود والفواصل.
  static Color border = const Color(0xFF1E2E33);

  /// لون الحركة.
  static Color green = const Color(0xFF10B981);

  /// أخضر غامق للتدرّج.
  static Color greenDeep = const Color(0xFF064E3B);

  /// كحلي أخضر للتدرّج.
  static Color teal = const Color(0xFF0F766E);

  /// تدرّج البطل في الثيم الحالي، والنص فوقه.
  static Color hero = const Color(0xFF064E3B);
  static Color heroEnd = const Color(0xFF0F766E);
  static Color onHero = const Color(0xFFF3F6F6);
  static Color onHeroMuted = const Color(0xFFB7C4C2);

  /// النص الأساسي والثانوي والخافت.
  static Color text = const Color(0xFFF3F6F6);
  static Color muted = const Color(0xFF9CA3AF);
  static Color dim = const Color(0xFF6B7280);

  /// خطأ، وتحذير، ومعلومة.
  static Color red = const Color(0xFFEF4444);
  static Color amber = const Color(0xFFF59E0B);
  static Color blue = const Color(0xFF3B82F6);

  /// النص فوق لون الحركة.
  static Color onPrimary = const Color(0xFF04110D);

  /// بيقرا الألوان من الثيم الحالي. بتتنادى في أول build في الشاشات.
  static void apply(BuildContext context) {
    final ColorScheme c = Theme.of(context).colorScheme;
    final DesignTokens d = DesignTokens.of(context);
    final bool dark = c.brightness == Brightness.dark;
    bg = c.surface;
    surface = c.surfaceContainerLow;
    surfaceAlt = c.surfaceContainer;
    border = c.outlineVariant;
    green = c.primary;
    greenDeep = dark ? const Color(0xFF064E3B) : const Color(0xFF0B5B41);
    teal = dark ? const Color(0xFF0F766E) : const Color(0xFF115E59);
    hero = d.hero;
    heroEnd = d.heroEnd;
    onHero = d.onHero;
    onHeroMuted = d.onHeroMuted;
    text = c.onSurface;
    muted = c.onSurfaceVariant;
    dim = c.onSurfaceVariant.withValues(alpha: 0.72);
    red = c.error;
    amber = d.warning;
    blue = dark ? const Color(0xFF7FB2FF) : const Color(0xFF1D4ED8);
    onPrimary = c.onPrimary;
  }
}

/// رقم المبلغ زي المواصفة: فاصلة كل تلات خانات، وخانتين عشريتين بس لو
/// المبلغ فيه كسر. `4,450` · `1,240.50`.
String instAmount(num value) {
  final double v = value.toDouble();
  final bool fraction = (v - v.roundToDouble()).abs() > 0.004;
  return formatMoney(v, withCurrency: false, decimals: fraction);
}

/// المبلغ وبعده «ج.م».
String instEgp(num value) => '${instAmount(value)} ج.م';

/// المبلغ بحجمه، و«ج.م» بـ٥٥٪ منه (قسم ١.٢).
class InstAmount extends StatelessWidget {
  const InstAmount(
    this.value, {
    super.key,
    required this.size,
    this.color,
    this.weight = FontWeight.w700,
    this.suffix = ' ج.م',
  });

  final num value;
  final double size;

  /// لون الرقم؛ فاضي = لون النص الأساسي في الثيم الحالي.
  final Color? color;
  final FontWeight weight;
  final String suffix;

  @override
  Widget build(BuildContext context) {
    final Color ink = color ?? InstTokens.text;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        MoneyText(
          instAmount(value),
          textDirection: TextDirection.ltr,
          style: TextStyle(
            fontSize: size,
            fontWeight: weight,
            color: ink,
            height: 1.35,
          ),
        ),
        Text(
          suffix,
          style: TextStyle(
            fontSize: size * 0.55,
            fontWeight: FontWeight.w600,
            color: ink.withOpacity(0.75),
            height: 1.35,
          ),
        ),
      ],
    );
  }
}

/// علامة الجهة: مربع بحروف، مش لوجو براند (قسم ٢).
class InstMark extends StatelessWidget {
  const InstMark(
    this.letters, {
    super.key,
    required this.color,
    this.size = 42,
  });

  final String letters;
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: color.withOpacity(0.16),
        borderRadius: BorderRadius.circular(size * 0.3),
        border: Border.all(color: color.withOpacity(0.45)),
      ),
      child: Text(
        letters,
        style: TextStyle(
          fontSize: size * 0.32,
          fontWeight: FontWeight.w700,
          color: color,
        ),
      ),
    );
  }
}

/// الشارة الصغيرة (قسم ٢).
class InstPill extends StatelessWidget {
  const InstPill(
    this.label, {
    super.key,
    required this.color,
    this.dot = false,
    this.onGradient = false,
  });

  final String label;
  final Color color;
  final bool dot;
  final bool onGradient;

  @override
  Widget build(BuildContext context) {
    final Color fg = onGradient ? Colors.white : color;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: onGradient
            ? Colors.white.withOpacity(0.18)
            : color.withOpacity(0.12),
        borderRadius: BorderRadius.circular(9),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          if (dot) ...<Widget>[
            Container(
              width: 5,
              height: 5,
              decoration: BoxDecoration(color: fg, shape: BoxShape.circle),
            ),
            const SizedBox(width: 5),
          ],
          Text(
            label,
            style: TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w600,
              color: fg,
            ),
          ),
        ],
      ),
    );
  }
}

/// شريط التقدّم: ٦ بكسل، المسار أبيض ٧٪، والملء بلون الخطة (قسم ١.٣).
class InstProgress extends StatelessWidget {
  const InstProgress({
    super.key,
    required this.value,
    required this.color,
    this.height = 6,
  });

  final double value;
  final Color color;
  final double height;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: height,
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.07),
        borderRadius: BorderRadius.circular(height),
      ),
      child: FractionallySizedBox(
        alignment: AlignmentDirectional.centerStart,
        widthFactor: value.clamp(0.0, 1.0),
        child: Container(
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(height),
          ),
        ),
      ),
    );
  }
}

/// الشريط المكوّن: جزء لكل خطة، عرضه بنسبة قسطها (قسم ٢).
class InstStackedStrip extends StatelessWidget {
  const InstStackedStrip({
    super.key,
    required this.shares,
    required this.colors,
    this.height = 6,
  });

  final List<double> shares;
  final List<Color> colors;
  final double height;

  @override
  Widget build(BuildContext context) {
    if (shares.isEmpty) return const SizedBox.shrink();
    return ClipRRect(
      borderRadius: BorderRadius.circular(4),
      child: SizedBox(
        height: height,
        child: Row(
          children: <Widget>[
            for (int i = 0; i < shares.length; i++)
              Expanded(
                flex: (shares[i] * 1000).round().clamp(1, 1000),
                child: Container(
                  height: height,
                  color: colors[i % colors.length],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// مفتاح تشغيل/إيقاف، ٣٤×٢٠ (قسم ٢).
class InstToggle extends StatelessWidget {
  const InstToggle({
    super.key,
    required this.value,
    required this.onChanged,
    this.keyName,
  });

  final bool value;
  final ValueChanged<bool>? onChanged;
  final String? keyName;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      key: keyName == null ? null : Key(keyName!),
      onTap: onChanged == null ? null : () => onChanged!(!value),
      child: Container(
        width: 34,
        height: 20,
        decoration: BoxDecoration(
          color: value
              ? InstTokens.green.withOpacity(0.25)
              : Colors.white.withOpacity(0.10),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Align(
          alignment: value ? Alignment.centerLeft : Alignment.centerRight,
          child: Container(
            margin: const EdgeInsets.all(2),
            width: 16,
            height: 16,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: value ? InstTokens.green : InstTokens.dim,
            ),
          ),
        ),
      ),
    );
  }
}

/// التابين اللي فوق الصفحة (قسم ٢).
class InstSegmentedTabs extends StatelessWidget {
  const InstSegmentedTabs({
    super.key,
    required this.index,
    required this.onChanged,
  });

  final int index;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: InstTokens.surfaceAlt,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: <Widget>[
          for (int i = 0; i < 2; i++)
            Expanded(
              child: GestureDetector(
                key: Key('inst-tab-$i'),
                onTap: () => onChanged(i),
                child: Container(
                  height: 36,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: index == i
                        ? InstTokens.green.withOpacity(0.16)
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(11),
                  ),
                  child: Text(
                    i == 0 ? 'أقساط' : 'اشتراكات',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: index == i
                          ? FontWeight.w700
                          : FontWeight.w500,
                      color: index == i ? InstTokens.green : InstTokens.muted,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// الشريط اللي فوق: رجوع، عنوان، وتحكّم اختياري على الشمال (قسم ٢).
class InstTopBar extends StatelessWidget {
  const InstTopBar({
    super.key,
    required this.title,
    this.subtitle,
    this.trailing,
    this.showBack = true,
  });

  final String title;
  final String? subtitle;
  final Widget? trailing;
  final bool showBack;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 10),
      child: Row(
        children: <Widget>[
          if (showBack)
            IconButton(
              key: const Key('inst-back'),
              icon: const Icon(Icons.arrow_back, size: 20),
              color: InstTokens.text,
              onPressed: () => Navigator.of(context).maybePop(),
            ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    color: InstTokens.text,
                  ),
                ),
                if (subtitle != null)
                  Text(
                    subtitle!,
                    style: TextStyle(fontSize: 10.5, color: InstTokens.muted),
                  ),
              ],
            ),
          ),
          if (trailing != null) trailing!,
        ],
      ),
    );
  }
}

/// الزر الأساسي: عرض كامل، ٤٦ بكسل (قسم ٢).
class InstPrimaryButton extends StatelessWidget {
  const InstPrimaryButton({
    super.key,
    required this.label,
    this.onPressed,
    this.keyName,
  });

  final String label;
  final VoidCallback? onPressed;
  final String? keyName;

  @override
  Widget build(BuildContext context) {
    final bool enabled = onPressed != null;
    return SizedBox(
      width: double.infinity,
      height: 46,
      child: TextButton(
        key: keyName == null ? null : Key(keyName!),
        onPressed: onPressed,
        style: TextButton.styleFrom(
          backgroundColor: enabled ? InstTokens.green : InstTokens.surfaceAlt,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w700,
            color: enabled ? InstTokens.onPrimary : InstTokens.dim,
          ),
        ),
      ),
    );
  }
}

/// عنوان قسم، وتحته مسافة ٨ (قسم ٢).
class InstSectionTitle extends StatelessWidget {
  const InstSectionTitle(this.title, {super.key, this.action});

  final String title;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Text(
              title,
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w600,
                color: InstTokens.text,
              ),
            ),
          ),
          if (action != null) action!,
        ],
      ),
    );
  }
}

/// حاشية تحت القايمة: قاعدة المنتج بنص صغير (قسم ٢).
class InstFootnote extends StatelessWidget {
  const InstFootnote(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(4, 10, 4, 0),
    child: Text(
      text,
      style: TextStyle(fontSize: 9.5, color: InstTokens.dim, height: 1.35),
    ),
  );
}

/// اللي شاشة «خطة جديدة» بتبعته للحفظ.
class NewPlanRequest {
  const NewPlanRequest({
    required this.providerName,
    required this.providerMark,
    required this.monthlyAmount,
    required this.instalmentCount,
    required this.startDate,
    this.purchasePrice,
    this.downPayment,
    this.categoryId,
    this.financedAmount,
    this.ratePercent,
  });

  final String providerName;
  final String providerMark;
  final double monthlyAmount;
  final int instalmentCount;
  final DateTime startDate;

  /// إجمالي الخطة: القسط × العدد، أو المبلغ + الفايدة.
  final double? purchasePrice;
  final double? downPayment;
  final String? categoryId;

  /// المبلغ الممول والنسبة — في طريقة «المبلغ والفائدة» بس.
  final double? financedAmount;
  final double? ratePercent;
}

/// اشتراك مثبّت، زي ما الشاشة ٢ بتقراه من الصف.
class InstSubscription {
  const InstSubscription({
    required this.id,
    required this.name,
    required this.mark,
    required this.colorIndex,
    required this.amount,
    required this.billingDay,
    required this.enabled,
    this.nextCharge,
  });

  final int id;
  final String name;
  final String mark;
  final int colorIndex;
  final double amount;
  final int billingDay;
  final bool enabled;
  final DateTime? nextCharge;

  Color get color => kPlanColors[colorIndex % kPlanColors.length];
}

/// أول حرفين من الاسم، للعلامة اللي في صف الاشتراك.
String _firstLetters(String name) {
  final List<String> words = name
      .split(' ')
      .where((String w) => w.trim().isNotEmpty)
      .toList();
  if (words.length >= 2) {
    return '${words[0][0]}${words[1][0]}'.toUpperCase();
  }
  return name.substring(0, name.length >= 2 ? 2 : 1).toUpperCase();
}

/// بيحوّل صف الاشتراك من الداتابيز للي الشاشة بتحتاجه.
InstSubscription instSubscriptionFromRow(Map<String, dynamic> row, int index) {
  final DateTime? next = DateTime.tryParse('${row['next_due_at'] ?? ''}');
  final String name = '${row['label'] ?? ''}'.trim();
  final String markColumn = '${row['mark'] ?? ''}'.trim();
  final String mark = markColumn.isNotEmpty
      ? markColumn
      : (name.isEmpty ? '?' : _firstLetters(name));
  final int? day = (row['billing_day'] as num?)?.toInt();
  final Object? enabledColumn = row['enabled'];
  final int? colorColumn = (row['color_index'] as num?)?.toInt();
  return InstSubscription(
    id: (row['id'] as num).toInt(),
    name: name,
    mark: mark,
    colorIndex: colorColumn ?? index,
    amount: (row['amount'] as num?)?.toDouble() ?? 0,
    billingDay: day ?? next?.day ?? 1,
    enabled: enabledColumn == null ? true : (enabledColumn as num).toInt() != 0,
    nextCharge: next,
  );
}

/// الصفحة: تابين، والأرقام اللي فوق بتتغيّر مع التاب (شاشتين في مواصفة واحدة).
class InstalmentsPage extends StatefulWidget {
  const InstalmentsPage({
    super.key,
    required this.plans,
    required this.subscriptions,
    required this.onReload,
    required this.onRecordPayment,
    required this.onSetPlanReminder,
    required this.onSetSubscriptionEnabled,
    required this.onAddPlan,
    required this.loadPayments,
    this.initialTab = 0,
    this.pendingMessage,
    this.onAddSubscription,
    this.onNotSpend,
    this.providers = const <String>[],
    this.now,
  });

  final List<InstalmentPlan> plans;
  final List<InstSubscription> subscriptions;
  final Future<List<InstalmentPlan>> Function() onReload;
  final Future<bool> Function(int planId) onRecordPayment;
  final Future<void> Function(int planId, bool enabled) onSetPlanReminder;
  final Future<void> Function(int subscriptionId, bool enabled)
  onSetSubscriptionEnabled;
  final Future<void> Function(NewPlanRequest request) onAddPlan;
  final Future<List<Map<String, dynamic>>> Function(int planId) loadPayments;
  final int initialTab;

  /// نص رسالة البنك اللي مستنية (قسم ٣، بند ٣). من غيرها الشريط مش بيظهر.
  final String? pendingMessage;
  final Future<void> Function()? onAddSubscription;
  final void Function()? onNotSpend;
  final List<String> providers;

  /// «النهاردة» اللي الشاشة بتحسب عليه الأيام الباقية. الافتراضي ساعة الفتح،
  /// واللقطات بتثبّتها عشان الصورة المرجعية متتحركش كل يوم.
  final DateTime? now;

  @override
  State<InstalmentsPage> createState() => _InstalmentsPageState();
}

class _InstalmentsPageState extends State<InstalmentsPage> {
  late List<InstalmentPlan> _plans = List<InstalmentPlan>.of(widget.plans);
  late List<InstSubscription> _subs = List<InstSubscription>.of(
    widget.subscriptions,
  );
  late int _tab = widget.initialTab;

  Future<void> _reloadPlans() async {
    final List<InstalmentPlan> fresh = await widget.onReload();
    if (!mounted) return;
    setState(() => _plans = fresh);
  }

  Future<void> _openPlan(InstalmentPlan plan) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (BuildContext ctx) => PlanDetailPage(
          plan: plan,
          loadPayments: widget.loadPayments,
          onRecordPayment: widget.onRecordPayment,
          onSetReminder: widget.onSetPlanReminder,
        ),
      ),
    );
    await _reloadPlans();
  }

  Future<void> _openAddPlan() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (BuildContext ctx) =>
            AddPlanPage(providers: widget.providers, onSave: widget.onAddPlan),
      ),
    );
    await _reloadPlans();
  }

  void _openAllPlans(List<InstalmentPlan> plans) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (BuildContext ctx) =>
            _AllPlansPage(plans: plans, onOpen: _openPlan),
      ),
    );
  }

  Future<void> _toggleSubscription(InstSubscription sub, bool enabled) async {
    await widget.onSetSubscriptionEnabled(sub.id, enabled);
    if (!mounted) return;
    setState(
      () => _subs = <InstSubscription>[
        for (final InstSubscription s in _subs)
          if (s.id == sub.id)
            InstSubscription(
              id: s.id,
              name: s.name,
              mark: s.mark,
              colorIndex: s.colorIndex,
              amount: s.amount,
              billingDay: s.billingDay,
              enabled: enabled,
              nextCharge: s.nextCharge,
            )
          else
            s,
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    // الألوان من الثيم الحالي قبل الرسم: الشاشة كانت غامقة في الأربع ثيمات.
    InstTokens.apply(context);
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: InstTokens.bg,
        body: SafeArea(
          child: Column(
            children: <Widget>[
              InstTopBar(
                title: 'الاشتراكات والأقساط',
                subtitle: 'كل التزاماتك الشهرية في مكان واحد',
                trailing: GestureDetector(
                  key: const Key('inst-add'),
                  onTap: _openAddPlan,
                  child: Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      color: InstTokens.green.withOpacity(0.14),
                      borderRadius: BorderRadius.circular(11),
                    ),
                    child: Icon(Icons.add, size: 19, color: InstTokens.green),
                  ),
                ),
              ),
              InstSegmentedTabs(
                index: _tab,
                onChanged: (int i) => setState(() => _tab = i),
              ),
              Expanded(
                child: _tab == 0
                    ? _AqsatTab(
                        plans: _plans,
                        pendingMessage: widget.pendingMessage,
                        onOpenPlan: _openPlan,
                        onOpenAll: _openAllPlans,
                        onAddPlan: _openAddPlan,
                        onNotSpend: widget.onNotSpend,
                        now: widget.now ?? DateTime.now(),
                      )
                    : _SubsTab(
                        subscriptions: _subs,
                        onToggle: _toggleSubscription,
                        onAddSubscription: widget.onAddSubscription,
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// تاب «أقساط» (شاشة ١).
class _AqsatTab extends StatelessWidget {
  const _AqsatTab({
    required this.plans,
    required this.onOpenPlan,
    required this.onOpenAll,
    required this.onAddPlan,
    required this.now,
    this.pendingMessage,
    this.onNotSpend,
  });

  final List<InstalmentPlan> plans;
  final ValueChanged<InstalmentPlan> onOpenPlan;
  final ValueChanged<List<InstalmentPlan>> onOpenAll;
  final VoidCallback onAddPlan;
  final DateTime now;
  final String? pendingMessage;
  final void Function()? onNotSpend;

  @override
  Widget build(BuildContext context) {
    // الخطة اللي خلصت (مدفوع = العدد) الحالة بتاعتها مفتوحة في المواصفة
    // (٨.٣)، فمش بتدخل في الإجماليات وبتتعرض في سطر لوحدها تحتها.
    final List<InstalmentPlan> running = <InstalmentPlan>[
      for (final InstalmentPlan p in plans)
        if (p.isActive && p.remainingCount > 0) p,
    ];
    final List<InstalmentPlan> finished = <InstalmentPlan>[
      for (final InstalmentPlan p in plans)
        if (p.isActive && p.remainingCount <= 0) p,
    ];
    final InstalmentTotals totals = instalmentTotals(running);
    final DateTime now = this.now;
    InstalmentPlan? next;
    for (final InstalmentPlan p in running) {
      if (next == null || p.nextDueDate.isBefore(next.nextDueDate)) next = p;
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(
        AppSpace.screen,
        0,
        AppSpace.screen,
        24,
      ),
      children: <Widget>[
        if (pendingMessage != null) ...<Widget>[
          Container(
            padding: const EdgeInsets.fromLTRB(12, 9, 12, 9),
            decoration: BoxDecoration(
              color: InstTokens.amber.withOpacity(0.07),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: InstTokens.amber.withOpacity(0.32)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Icon(Icons.sms_outlined, size: 14, color: InstTokens.amber),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        pendingMessage!,
                        key: const Key('inst-message-text'),
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w600,
                          color: InstTokens.amber,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: <Widget>[
                    Expanded(
                      child: SizedBox(
                        height: 30,
                        child: TextButton(
                          key: const Key('inst-message-add'),
                          onPressed: onAddPlan,
                          style: TextButton.styleFrom(
                            backgroundColor: InstTokens.green.withOpacity(0.16),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(9),
                            ),
                          ),
                          child: Text(
                            'ضيفه للخطة',
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                              color: InstTokens.green,
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: SizedBox(
                        height: 30,
                        child: TextButton(
                          key: const Key('inst-message-not-spend'),
                          onPressed: onNotSpend,
                          style: TextButton.styleFrom(
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(9),
                              side: BorderSide(color: InstTokens.border),
                            ),
                          ),
                          child: Text(
                            'مش مصروف',
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w600,
                              color: InstTokens.muted,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
        ],
        _summaryCard(context, totals, running),
        const SizedBox(height: 12),
        _dueCard(totals, next, now),
        const SizedBox(height: 16),
        InstSectionTitle(
          'الأقساط النشطة',
          action: running.length > 3
              ? GestureDetector(
                  key: const Key('inst-see-all'),
                  onTap: () => onOpenAll(running),
                  child: Text(
                    'عرض الكل',
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w600,
                      color: InstTokens.green,
                    ),
                  ),
                )
              : null,
        ),
        for (final InstalmentPlan plan in running) ...<Widget>[
          _PlanTile(plan: plan, now: now, onTap: () => onOpenPlan(plan)),
          const SizedBox(height: 10),
        ],
        if (finished.isNotEmpty) ...<Widget>[
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: InstTokens.surface,
              borderRadius: BorderRadius.circular(AppRadius.card),
              border: Border.all(color: InstTokens.border),
            ),
            child: Text(
              'فيه ${finished.length} خطة خلصت (${finished.map((InstalmentPlan p) => p.providerName).join('، ')}). '
              'الحالة دي لسه مفتوحة في المواصفة (٨.٣): مش بتدخل في الإجماليات '
              'ومش بتختفي، لحد ما يتقرر تعرض إزاي.',
              key: const Key('inst-finished-open'),
              style: TextStyle(
                fontSize: 10.5,
                color: InstTokens.muted,
                height: 1.35,
              ),
            ),
          ),
          const SizedBox(height: 10),
        ],
        const InstFootnote(
          'القسط بيتسجل مصروف مرة واحدة في الشهر — مش مع كل إشعار من البنك.',
        ),
      ],
    );
  }

  Widget _summaryCard(
    BuildContext context,
    InstalmentTotals totals,
    List<InstalmentPlan> running,
  ) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: <Color>[
            DesignTokens.of(context).hero,
            DesignTokens.of(context).heroEnd,
          ],
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
        ),
        borderRadius: BorderRadius.circular(AppRadius.hero),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          const Text(
            'إجمالي القسط الشهري',
            style: TextStyle(fontSize: 11.5, color: Colors.white70),
          ),
          const SizedBox(height: 4),
          Row(
            children: <Widget>[
              InstAmount(
                totals.monthlySum,
                key: const Key('inst-total-monthly'),
                size: 29,
                color: Colors.white,
              ),
              const Spacer(),
              InstPill(
                arabicCounted(
                  totals.activeCount,
                  one: 'قسط نشط',
                  two: 'قسطان نشطان',
                  few: 'أقساط نشطة',
                  many: 'قسط نشط',
                ),
                color: Colors.white,
                onGradient: true,
              ),
            ],
          ),
          const SizedBox(height: 12),
          InstStackedStrip(
            shares: totals.shares,
            colors: <Color>[for (final InstalmentPlan p in running) p.color],
          ),
          const SizedBox(height: 10),
          Row(
            children: <Widget>[
              Text(
                'متبقي ${instEgp(totals.remainingSum)}',
                key: const Key('inst-total-remaining'),
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: Colors.white,
                ),
              ),
              const Spacer(),
              if (totals.forecastMonths > 0)
                Text(
                  'بينزل لـ ${instEgp(totals.forecastMonthly)} في ${totals.forecastMonths} شهور',
                  key: const Key('inst-forecast'),
                  style: const TextStyle(fontSize: 10.5, color: Colors.white70),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _dueCard(InstalmentTotals totals, InstalmentPlan? next, DateTime now) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: InstTokens.surface,
        borderRadius: BorderRadius.circular(AppRadius.card),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text(
            'مستحق الشهر ده',
            style: TextStyle(fontSize: 10.5, color: InstTokens.muted),
          ),
          const SizedBox(height: 2),
          InstAmount(
            totals.monthlySum,
            key: const Key('inst-due-this-month'),
            size: 17,
          ),
          if (next != null) ...<Widget>[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
              decoration: BoxDecoration(
                color: InstTokens.amber.withOpacity(0.10),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                children: <Widget>[
                  Icon(Icons.access_time, size: 13, color: InstTokens.amber),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      'التالي: ${next.providerName} — ${instEgp(next.monthlyAmount)} يوم ${shortArabicDate(next.nextDueDate)} (${relativeDaysLabel(next.nextDueDate, now)})',
                      key: const Key('inst-next-due'),
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w600,
                        color: InstTokens.amber,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// صف الخطة (قسم ٣، «Plan tile»).
class _PlanTile extends StatelessWidget {
  const _PlanTile({required this.plan, required this.now, required this.onTap});

  final InstalmentPlan plan;
  final DateTime now;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      key: Key('inst-plan-${plan.id}'),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
        decoration: BoxDecoration(
          color: InstTokens.surface,
          borderRadius: BorderRadius.circular(AppRadius.card),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            InstMark(plan.providerMark, color: plan.color),
            const SizedBox(width: 11),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: Text(
                          plan.providerName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: InstTokens.text,
                          ),
                        ),
                      ),
                      Text(
                        '${plan.paidCount} من ${plan.instalmentCount}',
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w600,
                          color: plan.color,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 3),
                  Row(
                    children: <Widget>[
                      InstAmount(plan.monthlyAmount, size: 13.5),
                      Text(
                        ' / شهر',
                        style: TextStyle(fontSize: 10, color: InstTokens.muted),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          shortArabicDate(plan.nextDueDate),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.end,
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w600,
                            color: InstTokens.muted,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 9),
                  InstProgress(value: plan.progress, color: plan.color),
                  const SizedBox(height: 6),
                  Row(
                    children: <Widget>[
                      Text(
                        'متبقي ${instEgp(plan.remainingAmount)}',
                        style: TextStyle(fontSize: 10, color: InstTokens.dim),
                      ),
                      const Spacer(),
                      Text(
                        relativeDaysLabel(plan.nextDueDate, now),
                        style: TextStyle(fontSize: 10, color: InstTokens.dim),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// كل الخطط النشطة، لما «عرض الكل» تتفتح.
class _AllPlansPage extends StatelessWidget {
  const _AllPlansPage({required this.plans, required this.onOpen});

  final List<InstalmentPlan> plans;
  final ValueChanged<InstalmentPlan> onOpen;

  @override
  Widget build(BuildContext context) {
    final DateTime now = DateTime.now();
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: InstTokens.bg,
        body: SafeArea(
          child: Column(
            children: <Widget>[
              const InstTopBar(title: 'الأقساط النشطة'),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpace.screen,
                    0,
                    AppSpace.screen,
                    24,
                  ),
                  children: <Widget>[
                    for (final InstalmentPlan plan in plans) ...<Widget>[
                      _PlanTile(
                        plan: plan,
                        now: now,
                        onTap: () => onOpen(plan),
                      ),
                      const SizedBox(height: 10),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// تاب «اشتراكات» (شاشة ٢).
class _SubsTab extends StatelessWidget {
  const _SubsTab({
    required this.subscriptions,
    required this.onToggle,
    this.onAddSubscription,
  });

  final List<InstSubscription> subscriptions;
  final void Function(InstSubscription sub, bool enabled) onToggle;
  final Future<void> Function()? onAddSubscription;

  @override
  Widget build(BuildContext context) {
    final List<InstSubscription> enabled = <InstSubscription>[
      for (final InstSubscription s in subscriptions)
        if (s.enabled) s,
    ];
    final double monthly = enabled.fold<double>(
      0,
      (double sum, InstSubscription s) => sum + s.amount,
    );
    final List<InstSubscription> upcoming = List<InstSubscription>.of(enabled)
      ..sort(
        (InstSubscription a, InstSubscription b) =>
            (a.nextCharge ?? DateTime(2100)).compareTo(
              b.nextCharge ?? DateTime(2100),
            ),
      );

    return ListView(
      padding: const EdgeInsets.fromLTRB(
        AppSpace.screen,
        0,
        AppSpace.screen,
        24,
      ),
      children: <Widget>[
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: <Color>[InstTokens.greenDeep, InstTokens.teal],
              begin: Alignment.topRight,
              end: Alignment.bottomLeft,
            ),
            borderRadius: BorderRadius.circular(24),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              const Text(
                'إجمالي الاشتراكات الشهري',
                style: TextStyle(fontSize: 11.5, color: Colors.white70),
              ),
              const SizedBox(height: 4),
              Row(
                children: <Widget>[
                  InstAmount(
                    monthly,
                    key: const Key('inst-subs-total'),
                    size: 29,
                    color: Colors.white,
                  ),
                  const Spacer(),
                  InstPill(
                    '${subscriptions.length} اشتراكات',
                    color: Colors.white,
                    onGradient: true,
                  ),
                ],
              ),
              const SizedBox(height: 8),
              const Text(
                'بتتحسب مرة واحدة كل شهر، مش كل مرة يوصلك إشعار.',
                style: TextStyle(fontSize: 10.5, color: Colors.white70),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        const InstSectionTitle('مستحق قريباً'),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
          decoration: BoxDecoration(
            color: InstTokens.surface,
            borderRadius: BorderRadius.circular(AppRadius.card),
          ),
          child: Column(
            children: <Widget>[
              for (final InstSubscription s in upcoming)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Row(
                    children: <Widget>[
                      Container(
                        width: 6,
                        height: 6,
                        decoration: BoxDecoration(
                          color: s.color,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          s.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: InstTokens.text,
                          ),
                        ),
                      ),
                      if (s.nextCharge != null)
                        Text(
                          shortArabicDate(s.nextCharge!),
                          style: TextStyle(
                            fontSize: 10,
                            color: InstTokens.muted,
                          ),
                        ),
                      const SizedBox(width: 10),
                      InstAmount(s.amount, size: 11.5),
                    ],
                  ),
                ),
              if (upcoming.isEmpty)
                Padding(
                  padding: EdgeInsets.symmetric(vertical: 10),
                  child: Text(
                    'مفيش اشتراك شغّال دلوقتي.',
                    style: TextStyle(fontSize: 11, color: InstTokens.muted),
                  ),
                ),
            ],
          ),
        ),
        const InstFootnote(
          'التطبيق بيقترح الاشتراك لما يتكرر نفس المبلغ لنفس الجهة كل شهر.',
        ),
        const SizedBox(height: 16),
        InstSectionTitle(
          'اشتراكاتك',
          action: onAddSubscription == null
              ? null
              : GestureDetector(
                  key: const Key('inst-subs-add'),
                  onTap: () async {
                    await onAddSubscription!();
                  },
                  child: Text(
                    'إضافة اشتراك',
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w600,
                      color: InstTokens.green,
                    ),
                  ),
                ),
        ),
        for (final InstSubscription s in subscriptions) ...<Widget>[
          Container(
            padding: const EdgeInsets.fromLTRB(14, 11, 14, 11),
            decoration: BoxDecoration(
              color: InstTokens.surface,
              borderRadius: BorderRadius.circular(AppRadius.card),
            ),
            child: Row(
              children: <Widget>[
                InstMark(s.mark, color: s.color, size: 36),
                const SizedBox(width: 11),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        s.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: InstTokens.text,
                        ),
                      ),
                      Text(
                        'كل ${s.billingDay} من الشهر',
                        style: TextStyle(fontSize: 10, color: InstTokens.muted),
                      ),
                    ],
                  ),
                ),
                InstAmount(s.amount, size: 13),
                const SizedBox(width: 10),
                InstToggle(
                  value: s.enabled,
                  keyName: 'inst-subs-toggle-${s.id}',
                  onChanged: (bool v) => onToggle(s, v),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
        ],
      ],
    );
  }
}

/// شاشة ٣: تفاصيل الخطة.
class PlanDetailPage extends StatefulWidget {
  const PlanDetailPage({
    super.key,
    required this.plan,
    required this.loadPayments,
    required this.onRecordPayment,
    required this.onSetReminder,
  });

  final InstalmentPlan plan;
  final Future<List<Map<String, dynamic>>> Function(int planId) loadPayments;
  final Future<bool> Function(int planId) onRecordPayment;
  final Future<void> Function(int planId, bool enabled) onSetReminder;

  @override
  State<PlanDetailPage> createState() => _PlanDetailPageState();
}

class _PlanDetailPageState extends State<PlanDetailPage> {
  List<Map<String, dynamic>> _payments = <Map<String, dynamic>>[];
  late int _paid = widget.plan.paidCount;
  late bool _reminder = widget.plan.reminderEnabled;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final List<Map<String, dynamic>> rows = await widget.loadPayments(
      widget.plan.id,
    );
    if (!mounted) return;
    setState(() {
      _payments = rows;
      if (rows.isNotEmpty) _paid = rows.length;
    });
  }

  Future<void> _record() async {
    setState(() => _busy = true);
    await widget.onRecordPayment(widget.plan.id);
    await _load();
    if (!mounted) return;
    setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final InstalmentPlan plan = widget.plan;
    final int remaining = (plan.instalmentCount - _paid).clamp(
      0,
      plan.instalmentCount,
    );
    // آخر قسط بياخد فرق القرش، فالمدفوع والمتبقي بيتقفلوا على إجمالي الخطة
    // بالظبط بدل القسط × العدد.
    final double paidToDate = _paid >= plan.instalmentCount
        ? plan.totalAmount
        : plan.monthlyAmount * _paid;
    final double remainingAmount = (plan.totalAmount - paidToDate).clamp(
      0,
      double.infinity,
    );
    final double progress = plan.instalmentCount <= 0
        ? 0
        : (_paid / plan.instalmentCount).clamp(0.0, 1.0);

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: InstTokens.bg,
        body: SafeArea(
          child: Column(
            children: <Widget>[
              InstTopBar(
                title: 'تفاصيل الخطة',
                subtitle: plan.providerName,
                trailing: Icon(
                  Icons.edit_outlined,
                  size: 18,
                  color: InstTokens.muted,
                ),
              ),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpace.screen,
                    0,
                    AppSpace.screen,
                    24,
                  ),
                  children: <Widget>[
                    Container(
                      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: <Color>[
                            plan.color.withOpacity(0.22),
                            InstTokens.surface,
                          ],
                          begin: Alignment.topRight,
                          end: Alignment.bottomLeft,
                        ),
                        borderRadius: BorderRadius.circular(24),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: <Widget>[
                          Row(
                            children: <Widget>[
                              InstMark(
                                plan.providerMark,
                                color: plan.color,
                                size: 46,
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: <Widget>[
                                    Text(
                                      plan.providerName,
                                      style: TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w700,
                                        color: InstTokens.text,
                                      ),
                                    ),
                                    Text(
                                      '$_paid من ${arabicCounted(plan.instalmentCount, one: 'قسط', two: 'قسطان', few: 'أقساط', many: 'قسط')} مدفوع',
                                      key: const Key('inst-detail-paid'),
                                      style: TextStyle(
                                        fontSize: 10.5,
                                        color: InstTokens.muted,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              InstPill(
                                plan.isActive ? 'نشط' : 'خلص',
                                color: InstTokens.green,
                                dot: true,
                              ),
                            ],
                          ),
                          const SizedBox(height: 14),
                          Row(
                            children: <Widget>[
                              InstAmount(plan.monthlyAmount, size: 26),
                              Text(
                                ' / شهر',
                                style: TextStyle(
                                  fontSize: 11,
                                  color: InstTokens.muted,
                                ),
                              ),
                              const SizedBox(width: 8),
                              // المساحة الباقية للرقم ده: بياخدها كلها وبيتظبط
                              // على الآخر، فمفيش overflow ولافي قطع وهو مكانه.
                              Expanded(
                                child: Text(
                                  'متبقي ${instEgp(remainingAmount)}',
                                  key: const Key('inst-detail-remaining'),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  textAlign: TextAlign.end,
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                    color: InstTokens.muted,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 9),
                          InstProgress(value: progress, color: plan.color),
                          const SizedBox(height: 6),
                          Row(
                            children: <Widget>[
                              Text(
                                'اتدفع ${instEgp(paidToDate)}',
                                key: const Key('inst-detail-paid-amount'),
                                style: TextStyle(
                                  fontSize: 10,
                                  color: InstTokens.dim,
                                ),
                              ),
                              const Spacer(),
                              if (plan.purchasePrice != null)
                                Text(
                                  'من ${instEgp(plan.purchasePrice!)}',
                                  style: TextStyle(
                                    fontSize: 10,
                                    color: InstTokens.dim,
                                  ),
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: InstTokens.surface,
                        borderRadius: BorderRadius.circular(AppRadius.card),
                      ),
                      child: Column(
                        children: <Widget>[
                          _factRow(
                            _fact(
                              'سعر الشراء',
                              plan.purchasePrice == null
                                  ? '—'
                                  : instEgp(plan.purchasePrice!),
                            ),
                            _fact(
                              'المقدم',
                              plan.downPayment == null
                                  ? '—'
                                  : instEgp(plan.downPayment!),
                            ),
                          ),
                          const SizedBox(height: 12),
                          _factRow(
                            _fact('القسط الشهري', instEgp(plan.monthlyAmount)),
                            _fact(
                              'عدد الأقساط',
                              arabicCounted(
                                plan.instalmentCount,
                                one: 'قسط',
                                two: 'قسطان',
                                few: 'أقساط',
                                many: 'قسط',
                              ),
                            ),
                          ),
                          const SizedBox(height: 12),
                          _factRow(
                            _fact(
                              'تاريخ البداية',
                              longArabicDate(plan.startDate),
                            ),
                            _fact(
                              'النهاية المتوقعة',
                              longArabicDate(plan.lastInstalmentDate),
                            ),
                          ),
                          const SizedBox(height: 12),
                          _factRow(
                            _fact('التصنيف', _categoryName(plan.categoryId)),
                            _fact(
                              'الدفع القادم',
                              longArabicDate(plan.nextDueDate),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.fromLTRB(14, 11, 14, 11),
                      decoration: BoxDecoration(
                        color: InstTokens.surfaceAlt,
                        borderRadius: BorderRadius.circular(AppRadius.card),
                      ),
                      child: Row(
                        children: <Widget>[
                          Icon(
                            Icons.info_outline,
                            size: 15,
                            color: InstTokens.dim,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Text(
                                  'الفوايد والرسوم',
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w600,
                                    color: InstTokens.text,
                                  ),
                                ),
                                Text(
                                  'مش مسجّلة — البنك بيبعتها مع الكشف.',
                                  style: TextStyle(
                                    fontSize: 10,
                                    color: InstTokens.dim,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          // زر «أضف» مش موجود: تسجيل الرسوم مفتوح في المواصفة
                          // (٨.٥)، وزر مالوش شاشة يبقى زر ميّت.
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.fromLTRB(14, 11, 14, 11),
                      decoration: BoxDecoration(
                        color: InstTokens.surface,
                        borderRadius: BorderRadius.circular(AppRadius.card),
                      ),
                      child: Row(
                        children: <Widget>[
                          Icon(
                            Icons.notifications_none,
                            size: 16,
                            color: InstTokens.green,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Text(
                                  'تذكير قبل كل قسط',
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w600,
                                    color: InstTokens.text,
                                  ),
                                ),
                                Text(
                                  'قبل ${plan.reminderDaysBefore == 2 ? 'يومين' : '${plan.reminderDaysBefore} يوم'} • مرة واحدة، مفيش تكرار',
                                  style: TextStyle(
                                    fontSize: 10,
                                    color: InstTokens.dim,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          InstToggle(
                            value: _reminder,
                            keyName: 'inst-detail-reminder',
                            onChanged: (bool v) async {
                              setState(() => _reminder = v);
                              await widget.onSetReminder(plan.id, v);
                            },
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                    InstPrimaryButton(
                      keyName: 'inst-detail-record',
                      label: remaining <= 0
                          ? 'الخطة مكتملة'
                          : 'سجّل دفعة (${_paid + 1} من ${plan.instalmentCount})',
                      onPressed: (_busy || remaining <= 0) ? null : _record,
                    ),
                    const SizedBox(height: 16),
                    const InstSectionTitle('سجل الدفعات'),
                    if (_payments.isEmpty)
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: InstTokens.surface,
                          borderRadius: BorderRadius.circular(AppRadius.card),
                          border: Border.all(color: InstTokens.border),
                        ),
                        child: Text(
                          'لسه مفيش دفعات متسجلة. الحالة دي مفتوحة في المواصفة (٨.٦): '
                          'مش متقرر إذا القسم ده يتخفي ولا يتعرض بسطر زي ده.',
                          key: Key('inst-detail-no-payments'),
                          style: TextStyle(
                            fontSize: 10.5,
                            color: InstTokens.muted,
                            height: 1.35,
                          ),
                        ),
                      )
                    else
                      for (final Map<String, dynamic> row
                          in _payments) ...<Widget>[
                        Container(
                          margin: const EdgeInsets.only(bottom: 8),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 9,
                          ),
                          decoration: BoxDecoration(
                            color: InstTokens.surface,
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: Row(
                            children: <Widget>[
                              Icon(
                                Icons.check_circle,
                                size: 14,
                                color: InstTokens.green,
                              ),
                              const SizedBox(width: 8),
                              Text(
                                '${row['instalment_index']} من ${plan.instalmentCount}',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: InstTokens.text,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Text(
                                longArabicDate(
                                  DateTime.tryParse(
                                        '${row['paid_at'] ?? ''}',
                                      ) ??
                                      plan.startDate,
                                ),
                                style: TextStyle(
                                  fontSize: 10,
                                  color: InstTokens.dim,
                                ),
                              ),
                              const Spacer(),
                              InstAmount(
                                (row['amount'] as num?)?.toDouble() ?? 0,
                                size: 11.5,
                                color: InstTokens.muted,
                              ),
                            ],
                          ),
                        ),
                      ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _fact(String label, String value) {
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(label, style: TextStyle(fontSize: 10, color: InstTokens.muted)),
          const SizedBox(height: 2),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: InstTokens.text,
            ),
          ),
        ],
      ),
    );
  }

  Widget _factRow(Widget right, Widget left) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: <Widget>[right, const SizedBox(width: 12), left],
  );

  String _categoryName(String? id) {
    if (id == null || id.isEmpty) return '—';
    for (final AppCategory category in kCategories) {
      if (category.id == id) return category.nameAr;
    }
    return id;
  }
}

/// كارت الرئيسية اللي بيفتح الصفحة (شاشة ٧).
class InstalmentsHomeCard extends StatelessWidget {
  const InstalmentsHomeCard({
    super.key,
    required this.plans,
    required this.onTap,
  });

  final List<InstalmentPlan> plans;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    // الألوان بتتقرا من الثيم هنا، زي شاشة الأقساط: من غير السطر ده الكارت
    // بيورث بالتة آخر شاشة نادت apply، فلونه بيتبع ترتيب الزيارة مش الثيم —
    // في رن 51767147296 طلع غامق في الفاتح وأبيض في الغامق.
    InstTokens.apply(context);
    final List<InstalmentPlan> running = <InstalmentPlan>[
      for (final InstalmentPlan p in plans)
        if (p.isActive && p.remainingCount > 0) p,
    ];
    // من غير خطط: سطر واحد مضغوط بيدعو لأول خطة. القرار إن المدخل يبقى موجود
    // دايماً (قرار صاحب المشروع، 2026-12-19) بدل ما الصفحة تبقى مستحيلة الوصول، وفي
    // نفس الوقت ما يدفعش أول صف معاملة تحت الشاشة (قراره 2026-12-19: سطر واحد).
    if (running.isEmpty) {
      return GestureDetector(
        key: const Key('inst-home-empty'),
        onTap: onTap,
        child: Container(
          padding: EdgeInsets.fromLTRB(14, 7, 12, 7),
          decoration: BoxDecoration(
            color: InstTokens.surface,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: InstTokens.border),
          ),
          child: Row(
            children: <Widget>[
              Icon(Icons.event_repeat, size: 15, color: InstTokens.green),
              SizedBox(width: 6),
              Expanded(
                child: Text(
                  'الاشتراكات والأقساط · ابدأ أول خطة',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: InstTokens.text,
                  ),
                ),
              ),
              Icon(AppIcons.caretLeft, size: 14, color: InstTokens.dim),
            ],
          ),
        ),
      );
    }
    final InstalmentTotals totals = instalmentTotals(running);
    return GestureDetector(
      key: const Key('inst-home-card'),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
        decoration: BoxDecoration(
          color: InstTokens.surface,
          borderRadius: BorderRadius.circular(AppRadius.card),
          border: Border.all(color: InstTokens.border),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Row(
              children: <Widget>[
                Icon(Icons.event_repeat, size: 17, color: InstTokens.green),
                const SizedBox(width: 7),
                Expanded(
                  child: Text(
                    'الاشتراكات والأقساط',
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      color: InstTokens.text,
                    ),
                  ),
                ),
                InstPill(
                  arabicCounted(
                    totals.activeCount,
                    one: 'قسط نشط',
                    two: 'قسطان نشطان',
                    few: 'أقساط نشطة',
                    many: 'قسط نشط',
                  ),
                  color: InstTokens.green,
                  dot: true,
                ),
                const SizedBox(width: 4),
                Icon(AppIcons.caretLeft, size: 15, color: InstTokens.dim),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: <Widget>[
                InstAmount(
                  totals.monthlySum,
                  key: const Key('inst-home-monthly'),
                  size: 19,
                ),
                Text(
                  ' شهرياً',
                  style: TextStyle(fontSize: 10.5, color: InstTokens.muted),
                ),
                const Spacer(),
                Text(
                  'متبقي ${instEgp(totals.remainingSum)}',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: InstTokens.muted,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 9),
            InstStackedStrip(
              shares: totals.shares,
              colors: <Color>[for (final InstalmentPlan p in running) p.color],
              height: 5,
            ),
            const SizedBox(height: 8),
            if (totals.forecastMonths > 0)
              Text(
                'بينزل لـ ${instEgp(totals.forecastMonthly)} في ${totals.forecastMonths} شهور',
                style: TextStyle(fontSize: 10.5, color: InstTokens.muted),
              ),
          ],
        ),
      ),
    );
  }
}

/// طريقة إدخال الخطة: القسط والعدد، أو المبلغ والفائدة والعدد.
enum PlanEntryMode { monthly, financed }

/// شاشة ٤: خطة جديدة — القسط والعدد، أو المبلغ والفائدة والعدد.
class AddPlanPage extends StatefulWidget {
  const AddPlanPage({
    super.key,
    required this.onSave,
    this.providers = const <String>[],
    this.today,
  });

  final Future<void> Function(NewPlanRequest request) onSave;
  final List<String> providers;

  /// «النهاردة» اللي الشاشة بتبدأ منه. null يعني التاريخ الحقيقي. الاختبارات
  /// بتحط تاريخ ثابت، وإلا اللقطة المرجعية بتتغيّر كل نص الليل.
  final DateTime? today;

  @override
  State<AddPlanPage> createState() => _AddPlanPageState();
}

class _AddPlanPageState extends State<AddPlanPage> {
  static const List<int> _counts = <int>[3, 6, 12, 18, 24];
  static const List<String> _bnpl = <String>[
    'فاليو',
    'حالاً',
    'سهولة',
    'Sympl',
    'Contact',
    'فرصة',
    'خزنة',
    'Lucky',
    'Tabby',
  ];

  final TextEditingController _amount = TextEditingController();
  final TextEditingController _rate = TextEditingController();
  PlanEntryMode _mode = PlanEntryMode.monthly;
  int _count = 12;
  late DateTime _first = widget.today ?? DateTime.now();
  String? _provider;
  bool _saving = false;

  @override
  void dispose() {
    _amount.dispose();
    _rate.dispose();
    super.dispose();
  }

  double get _amountValue =>
      double.tryParse(_amount.text.replaceAll(',', '').trim()) ?? 0;

  /// النسبة زي ما اتكتبت. الخانة الفاضية مش صفر: الفاضي معناه «مفيش نسبة
  /// متسجلة»، والصفر نسبة اتكتبت فعلاً ومحسوبة على إنها صفر.
  double? get _rateEntered {
    final String raw = _rate.text.replaceAll(',', '').trim();
    if (raw.isEmpty) return null;
    return double.tryParse(raw);
  }

  bool get _rateGiven => _rateEntered != null;

  double get _rateValue => _rateEntered ?? 0;

  /// طريقة «المبلغ والفائدة»: الفايدة والإجمالي والقسط وآخر قسط.
  FinancedPlanMath? get _financed =>
      financedPlanMath(_amountValue, _rateValue, _count);

  /// القسط اللي بيتحفظ: اللي كتبه في طريقة القسط، أو المقرّب للقرش في طريقة
  /// الفايدة.
  double get _monthly =>
      _mode == PlanEntryMode.monthly ? _amountValue : (_financed?.monthly ?? 0);

  /// إجمالي الخطة: القسط × العدد، أو المبلغ + الفايدة.
  double get _total => _mode == PlanEntryMode.monthly
      ? monthlyPlanTotal(_amountValue, _count)
      : (_financed?.total ?? 0);

  bool get _canSave => _mode == PlanEntryMode.monthly
      ? _amountValue > 0 && _count > 0
      : (_financed?.monthly ?? 0) > 0;

  Future<void> _pickDate() async {
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: _first,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
    );
    if (picked != null && mounted) setState(() => _first = picked);
  }

  Future<void> _pickProvider() async {
    final List<String> options = <String>[
      ...widget.providers,
      ..._bnpl.where((String name) => !widget.providers.contains(name)),
    ];
    final String? chosen = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: InstTokens.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (BuildContext ctx) => Directionality(
        textDirection: TextDirection.rtl,
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  'جهة التقسيط',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: Theme.of(context).brightness == Brightness.dark
                        ? InstTokens.text
                        : const Color(0xFF0F172A),
                  ),
                ),
                const SizedBox(height: 10),
                Flexible(
                  child: SingleChildScrollView(
                    child: InstProviderPicker(
                      providers: options
                          .map(instalmentProviderFor)
                          .whereType<InstalmentProvider>()
                          .toList(),
                      selected: _provider,
                      onPick: (InstalmentProvider p) =>
                          Navigator.of(ctx).pop(p.nameAr),
                    ),
                  ),
                ),
                // الأسماء اللي مش في السجل (خطة قديمة باسم حر) بتفضل متاحة.
                for (final String name in options.where(
                  (String n) => instalmentProviderFor(n) == null,
                ))
                  ListTile(
                    key: Key('inst-provider-other-$name'),
                    dense: true,
                    title: Text(
                      name,
                      style: TextStyle(fontSize: 12, color: InstTokens.text),
                    ),
                    onTap: () => Navigator.of(ctx).pop(name),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
    if (chosen != null && mounted) setState(() => _provider = chosen);
  }

  Future<void> _save() async {
    if (!_canSave) return;
    setState(() => _saving = true);
    final String provider = _provider ?? 'خطة تقسيط';
    await widget.onSave(
      NewPlanRequest(
        providerName: provider,
        providerMark: _markFor(provider),
        monthlyAmount: _monthly,
        instalmentCount: _count,
        startDate: _first,
        purchasePrice: _total,
        financedAmount: _mode == PlanEntryMode.financed ? _amountValue : null,
        ratePercent: _mode == PlanEntryMode.financed ? _rateEntered : null,
      ),
    );
    if (!mounted) return;
    Navigator.of(context).maybePop();
  }

  /// بلاطة طريقة إدخال: نفس شكل البلاطات اللي في التصميم المعتمد، ومربوطة
  /// بالحالة فعلاً — اللمسة بتغيّر `_mode` والنموذج اللي تحتها بيتغيّر معاها.
  Widget _modeTile(String label, IconData icon, PlanEntryMode mode) {
    final bool selected = _mode == mode;
    return Expanded(
      child: GestureDetector(
        key: Key('inst-mode-${mode.name}'),
        onTap: () => setState(() => _mode = mode),
        child: Container(
          height: 62,
          decoration: BoxDecoration(
            color: selected
                ? InstTokens.green.withOpacity(0.10)
                : InstTokens.surface,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: selected
                  ? InstTokens.green.withOpacity(0.60)
                  : InstTokens.border,
            ),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[
              Icon(
                icon,
                size: 18,
                color: selected ? InstTokens.green : InstTokens.muted,
              ),
              const SizedBox(height: 4),
              Text(
                label,
                style: TextStyle(
                  fontSize: 9.5,
                  fontWeight: FontWeight.w600,
                  color: selected ? InstTokens.green : InstTokens.muted,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _markFor(String provider) {
    final String trimmed = provider.trim();
    if (trimmed.isEmpty) return '?';
    if (trimmed == 'CIB' || trimmed.startsWith('CIB')) return 'CIB';
    return _firstLetters(trimmed);
  }

  @override
  Widget build(BuildContext context) {
    final double monthly = _monthly;
    final bool financedMode = _mode == PlanEntryMode.financed;
    // حسابات الفايدة ملهاش لازمة في طريقة «القسط والعدد»، فبتبقى null هناك.
    final FinancedPlanMath? financed = financedMode ? _financed : null;

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: InstTokens.bg,
        body: SafeArea(
          child: Column(
            children: <Widget>[
              const InstTopBar(
                title: 'خطة جديدة',
                subtitle: 'قسط جديد أو اشتراك',
              ),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpace.screen,
                    0,
                    AppSpace.screen,
                    24,
                  ),
                  children: <Widget>[
                    // طريقتين بس، وكل واحدة زرار حقيقي: اللمسة بتغيّر النموذج
                    // اللي تحت. مفيش بلاطة مزينة بتقول «مختار» وهي مش مختارة.
                    Row(
                      children: <Widget>[
                        _modeTile(
                          'القسط والعدد',
                          Icons.tune,
                          PlanEntryMode.monthly,
                        ),
                        const SizedBox(width: 6),
                        _modeTile(
                          'المبلغ والفائدة',
                          Icons.percent,
                          PlanEntryMode.financed,
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.fromLTRB(13, 10, 13, 10),
                      decoration: BoxDecoration(
                        color: InstTokens.surfaceAlt,
                        borderRadius: BorderRadius.circular(13),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: <Widget>[
                          Text(
                            _mode == PlanEntryMode.monthly
                                ? 'القسط الشهري'
                                : 'المبلغ الممول',
                            style: TextStyle(
                              fontSize: 9.5,
                              color: InstTokens.muted,
                            ),
                          ),
                          Row(
                            children: <Widget>[
                              Expanded(
                                child: TextField(
                                  key: const Key('inst-add-amount'),
                                  controller: _amount,
                                  keyboardType: TextInputType.number,
                                  textDirection: TextDirection.ltr,
                                  onChanged: (_) => setState(() {}),
                                  style: TextStyle(
                                    fontSize: 22,
                                    fontWeight: FontWeight.w700,
                                    color: InstTokens.text,
                                  ),
                                  decoration: InputDecoration(
                                    isDense: true,
                                    border: InputBorder.none,
                                    hintText: '0',
                                    hintStyle: TextStyle(
                                      fontSize: 22,
                                      fontWeight: FontWeight.w700,
                                      color: InstTokens.dim,
                                    ),
                                  ),
                                ),
                              ),
                              Icon(
                                Icons.edit_outlined,
                                size: 15,
                                color: InstTokens.dim,
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    if (_mode == PlanEntryMode.financed) ...<Widget>[
                      const SizedBox(height: 10),
                      Container(
                        padding: const EdgeInsets.fromLTRB(13, 10, 13, 10),
                        decoration: BoxDecoration(
                          color: InstTokens.surfaceAlt,
                          borderRadius: BorderRadius.circular(13),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: <Widget>[
                            Text(
                              'نسبة الفائدة % على المبلغ كله مرة واحدة',
                              style: TextStyle(
                                fontSize: 9.5,
                                color: InstTokens.muted,
                              ),
                            ),
                            Row(
                              children: <Widget>[
                                Expanded(
                                  child: TextField(
                                    key: const Key('inst-add-rate'),
                                    controller: _rate,
                                    keyboardType: TextInputType.number,
                                    textDirection: TextDirection.ltr,
                                    onChanged: (_) => setState(() {}),
                                    style: TextStyle(
                                      fontSize: 18,
                                      fontWeight: FontWeight.w700,
                                      color: InstTokens.text,
                                    ),
                                    decoration: InputDecoration(
                                      isDense: true,
                                      border: InputBorder.none,
                                      hintText: '0',
                                      hintStyle: TextStyle(
                                        fontSize: 18,
                                        fontWeight: FontWeight.w700,
                                        color: InstTokens.dim,
                                      ),
                                    ),
                                  ),
                                ),
                                Text(
                                  '%',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: InstTokens.dim,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.fromLTRB(13, 10, 13, 12),
                      decoration: BoxDecoration(
                        color: InstTokens.surfaceAlt,
                        borderRadius: BorderRadius.circular(13),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: <Widget>[
                          Text(
                            'عدد الأقساط',
                            style: TextStyle(
                              fontSize: 9.5,
                              color: InstTokens.muted,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Row(
                            children: <Widget>[
                              for (final int count in _counts) ...<Widget>[
                                GestureDetector(
                                  key: Key('inst-count-$count'),
                                  onTap: () => setState(() => _count = count),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 13,
                                      vertical: 7,
                                    ),
                                    decoration: BoxDecoration(
                                      color: _count == count
                                          ? InstTokens.green.withOpacity(0.16)
                                          : InstTokens.surface,
                                      borderRadius: BorderRadius.circular(11),
                                      border: Border.all(
                                        color: _count == count
                                            ? InstTokens.green.withOpacity(0.60)
                                            : InstTokens.border,
                                      ),
                                    ),
                                    child: Text(
                                      '$count',
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                        color: _count == count
                                            ? InstTokens.green
                                            : InstTokens.muted,
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 6),
                              ],
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),
                    GestureDetector(
                      key: const Key('inst-add-first-date'),
                      onTap: _pickDate,
                      child: Container(
                        padding: const EdgeInsets.fromLTRB(13, 10, 13, 10),
                        decoration: BoxDecoration(
                          color: InstTokens.surfaceAlt,
                          borderRadius: BorderRadius.circular(13),
                        ),
                        child: Row(
                          children: <Widget>[
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: <Widget>[
                                  Text(
                                    'أول قسط',
                                    style: TextStyle(
                                      fontSize: 9.5,
                                      color: InstTokens.muted,
                                    ),
                                  ),
                                  Text(
                                    longArabicDate(_first),
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w600,
                                      color: InstTokens.text,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Icon(
                              Icons.calendar_today_outlined,
                              size: 14,
                              color: InstTokens.dim,
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    GestureDetector(
                      key: const Key('inst-add-provider'),
                      onTap: _pickProvider,
                      child: Container(
                        padding: const EdgeInsets.fromLTRB(13, 10, 13, 10),
                        decoration: BoxDecoration(
                          color: InstTokens.surfaceAlt,
                          borderRadius: BorderRadius.circular(13),
                        ),
                        child: Row(
                          children: <Widget>[
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: <Widget>[
                                  Text(
                                    'الجهة',
                                    style: TextStyle(
                                      fontSize: 9.5,
                                      color: InstTokens.muted,
                                    ),
                                  ),
                                  Row(
                                    children: <Widget>[
                                      if (_provider != null) ...<Widget>[
                                        InstMark(
                                          _markFor(_provider!),
                                          color: InstTokens.blue,
                                          size: 26,
                                        ),
                                        const SizedBox(width: 6),
                                      ],
                                      Text(
                                        _provider ?? 'اختار الجهة',
                                        style: TextStyle(
                                          fontSize: 12.5,
                                          fontWeight: FontWeight.w600,
                                          color: _provider == null
                                              ? InstTokens.dim
                                              : InstTokens.text,
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                            Icon(
                              Icons.expand_more,
                              size: 16,
                              color: InstTokens.dim,
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    Container(
                      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
                      decoration: BoxDecoration(
                        color: InstTokens.green.withOpacity(0.08),
                        borderRadius: BorderRadius.circular(AppRadius.card),
                        border: Border.all(
                          color: InstTokens.green.withOpacity(0.35),
                        ),
                      ),
                      child: Column(
                        children: <Widget>[
                          Row(
                            children: <Widget>[
                              Text(
                                'القسط الشهري',
                                style: TextStyle(
                                  fontSize: 11,
                                  color: InstTokens.muted,
                                ),
                              ),
                              const Spacer(),
                              InstAmount(
                                monthly,
                                key: const Key('inst-add-preview'),
                                size: 17,
                                color: InstTokens.green,
                                suffix: ' ج.م',
                              ),
                            ],
                          ),
                          if (financed != null && _rateGiven) ...<Widget>[
                            const SizedBox(height: 6),
                            Row(
                              children: <Widget>[
                                Text(
                                  'الفائدة',
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: InstTokens.muted,
                                  ),
                                ),
                                const Spacer(),
                                InstAmount(
                                  financed.interest,
                                  key: const Key('inst-add-interest'),
                                  size: 13,
                                  color: InstTokens.text,
                                  suffix: ' ج.م',
                                ),
                              ],
                            ),
                          ],
                          const SizedBox(height: 6),
                          Row(
                            children: <Widget>[
                              Text(
                                'الإجمالي',
                                style: TextStyle(
                                  fontSize: 11,
                                  color: InstTokens.muted,
                                ),
                              ),
                              const Spacer(),
                              InstAmount(
                                _total,
                                key: const Key('inst-add-total'),
                                size: 13,
                                color: InstTokens.text,
                                suffix: ' ج.م',
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Row(
                            children: <Widget>[
                              Text(
                                'آخر قسط',
                                style: TextStyle(
                                  fontSize: 11,
                                  color: InstTokens.muted,
                                ),
                              ),
                              const Spacer(),
                              Text(
                                longArabicDate(addMonths(_first, _count - 1)),
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w600,
                                  color: InstTokens.text,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          if (financed == null)
                            Text(
                              'الرسوم والفوايد مش محسوبة — بتتضاف لما البنك يبعتها.',
                              style: TextStyle(
                                fontSize: 10,
                                color: InstTokens.dim,
                              ),
                            )
                          else if (!_rateGiven)
                            Text(
                              'مفيش نسبة متسجلة — الخطة على المبلغ من غير فايدة. '
                              'اكتب النسبة لو البنك قالها.',
                              key: Key('inst-add-no-rate'),
                              style: TextStyle(
                                fontSize: 10,
                                color: InstTokens.dim,
                              ),
                            )
                          else
                            Text(
                              financed.lastDifference.abs() < 0.005
                                  ? 'آخر قسط = القسط الشهري بالظبط.'
                                  : 'آخر قسط ${formatMoney(financed.lastInstalment)}، '
                                        'بياخد فرق القرش عشان مجموع الأقساط يساوي الإجمالي بالظبط.',
                              key: const Key('inst-add-last-diff'),
                              style: TextStyle(
                                fontSize: 10,
                                color: InstTokens.dim,
                              ),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                    InstPrimaryButton(
                      keyName: 'inst-add-save',
                      label: 'احفظ الخطة',
                      onPressed: (_canSave && !_saving) ? _save : null,
                    ),
                    const SizedBox(height: 14),
                    Container(
                      padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
                      decoration: BoxDecoration(
                        color: InstTokens.surface,
                        borderRadius: BorderRadius.circular(AppRadius.card),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            'أو اختر شركة تقسيط',
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              color: InstTokens.text,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'بتفتح الخطة باسمها، والقسط بيتسجل تحت الجهة دي.',
                            style: TextStyle(
                              fontSize: 9.5,
                              color: InstTokens.dim,
                            ),
                          ),
                          const SizedBox(height: 10),
                          Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: <Widget>[
                              for (final String name in _bnpl)
                                GestureDetector(
                                  key: Key('inst-bnpl-$name'),
                                  onTap: () => setState(() => _provider = name),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 6,
                                    ),
                                    decoration: BoxDecoration(
                                      color: _provider == name
                                          ? InstTokens.green.withOpacity(0.10)
                                          : InstTokens.surfaceAlt,
                                      borderRadius: BorderRadius.circular(12),
                                      border: Border.all(
                                        color: _provider == name
                                            ? InstTokens.green.withOpacity(0.55)
                                            : InstTokens.border,
                                      ),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: <Widget>[
                                        if (instalmentProviderFor(name)
                                                ?.hasMark ??
                                            false)
                                          InstalmentMark(
                                            provider: instalmentProviderFor(
                                              name,
                                            )!,
                                            size: 22,
                                          ),
                                        if (instalmentProviderFor(name)
                                                ?.hasMark ??
                                            false)
                                          const SizedBox(width: 6),
                                        Text(
                                          name,
                                          style: TextStyle(
                                            fontSize: 10.5,
                                            fontWeight: FontWeight.w600,
                                            color: _provider == name
                                                ? InstTokens.green
                                                : InstTokens.muted,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
