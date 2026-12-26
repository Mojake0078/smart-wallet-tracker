// أدوات التحليلات التلاتة: الفواتير والاشتراكات، توقع الرصيد، تقويم الالتزامات.
//
// كل الأرقام هنا جاية من `commitments.dart` (الحساب) — الملف ده بيرسم بس.
// مفيش رقم بيتكتب بالإيد في الشاشة، ومفيش حالة «تحميل» بتتلبّس على «مفيش
// بيانات»: الصفر رقم حقيقي وبيتعرض كصفر مع سببه.
//
// الأدوات التلاتة دي بتبصّ قدام، عشان كده ليها مداها هي (٣٠ يوم، وشهر في
// التقويم) ومابتتبعش فلتر الفترة اللي بيحكم أرقام الماضي في التحليلات.
import 'package:flutter/material.dart';

import 'app_icons.dart';
import 'arabic_plural.dart';
import 'app_colors.dart';
import 'commitments.dart';
import 'instalments.dart';
import 'money_format.dart';

/// لون «قريب»: كهرماني مقروء على الفاتح والغامق.
Color _soonColor(BuildContext context) =>
    Theme.of(context).brightness == Brightness.dark
    ? const Color(0xFFFBBF24)
    : const Color(0xFF92400E);

/// لون الالتزام حسب حالته.
Color _dueColor(BuildContext context, Commitment c, DateTime today) {
  if (c.isLate(today)) return AppColors.debit(context);
  if (c.isDueSoon(today)) return _soonColor(context);
  return AppColors.secondaryText(context);
}

/// «متأخر 3 أيام» / «النهاردة» / «بعد 4 أيام».
String dueLabel(Commitment c, DateTime today) {
  final int days = c.daysFrom(today);
  if (days < 0) return 'متأخر ${daysCount(-days)}';
  if (days == 0) return 'النهاردة';
  if (days == 1) return 'بكرة';
  return 'بعد ${daysCount(days)}';
}

/// عدد الأيام بالعربي الصح: 3-10 «أيام»، والباقي «يوم».
String daysCount(int n) => n >= 3 && n <= 10 ? '$n أيام' : '$n يوم';

/// تاريخ بالشكل اللي التطبيق بيكتب بيه: 12/01/2027.
String shortDate(DateTime d) =>
    '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';

/// اسم الشهر بالعربي مع السنة.
const List<String> kMonthNamesAr = <String>[
  'يناير',
  'فبراير',
  'مارس',
  'أبريل',
  'مايو',
  'يونيو',
  'يوليو',
  'أغسطس',
  'سبتمبر',
  'أكتوبر',
  'نوفمبر',
  'ديسمبر',
];

String monthLabel(DateTime month) =>
    '${kMonthNamesAr[month.month - 1]} ${month.year}';

/// أول أيام الأسبوع زي ما التقويم بيعرضها (السبت أول يوم).
const List<String> kWeekdayLabelsAr = <String>[
  'سبت',
  'حد',
  'اتنين',
  'تلات',
  'أربع',
  'خميس',
  'جمعة',
];

/// الكارت اللي كل حاجة بتقعد جواه في التحليلات: نفس الشكل، نفس الحدود.
class _ToolCard extends StatelessWidget {
  const _ToolCard({required this.child, this.padding = 16});

  final Widget child;
  final double padding;

  @override
  Widget build(BuildContext context) => Container(
    padding: EdgeInsets.all(padding),
    decoration: BoxDecoration(
      color: Theme.of(context).colorScheme.surfaceContainerLow,
      borderRadius: BorderRadius.circular(20),
    ),
    child: child,
  );
}

/// صف التزام واحد: علامة، اسم، تفصيلة، ومبلغ مع حالته.
class CommitmentRow extends StatelessWidget {
  const CommitmentRow({
    super.key,
    required this.commitment,
    required this.today,
    this.showDue = true,
  });

  final Commitment commitment;
  final DateTime today;
  final bool showDue;

  @override
  Widget build(BuildContext context) {
    final Color due = _dueColor(context, commitment, today);
    final String detail = commitment.isInstalment
        ? 'قسط ${commitment.instalmentIndex} من ${commitment.instalmentsTotal}'
        : 'اشتراك شهري';
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: <Widget>[
          Container(
            width: 34,
            height: 34,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: due.withOpacity(0.12),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              commitment.mark,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.bold,
                color: due,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  commitment.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  showDue ? '$detail · ${dueLabel(commitment, today)}' : detail,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 10.5, color: due),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          MoneyText(
            formatMoney(commitment.amount, decimals: false),
            textDirection: TextDirection.ltr,
            style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold),
          ),
        ],
      ),
    );
  }
}

/// قسم «الالتزامات والرصيد» في صفحة التحليلات: تلات صفوف بتفتح التلات أدوات.
class CommitmentsSection extends StatelessWidget {
  const CommitmentsSection({
    super.key,
    required this.plans,
    required this.subscriptions,
    required this.accounts,
    required this.transactions,
    required this.onOpenBills,
    required this.onOpenForecast,
    required this.onOpenCalendar,
    this.now,
  });

  final List<InstalmentPlan> plans;
  final List<Map<String, dynamic>> subscriptions;
  final List<Map<String, dynamic>> accounts;
  final List<Map<String, dynamic>> transactions;
  final VoidCallback onOpenBills;
  final VoidCallback onOpenForecast;
  final VoidCallback onOpenCalendar;
  final DateTime? now;

  @override
  Widget build(BuildContext context) {
    final DateTime today = dayStart(now ?? forecastClock());
    final List<Commitment> upcoming = upcomingCommitments(
      plans: plans,
      subscriptions: subscriptions,
      from: today,
      to: today.add(const Duration(days: kCommitmentHorizonDays)),
    );
    final BalanceForecast forecast = forecastBalance(
      accounts: accounts,
      transactions: transactions,
      plans: plans,
      subscriptions: subscriptions,
      now: today,
    );
    final String billsLine = upcoming.isEmpty
        ? 'مفيش استحقاق خلال $kCommitmentHorizonDays يوم.'
        : 'خلال $kCommitmentHorizonDays يوم: '
              '${arabicCount(upcoming.length, one: 'استحقاق واحد', two: 'استحقاقين', few: 'استحقاقات', many: 'استحقاق')} '
              'بإجمالي ${formatMoney(forecast.committedTotal, decimals: false)}';
    final String forecastLine = forecast.openAccounts == 0
        ? 'محتاج حساب مسجّل الأول عشان يبقى فيه رصيد نبدأ منه.'
        : 'بعد $kCommitmentHorizonDays يوم: '
              '${formatMoney(forecast.projected, decimals: false)}';
    final String calendarLine = upcoming.isEmpty
        ? 'الشهر فاضي من الالتزامات.'
        : 'أقرب استحقاق: ${upcoming.first.name}، '
              '${shortDate(upcoming.first.dueDate)}';

    Widget row(
      Key key,
      IconData icon,
      String title,
      String subtitle,
      VoidCallback onTap,
    ) => InkWell(
      key: key,
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Row(
          children: <Widget>[
            Icon(icon, size: 20, color: AppColors.secondaryText(context)),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: TextStyle(
                      fontSize: 11,
                      color: AppColors.secondaryText(context),
                    ),
                  ),
                ],
              ),
            ),
            Icon(
              AppIcons.caretLeft,
              size: 18,
              color: AppColors.secondaryText(context),
            ),
          ],
        ),
      ),
    );

    return _ToolCard(
      padding: 14,
      child: Column(
        key: const Key('commitments-section'),
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const Text(
            'الالتزامات والرصيد',
            style: TextStyle(fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 2),
          Text(
            'أرقام قدام، من خطط الأقساط والاشتراكات المثبتة عندك.',
            style: TextStyle(
              fontSize: 11,
              color: AppColors.secondaryText(context),
            ),
          ),
          row(
            const Key('open-bills'),
            Icons.receipt_long_outlined,
            'الفواتير والاشتراكات',
            billsLine,
            onOpenBills,
          ),
          row(
            const Key('open-forecast'),
            Icons.trending_down_outlined,
            'توقع رصيدك',
            forecastLine,
            onOpenForecast,
          ),
          row(
            const Key('open-calendar'),
            Icons.calendar_month_outlined,
            'تقويم الالتزامات',
            calendarLine,
            onOpenCalendar,
          ),
        ],
      ),
    );
  }
}

/// صفحة الفواتير والاشتراكات: الالتزامات المؤكدة كلها في قايمة واحدة.
///
/// مابتنشئش اشتراك ومابتأكّدش اقتراح: ده شغل صفحة «الاشتراكات» اللي موجودة،
/// والصفحة دي بتوصلها. الجديد هنا إن القسط والاشتراك بيتقروا مع بعض بالتاريخ.
class BillsPage extends StatelessWidget {
  const BillsPage({
    super.key,
    required this.plans,
    required this.subscriptions,
    required this.onOpenSubscriptions,
    this.now,
    this.horizonDays = kCommitmentHorizonDays,
  });

  final List<InstalmentPlan> plans;
  final List<Map<String, dynamic>> subscriptions;
  final VoidCallback onOpenSubscriptions;
  final DateTime? now;
  final int horizonDays;

  @override
  Widget build(BuildContext context) {
    final DateTime today = dayStart(now ?? DateTime.now());
    final Color secondary = AppColors.secondaryText(context);
    final List<Commitment> upcoming = upcomingCommitments(
      plans: plans,
      subscriptions: subscriptions,
      from: today,
      to: today.add(Duration(days: horizonDays)),
    );
    final double monthly = monthlyCommitments(
      plans: plans,
      subscriptions: subscriptions,
    );
    final double horizonTotal = upcoming.fold<double>(
      0,
      (double s, Commitment c) => s + c.amount,
    );
    final int late = upcoming.where((Commitment c) => c.isLate(today)).length;
    final int subsCount = upcoming
        .where((Commitment c) => c.kind == CommitmentKind.subscription)
        .length;
    final int planCount = upcoming
        .where((Commitment c) => c.kind == CommitmentKind.instalment)
        .length;

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        appBar: AppBar(title: const Text('الفواتير والاشتراكات')),
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: <Widget>[
            _ToolCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    'التزامك الشهري',
                    style: TextStyle(
                      fontSize: 11,
                      color: AppColors.secondaryText(context),
                    ),
                  ),
                  const SizedBox(height: 4),
                  MoneyText(
                    formatMoney(monthly, decimals: false),
                    key: const Key('bills-monthly-total'),
                    textDirection: TextDirection.ltr,
                    style: const TextStyle(
                      fontSize: 26,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'أقساط الخطط النشطة + الاشتراكات المفعّلة، كل شهر.',
                    style: TextStyle(
                      fontSize: 11,
                      color: AppColors.secondaryText(context),
                    ),
                  ),
                  const Divider(height: 20),
                  Text(
                    upcoming.isEmpty
                        ? 'مفيش استحقاق خلال $horizonDays يوم.'
                        : 'مستحقة خلال $horizonDays يوم: '
                              '${formatMoney(horizonTotal, decimals: false)} — '
                              '${arabicCount(planCount, one: 'قسط واحد', two: 'قسطين', few: 'أقساط', many: 'قسط')} '
                              'و${arabicCount(subsCount, one: 'اشتراك واحد', two: 'اشتراكين', few: 'اشتراكات', many: 'اشتراك')}',
                    key: const Key('bills-horizon-summary'),
                    style: TextStyle(fontSize: 11.5, color: secondary),
                  ),
                  if (late > 0) ...<Widget>[
                    const SizedBox(height: 4),
                    Text(
                      'منهم ${arabicCount(late, one: 'واحد متأخر', two: 'اتنين متأخرين', few: 'متأخرين', many: 'متأخر')} — تحت بعلامة حمراء.',
                      key: const Key('bills-late-note'),
                      style: TextStyle(
                        fontSize: 11,
                        color: AppColors.debit(context),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: <Widget>[
                const Expanded(
                  child: Text(
                    'جاي في المدى',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                ),
                TextButton(
                  key: const Key('bills-manage-subscriptions'),
                  onPressed: onOpenSubscriptions,
                  child: const Text('إدارة الاشتراكات'),
                ),
              ],
            ),
            if (upcoming.isEmpty)
              _ToolCard(
                child: Text(
                  'مفيش فواتير ولا أقساط مسجّلة في المدى ده.\n'
                  'الاشتراك بيتضاف من صفحة «الاشتراكات» بعد ما تأكّد الاقتراح، '
                  'والقسط بيتضاف من «الأقساط».',
                  key: const Key('bills-empty'),
                  style: TextStyle(
                    fontSize: 12,
                    color: AppColors.secondaryText(context),
                  ),
                ),
              )
            else
              _ToolCard(
                padding: 8,
                child: Column(
                  key: const Key('bills-list'),
                  children: <Widget>[
                    for (final Commitment c in upcoming)
                      CommitmentRow(commitment: c, today: today),
                  ],
                ),
              ),
            const SizedBox(height: 16),
            Text(
              'الاقتراحات اللي لسه محتاجة تأكيد مش هنا: دي بتظهر في صفحة '
              '«الاشتراكات» بس، ومابتدخلش في أي مجموع فوق لحد ما تثبّتها.',
              style: TextStyle(
                fontSize: 11,
                color: AppColors.secondaryText(context),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// صفحة توقع الرصيد: رقم واحد، وتحته كل رقم دخل فيه.
class BalanceForecastPage extends StatelessWidget {
  const BalanceForecastPage({
    super.key,
    required this.accounts,
    required this.transactions,
    required this.plans,
    required this.subscriptions,
    this.now,
    this.horizonDays = kCommitmentHorizonDays,
  });

  final List<Map<String, dynamic>> accounts;
  final List<Map<String, dynamic>> transactions;
  final List<InstalmentPlan> plans;
  final List<Map<String, dynamic>> subscriptions;
  final DateTime? now;
  final int horizonDays;

  @override
  Widget build(BuildContext context) {
    final BalanceForecast f = forecastBalance(
      accounts: accounts,
      transactions: transactions,
      plans: plans,
      subscriptions: subscriptions,
      now: now,
      horizonDays: horizonDays,
    );
    final Color secondary = AppColors.secondaryText(context);

    Widget basis(
      Key key,
      String label,
      String amount,
      String note, {
      Color? amountColor,
    }) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(label, style: const TextStyle(fontSize: 12.5)),
                const SizedBox(height: 2),
                Text(note, style: TextStyle(fontSize: 10.5, color: secondary)),
              ],
            ),
          ),
          const SizedBox(width: 10),
          MoneyText(
            amount,
            key: key,
            textDirection: TextDirection.ltr,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.bold,
              color: amountColor,
            ),
          ),
        ],
      ),
    );

    final String projectedText = f.openAccounts == 0
        ? '—'
        : formatMoney(f.projected, decimals: false);

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        appBar: AppBar(title: const Text('توقع رصيدك')),
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: <Widget>[
            _ToolCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    'الرصيد المتوقع في ${shortDate(f.to)}',
                    style: TextStyle(fontSize: 11, color: secondary),
                  ),
                  const SizedBox(height: 4),
                  MoneyText(
                    projectedText,
                    key: const Key('forecast-projected'),
                    textDirection: TextDirection.ltr,
                    style: TextStyle(
                      fontSize: 30,
                      fontWeight: FontWeight.bold,
                      color: f.projected < 0
                          ? AppColors.debit(context)
                          : AppColors.credit(context),
                    ),
                  ),
                  const SizedBox(height: 6),
                  if (f.openAccounts == 0)
                    Text(
                      'مفيش حسابات مسجّلة، فمفيش رصيد نبدأ منه. التوقع بيبدأ '
                      'من أرصدة حساباتك في التطبيق.',
                      key: const Key('forecast-no-accounts'),
                      style: TextStyle(fontSize: 11.5, color: secondary),
                    )
                  else
                    Text(
                      'لو صرفك المتغيّر وقف: '
                      '${formatMoney(f.withoutVariableSpend, decimals: false)}',
                      key: const Key('forecast-without-variable'),
                      style: TextStyle(fontSize: 11.5, color: secondary),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            const Text(
              'الأساس',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            _ToolCard(
              child: Column(
                children: <Widget>[
                  basis(
                    const Key('forecast-basis-balance'),
                    'رصيدك المسجّل دلوقتي',
                    formatMoney(f.startBalance, decimals: false),
                    f.openAccounts == 0
                        ? 'مفيش حساب مفتوح'
                        : 'مجموع ${f.openAccounts} حساب مفتوح',
                  ),
                  basis(
                    const Key('forecast-basis-commitments'),
                    'التزامات الـ${f.horizonDays} يوم',
                    '-${formatMoney(f.committedTotal, decimals: false)}',
                    f.commitments.isEmpty
                        ? 'مفيش أقساط ولا اشتراكات مستحقة'
                        : '${arabicCount(f.commitments.length, one: 'استحقاق واحد', two: 'استحقاقين', few: 'استحقاقات', many: 'استحقاق')} '
                              'بمواعيدها',
                    amountColor: AppColors.debit(context),
                  ),
                  basis(
                    const Key('forecast-basis-variable'),
                    'صرفك المتغيّر المتوقع',
                    '-${formatMoney(f.variableSpend, decimals: false)}',
                    f.hasSpendingHistory
                        ? '${formatMoney(f.averageDailySpend, decimals: false)} '
                              'في اليوم × ${daysCount(f.horizonDays)}، من متوسط آخر '
                              '${daysCount(f.sampleDays)}'
                        : 'مفيش صرف مسجّل في آخر $kForecastSampleDays يوم، '
                              'فالمتوسط صفر',
                    amountColor: AppColors.debit(context),
                  ),
                  basis(
                    const Key('forecast-basis-income'),
                    'دخل جديد',
                    '0',
                    'مفيش دخل مفترض: أي دخل جاي بيزوّد الرقم، مش بينقصه',
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            if (!f.hasSpendingHistory)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Text(
                  'التوقع ده بيخصم الالتزامات بس: مفيش صرف مسجّل في آخر '
                  '$kForecastSampleDays يوم نحسب منه متوسط.',
                  key: const Key('forecast-no-history'),
                  style: TextStyle(fontSize: 11.5, color: secondary),
                ),
              ),
            Text(
              'التوقع مش وعد، ده الرقم لو النمط اللي في سجلك كمّل. '
              'الأرقام دي فلوس متاحة في الحسابات اللي مسجّلة في التطبيق، '
              'مش صافي ثروتك، ومش فيها أي مستحق مش مسجّل كخطة قسط.',
              key: const Key('forecast-caveat'),
              style: TextStyle(fontSize: 11, color: secondary),
            ),
            if (f.commitments.isNotEmpty) ...<Widget>[
              const SizedBox(height: 18),
              const Text(
                'اللي اتحسب في الالتزامات',
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 6),
              _ToolCard(
                padding: 8,
                child: Column(
                  key: const Key('forecast-commitments'),
                  children: <Widget>[
                    for (final Commitment c in f.commitments)
                      CommitmentRow(commitment: c, today: f.from),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// صفحة تقويم الالتزامات: شهر بشهر، واليوم اللي عليه استحقاق معلام.
class CommitmentsCalendarPage extends StatefulWidget {
  const CommitmentsCalendarPage({
    super.key,
    required this.plans,
    required this.subscriptions,
    this.now,
  });

  final List<InstalmentPlan> plans;
  final List<Map<String, dynamic>> subscriptions;
  final DateTime? now;

  @override
  State<CommitmentsCalendarPage> createState() =>
      _CommitmentsCalendarPageState();
}

class _CommitmentsCalendarPageState extends State<CommitmentsCalendarPage> {
  late final DateTime _today = dayStart(widget.now ?? DateTime.now());
  late DateTime _month = DateTime(_today.year, _today.month);
  DateTime? _selected;

  /// التقويم بيلفّ على كل الالتزامات، مش على المدى: الشهر اللي بعد الجاي
  /// ليه استحقاقه برضه. المدى الطويل هنا مابيضرّش لأنه عرض بس.
  List<Commitment> get _all => upcomingCommitments(
    plans: widget.plans,
    subscriptions: widget.subscriptions,
    from: _today,
    to: DateTime(_today.year + 3, _today.month, _today.day),
  );

  void _shiftMonth(int delta) {
    setState(() {
      _month = DateTime(_month.year, _month.month + delta);
      _selected = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final Color secondary = AppColors.secondaryText(context);
    final List<Commitment> all = _all;
    final List<Commitment> inMonth = commitmentsInMonth(all, _month);
    final Map<DateTime, List<Commitment>> byDay = <DateTime, List<Commitment>>{
      for (final CommitmentDay d in commitmentsByDay(inMonth)) d.day: d.items,
    };
    final double monthTotal = inMonth.fold<double>(
      0,
      (double s, Commitment c) => s + c.amount,
    );
    // المتأخر اللي لسه ما اتدفعش بيفضل ظاهر في أي شهر: علامة على خلية
    // النهاردة، وسطر أحمر تحت التقويم. المتأخر اللي بيختفي من التقويم أسوأ من
    // مفيش تقويم.
    final List<Commitment> lateUnpaid = <Commitment>[
      for (final Commitment c in all)
        if (c.isLate(_today)) c,
    ];
    final double lateTotal = lateUnpaid.fold<double>(
      0,
      (double s, Commitment c) => s + c.amount,
    );
    final List<Commitment> shown = _selected == null
        ? inMonth
        : <Commitment>[
            ...?byDay[_selected],
            if (_selected == _today) ...lateUnpaid,
          ];
    final List<DateTime?> cells = calendarCells(_month);
    final List<Commitment> next30 = upcomingCommitments(
      plans: widget.plans,
      subscriptions: widget.subscriptions,
      from: _today,
      to: _today.add(const Duration(days: kCommitmentHorizonDays)),
    );

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        appBar: AppBar(title: const Text('تقويم الالتزامات')),
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: <Widget>[
            _ToolCard(
              child: Column(
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      IconButton(
                        key: const Key('calendar-prev'),
                        onPressed: () => _shiftMonth(-1),
                        icon: const Icon(Icons.chevron_left),
                        tooltip: 'الشهر اللي فات',
                      ),
                      Expanded(
                        child: Column(
                          children: <Widget>[
                            Text(
                              monthLabel(_month),
                              key: const Key('calendar-month-label'),
                              style: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            Text(
                              inMonth.isEmpty
                                  ? 'مفيش استحقاق في الشهر ده'
                                  : '${arabicCount(inMonth.length, one: 'استحقاق واحد', two: 'استحقاقين', few: 'استحقاقات', many: 'استحقاق')} · '
                                        '${formatMoney(monthTotal, decimals: false)}',
                              key: const Key('calendar-month-summary'),
                              style: TextStyle(
                                fontSize: 10.5,
                                color: secondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        key: const Key('calendar-next'),
                        onPressed: () => _shiftMonth(1),
                        icon: const Icon(Icons.chevron_right),
                        tooltip: 'الشهر الجاي',
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: <Widget>[
                      for (final String label in kWeekdayLabelsAr)
                        Expanded(
                          child: Center(
                            child: Text(
                              label,
                              style: TextStyle(fontSize: 10, color: secondary),
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Column(
                    key: const Key('calendar-grid'),
                    children: <Widget>[
                      for (int row = 0; row < cells.length ~/ 7; row++)
                        Row(
                          children: <Widget>[
                            for (int col = 0; col < 7; col++)
                              Expanded(
                                child: _dayCell(
                                  cells[row * 7 + col],
                                  byDay,
                                  lateUnpaid,
                                  secondary,
                                ),
                              ),
                          ],
                        ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  // مفتاح الألوان: نقطة من غير معنى هي زينة.
                  Text(
                    lateUnpaid.isEmpty
                        ? 'الكهرماني: مستحق خلال أسبوع · الأخضر: بعد كده'
                        : 'الكهرماني: مستحق خلال أسبوع · الأخضر: بعد كده · الأحمر: متأخر',
                    key: const Key('calendar-legend'),
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 10, color: secondary),
                  ),
                  if (lateUnpaid.isNotEmpty) ...<Widget>[
                    const SizedBox(height: 4),
                    Text(
                      'متأخر لسه ما اتدفعش: ${formatMoney(lateTotal, decimals: false)} — '
                      'معلّم على النهاردة',
                      key: const Key('calendar-late-note'),
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 10.5,
                        color: AppColors.debit(context),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    _selected == null
                        ? 'استحقاقات ${monthLabel(_month)}'
                        : 'استحقاقات ${shortDate(_selected!)}',
                    key: const Key('calendar-list-title'),
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                if (_selected != null)
                  TextButton(
                    key: const Key('calendar-clear-selection'),
                    onPressed: () => setState(() => _selected = null),
                    child: const Text('كل الشهر'),
                  ),
              ],
            ),
            const SizedBox(height: 6),
            if (shown.isEmpty)
              _ToolCard(
                child: Text(
                  _selected == null
                      ? 'مفيش أقساط ولا اشتراكات مستحقة في الشهر ده. '
                            'ده صفر حقيقي، مش تحميل.'
                      : 'اليوم ده مفيهوش استحقاق.',
                  key: const Key('calendar-empty'),
                  style: TextStyle(fontSize: 12, color: secondary),
                ),
              )
            else
              _ToolCard(
                padding: 8,
                child: Column(
                  key: const Key('calendar-list'),
                  children: <Widget>[
                    for (final Commitment c in shown)
                      CommitmentRow(commitment: c, today: _today),
                  ],
                ),
              ),
            const SizedBox(height: 14),
            Text(
              next30.isEmpty
                  ? 'مفيش استحقاق خلال $kCommitmentHorizonDays يوم.'
                  : 'إجمالي $kCommitmentHorizonDays يوم الجاية: '
                        '${formatMoney(next30.fold<double>(0, (double s, Commitment c) => s + c.amount), decimals: false)}',
              key: const Key('calendar-next30'),
              style: TextStyle(fontSize: 11.5, color: secondary),
            ),
          ],
        ),
      ),
    );
  }

  Widget _dayCell(
    DateTime? day,
    Map<DateTime, List<Commitment>> byDay,
    List<Commitment> lateUnpaid,
    Color secondary,
  ) {
    if (day == null) return const SizedBox(height: 44);
    final List<Commitment> items = <Commitment>[
      ...?byDay[day],
      if (day == _today) ...lateUnpaid,
    ];
    final bool isToday = day == _today;
    final bool isSelected = _selected == day;
    // أخضر التطبيق، مش colorScheme.primary: الثيم بيحدد primaryColor بس،
    // وcolorScheme.primary فاضل بنفسجي ماتيريال الافتراضي اللي مش هوية التطبيق.
    final Color accent = AppColors.credit(context);
    return InkWell(
      key: Key('calendar-day-${day.year}-${day.month}-${day.day}'),
      onTap: items.isEmpty
          ? null
          : () => setState(() => _selected = isSelected ? null : day),
      borderRadius: BorderRadius.circular(10),
      child: Container(
        height: 44,
        margin: const EdgeInsets.all(2),
        decoration: BoxDecoration(
          color: isSelected
              ? accent.withOpacity(0.14)
              : (isToday ? accent.withOpacity(0.06) : null),
          borderRadius: BorderRadius.circular(10),
          border: isToday ? Border.all(color: accent, width: 1) : null,
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: <Widget>[
            Text(
              '${day.day}',
              style: TextStyle(
                fontSize: 11,
                fontWeight: isToday ? FontWeight.bold : FontWeight.normal,
                color: isToday ? accent : (items.isEmpty ? secondary : null),
              ),
            ),
            const SizedBox(height: 3),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: <Widget>[
                for (final Commitment c in items.take(3))
                  Container(
                    width: 5,
                    height: 5,
                    margin: const EdgeInsets.symmetric(horizontal: 1),
                    decoration: BoxDecoration(
                      color: c.isLate(_today)
                          ? AppColors.debit(context)
                          : (c.isDueSoon(_today)
                                ? _soonColor(context)
                                : accent),
                      shape: BoxShape.circle,
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
