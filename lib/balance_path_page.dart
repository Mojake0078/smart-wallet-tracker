// صفحة مسار الرصيد: الرصيد المتوقع كل يوم لـ ٤٥ يوم قدام، والالتزامات اللي
// بتنزّله، وتوقع آخر الشهر فوقهم.
//
// الشاشة بترسم [BalancePath] بس — الحساب كله في money_truth.dart. والشاشة
// بتقول افتراضاتها مع الرقم: المعدل اللي بنى عليه، وعيّنة الأيام اللي جابه
// منها، وإنه مفيش دخل جديد محسوب. مسار من غير افتراضاته بيبقى وعد، مش توقع.
import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'app_colors.dart';
import 'app_icons.dart';
import 'app_theme.dart';
import 'commitments.dart';
import 'income_reminders.dart';
import 'money_format.dart';
import 'money_truth.dart';
import 'recurring_income.dart';
import 'renewal_notifications.dart';
import 'month_compare.dart';

class BalancePathPage extends StatelessWidget {
  const BalancePathPage({
    super.key,
    required this.path,
    required this.monthEnd,
    this.incomeReminders,
  });

  final BalancePath path;
  final MonthEndProjection monthEnd;

  /// جدولة تذكير الدخل. null في الاختبارات اللي مش عايزة تلمس قناة أندرويد.
  final IncomeReminderScheduler? incomeReminders;

  /// بيطلب الإذن، وبعدين بيجدول. الرد بيتقال للمستخدم بالحرف: الإذن مرفوض،
  /// أو مفيش حاجة تتحسب، أو اتظبط.
  Future<void> _enableIncomeReminders(BuildContext context) async {
    final IncomeReminderScheduler? scheduler = incomeReminders;
    if (scheduler == null) return;
    final ReminderToggleResult permission = await scheduler.ensurePermission();
    if (!context.mounted) return;
    String message;
    if (permission != ReminderToggleResult.granted) {
      message = switch (permission) {
        ReminderToggleResult.permanentlyDenied =>
          'الإذن مرفوض نهائيًا، فمفيش تذكير هيوصلك. فعّله من إعدادات النظام.',
        ReminderToggleResult.failed =>
          'مش عارف أطلب إذن الإشعارات دلوقتي، فمفيش تذكير اتظبط.',
        _ =>
          'الإذن مرفوض، فمفيش تذكير هيوصلك. تقدر تسمح بيه من إعدادات النظام.',
      };
    } else {
      final List<PlannedIncomeReminder> plan = planIncomeReminders(
        path.incomes,
        now: path.from,
      );
      if (plan.isEmpty) {
        message = 'مفيش تذكير جاي يتظبط: كل الدخل المتوقع معاده قريب أو فات.';
      } else {
        final bool ok = await scheduler.scheduleAll(plan);
        message = ok
            ? 'اتظبط ${plan.length} تذكير قبل الدخل المتوقع.'
            : 'الإذن موجود، بس النظام رفض الجدولة، فمفيش تذكير اتظبط.';
      }
    }
    if (!context.mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final Color secondary = AppColors.secondaryText(context);
    return Scaffold(
      appBar: AppBar(title: const Text('مسار الرصيد ٤٥ يوم')),
      body: ListView(
        key: const Key('balance-path-list'),
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
        children: <Widget>[
          _MonthEndCard(path: path, monthEnd: monthEnd),
          const SizedBox(height: 14),
          if (path.incomes.isNotEmpty) ...<Widget>[
            _ExpectedIncomeCard(
              path: path,
              onEnableReminders: incomeReminders == null
                  ? null
                  : () => _enableIncomeReminders(context),
            ),
            const SizedBox(height: 14),
          ],
          if (!path.hasNumber)
            _GapCard(path: path)
          else ...<Widget>[
            _PathChartCard(path: path),
            const SizedBox(height: 14),
            if (path.commitments.isNotEmpty) _CommitmentsCard(path: path),
            const SizedBox(height: 14),
            _WeeksCard(path: path),
            const SizedBox(height: 14),
          ],
          Text(
            path.incomes.isEmpty
                ? 'الحساب من بياناتك المسجّلة: رصيد الحسابات المفتوحة، وصرفك '
                      'المعتاد (${formatMoney(path.averageDailySpend)} في اليوم '
                      'من آخر ${path.sampleDays} يوم)، والأقساط والاشتراكات '
                      'الجاية. مفيش دخل جديد محسوب، وأي دخل بيوصل بيتحسب لما '
                      'رسالته تدخل.'
                : 'الحساب من بياناتك المسجّلة: رصيد الحسابات المفتوحة، وصرفك '
                      'المعتاد (${formatMoney(path.averageDailySpend)} في اليوم '
                      'من آخر ${path.sampleDays} يوم)، والأقساط والاشتراكات '
                      'الجاية، والدخل المتكرر اللي التطبيق شافه بينزل في نفس '
                      'اليوم من الشهر. الدخل المتوقع ظاهر على المسار بس — رقم '
                      '«تقدر تصرف النهاردة» ما بيحسبوش قبل ما الفلوس توصل.',
            style: TextStyle(fontSize: 11.5, color: secondary, height: 1.6),
          ),
        ],
      ),
    );
  }
}

/// كارت آخر الشهر: الرقم، والمعدل اللي بنى عليه، والالتزامات.
class _MonthEndCard extends StatelessWidget {
  const _MonthEndCard({required this.path, required this.monthEnd});

  final BalancePath path;
  final MonthEndProjection monthEnd;

  @override
  Widget build(BuildContext context) {
    final Color secondary = AppColors.secondaryText(context);
    final Color ink = Theme.of(context).colorScheme.onSurface;
    final bool negative = monthEnd.projected < 0;
    return Container(
      key: const Key('month-end-card'),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: negative
              ? AppColors.debit(context).withOpacity(0.5)
              : kBrandGreen.withOpacity(0.3),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            'توقع آخر الشهر (${monthEnd.monthEnd.day} '
            '${kArabicMonths[monthEnd.monthEnd.month - 1]})',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: secondary,
            ),
          ),
          const SizedBox(height: 6),
          if (!monthEnd.hasNumber)
            Text(
              'مفيش صرف مسجّل في آخر ٣٠ يوم، فمفيش معدل أبني عليه توقع.',
              key: const Key('month-end-gap'),
              style: TextStyle(fontSize: 13, color: secondary, height: 1.5),
            )
          else ...<Widget>[
            MoneyText(
              formatMoney(monthEnd.projected),
              key: const Key('month-end-amount'),
              textDirection: TextDirection.ltr,
              style: TextStyle(
                fontSize: 30,
                fontWeight: FontWeight.bold,
                color: negative ? AppColors.debit(context) : ink,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'بمعدل صرفك ${formatMoney(monthEnd.averageDailySpend)} في اليوم، '
              'من ${monthEnd.sampleDays} يوم صرف مسجّل، '
              'و${formatMoney(monthEnd.committed)} التزام جاي.'
              '${monthEnd.expectedIncome > 0 ? ' ومنها '
                        '${formatMoney(monthEnd.expectedIncome)} دخل متوقع لسه ما نزلش.' : ''}',
              style: TextStyle(fontSize: 12, color: secondary, height: 1.5),
            ),
            if (negative) ...<Widget>[
              const SizedBox(height: 8),
              Row(
                children: <Widget>[
                  Icon(
                    AppIcons.warning,
                    size: 15,
                    color: AppColors.debit(context),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      'بالمعدل ده، الرصيد بينزل تحت الصفر قبل آخر الشهر.',
                      style: TextStyle(
                        fontSize: 12,
                        color: AppColors.debit(context),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ],
      ),
    );
  }
}

/// الرسم: خط الرصيد على ٤٥ يوم، ومنطقة تحته، ونقط على أيام الالتزامات.
class _PathChartCard extends StatelessWidget {
  const _PathChartCard({required this.path});

  final BalancePath path;

  @override
  Widget build(BuildContext context) {
    final Color secondary = AppColors.secondaryText(context);
    final BalancePoint? lowest = path.lowestPoint;
    final BalancePoint? drop = path.biggestDrop;
    return Container(
      key: const Key('balance-path-chart-card'),
      padding: const EdgeInsets.fromLTRB(12, 14, 12, 12),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(22),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6),
            child: Row(
              children: <Widget>[
                const Expanded(
                  child: Text(
                    'الرصيد المتوقع يوم بيوم',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                  ),
                ),
                Text(
                  '${path.days} يوم',
                  style: TextStyle(fontSize: 11, color: secondary),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          SizedBox(
            height: 168,
            width: double.infinity,
            child: CustomPaint(
              key: const Key('balance-path-chart'),
              painter: _PathPainter(
                points: path.points,
                line: kBrandGreen,
                negative: AppColors.debit(context),
                grid: secondary.withOpacity(0.22),
                fill: kBrandGreen.withOpacity(0.16),
                textColor: secondary,
                lowest: lowest,
                drop: drop,
              ),
            ),
          ),
          const SizedBox(height: 10),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6),
            child: Row(
              children: <Widget>[
                Container(
                  width: 7,
                  height: 7,
                  decoration: BoxDecoration(
                    color: AppColors.debit(context),
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 5),
                Text(
                  'يوم التزام',
                  style: TextStyle(fontSize: 10.5, color: secondary),
                ),
                const Spacer(),
                if (lowest != null)
                  Text(
                    'أقل رصيد: ${formatMoney(lowest.balance)} · '
                    '${_dayLabel(lowest.day)}',
                    key: const Key('balance-path-lowest'),
                    style: TextStyle(fontSize: 10.5, color: secondary),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 4),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6),
            child: Row(
              children: <Widget>[
                Text(
                  _dayLabel(path.points.first.day),
                  style: TextStyle(fontSize: 10.5, color: secondary),
                ),
                const Spacer(),
                Text(
                  _dayLabel(path.points.last.day),
                  style: TextStyle(fontSize: 10.5, color: secondary),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// اللي جاي عليك: أيام الالتزامات في المدى، بأسمائها ومبالغها.
class _CommitmentsCard extends StatelessWidget {
  const _CommitmentsCard({required this.path});

  final BalancePath path;

  @override
  Widget build(BuildContext context) {
    final Color secondary = AppColors.secondaryText(context);
    final List<CommitmentDay> days = commitmentsByDay(path.commitments);
    return Container(
      key: const Key('balance-path-commitments'),
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(22),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              const Expanded(
                child: Text(
                  'اللي جاي عليك',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                ),
              ),
              Text(
                formatMoney(path.committedTotal),
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: secondary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          for (final CommitmentDay day in days.take(8)) ...<Widget>[
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(
                children: <Widget>[
                  Container(
                    width: 34,
                    height: 34,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: kBrandGreen.withOpacity(0.12),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      '${day.day.day}',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF0B7C56),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          day.items.map((Commitment c) => c.name).join(' · '),
                          style: const TextStyle(fontSize: 12.5),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        Text(
                          kArabicMonths[day.day.month - 1],
                          style: TextStyle(fontSize: 10.5, color: secondary),
                        ),
                      ],
                    ),
                  ),
                  MoneyText(
                    formatMoney(day.total),
                    textDirection: TextDirection.ltr,
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
          ],
          if (days.length > 8)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: Text(
                'و${days.length - 8} يوم كمان في المدى.',
                style: TextStyle(fontSize: 11, color: secondary),
              ),
            ),
        ],
      ),
    );
  }
}

/// الدخل المتوقع: إيه اللي التطبيق شافه بيتكرر، وبكام، وإمتى، وبأي دليل.
///
/// كل سطر بيقول على كام مرة اتحسب، عشان المستخدم يعرف إن ده استنتاج من حركات
/// شافها التطبيق، مش وعد. والتذكير مكتوب بصراحة: لو مش هينفع، بنقول ليه.
class _ExpectedIncomeCard extends StatelessWidget {
  const _ExpectedIncomeCard({required this.path, this.onEnableReminders});

  final BalancePath path;

  /// دوسة «فعّل التذكير». null لما مفيش جدولة متاحة (اختبار).
  final VoidCallback? onEnableReminders;

  @override
  Widget build(BuildContext context) {
    final Color secondary = AppColors.secondaryText(context);
    final Color ink = Theme.of(context).colorScheme.onSurface;
    return Container(
      key: const Key('expected-income-card'),
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: kBrandGreen.withOpacity(0.25)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              const Icon(AppIcons.trendUp, size: 16, color: Color(0xFF10B981)),
              const SizedBox(width: 6),
              const Expanded(
                child: Text(
                  'دخل متوقع',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                ),
              ),
              Text(
                formatMoney(path.expectedIncomeTotal),
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: secondary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'ده توقع من حركات شافها التطبيق، مش رصيد في حسابك. مش محسوب في '
            '«تقدر تصرف النهاردة»، وبيتحسب لما ينزل فعلًا.',
            style: TextStyle(fontSize: 11, color: secondary, height: 1.5),
          ),
          const SizedBox(height: 6),
          for (final RecurringIncome income in path.incomes)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: Text(
                          income.label,
                          style: TextStyle(fontSize: 12.5, color: ink),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      MoneyText(
                        formatMoney(income.amount),
                        textDirection: TextDirection.ltr,
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                  Text(
                    '${_dayLabel(income.nextExpected)} · '
                    '${income.confidenceText} · على ${income.occurrenceCount} '
                    'مرات، كل ${income.cadenceDays} يوم',
                    style: TextStyle(fontSize: 10.5, color: secondary),
                  ),
                  Text(
                    income.reminderBlocker ??
                        'تذكير قبل اليوم بيومين (${_dayLabel(income.reminderDay)}). '
                            'التذكير محتاج إذن إشعارات؛ لو الإذن مرفوض أو '
                            'التطبيق مقفول مش هيوصلك.',
                    style: TextStyle(
                      fontSize: 10.5,
                      color: income.reminderBlocker == null
                          ? secondary
                          : AppColors.debit(context),
                    ),
                  ),
                ],
              ),
            ),
          if (onEnableReminders != null)
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton.icon(
                key: const Key('expected-income-reminder'),
                onPressed: onEnableReminders,
                icon: const Icon(AppIcons.bellRinging, size: 16),
                label: const Text('فعّل تذكير الدخل'),
              ),
            ),
        ],
      ),
    );
  }
}

/// المسار أسبوع بأسبوع: آخر رصيد في كل أسبوع من السبعة اللي في المدى.
///
/// الرسم بيقول الشكل، والجدول ده بيقول الرقم: اللي بيخطط لمصروفه بيسأل
/// «هفضل كام آخر الأسبوع ده»، مش «إيه شكل الخط».
class _WeeksCard extends StatelessWidget {
  const _WeeksCard({required this.path});

  final BalancePath path;

  @override
  Widget build(BuildContext context) {
    final Color secondary = AppColors.secondaryText(context);
    final List<BalancePoint> ends = <BalancePoint>[];
    for (int i = 6; i < path.points.length; i += 7) {
      ends.add(path.points[i]);
    }
    if (path.points.length % 7 != 1 && path.points.length > 1) {
      // آخر أسبوع ناقص: بناخد آخر يوم في المسار بدل ما نسيب أيام مش محسوبة.
      final BalancePoint last = path.points.last;
      if (ends.isEmpty || ends.last.day != last.day) ends.add(last);
    }
    return Container(
      key: const Key('balance-path-weeks'),
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(22),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const Text(
            'آخر رصيد في كل أسبوع',
            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 6),
          for (int i = 0; i < ends.length; i++)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 7),
              child: Row(
                children: <Widget>[
                  SizedBox(
                    width: 62,
                    child: Text(
                      'الأسبوع ${i + 1}',
                      style: TextStyle(fontSize: 11.5, color: secondary),
                    ),
                  ),
                  Expanded(
                    child: Text(
                      _dayLabel(ends[i].day),
                      style: TextStyle(fontSize: 11.5, color: secondary),
                    ),
                  ),
                  MoneyText(
                    formatMoney(ends[i].balance),
                    textDirection: TextDirection.ltr,
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: ends[i].balance < 0
                          ? AppColors.debit(context)
                          : Theme.of(context).colorScheme.onSurface,
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// حالة الداتا الضعيفة: بنقول ليه مفيش مسار بدل ما نرسم خط وهمي.
class _GapCard extends StatelessWidget {
  const _GapCard({required this.path});

  final BalancePath path;

  @override
  Widget build(BuildContext context) {
    final Color secondary = AppColors.secondaryText(context);
    final List<String> lines = <String>[
      if (path.cashAccounts == 0)
        'مفيش حساب مفتوح، فمفيش رصيد يبدأ منه المسار.',
      if (!path.hasSpendingHistory)
        'مفيش صرف مسجّل في آخر ٣٠ يوم، فمفيش معدل يتحسب عليه.',
    ];
    return Container(
      key: const Key('balance-path-gap'),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(22),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          for (final String line in lines)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Icon(AppIcons.info, size: 15, color: secondary),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      line,
                      style: TextStyle(
                        fontSize: 12.5,
                        color: secondary,
                        height: 1.5,
                      ),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// رسم المسار: خط، ومنطقة تحته، وخط صفر لو المسار بينزل تحته، ونقط على أيام
/// الالتزامات، وأقل نقطة معلمة بمبلغها.
class _PathPainter extends CustomPainter {
  _PathPainter({
    required this.points,
    required this.line,
    required this.negative,
    required this.grid,
    required this.fill,
    required this.textColor,
    this.lowest,
    this.drop,
  });

  final List<BalancePoint> points;
  final Color line;
  final Color negative;
  final Color grid;
  final Color fill;
  final Color textColor;
  final BalancePoint? lowest;
  final BalancePoint? drop;

  @override
  void paint(Canvas canvas, Size size) {
    if (points.isEmpty) return;
    const double topSpace = 14;
    const double bottomSpace = 2;
    final double chartHeight = size.height - topSpace - bottomSpace;

    double minValue = 0;
    double maxValue = 0;
    for (final BalancePoint point in points) {
      minValue = math.min(minValue, point.balance);
      maxValue = math.max(maxValue, point.balance);
    }
    // مسار أفقي تمامًا (مفيش صرف ومفيش التزامات) مابيتقسمش على صفر.
    if (maxValue - minValue < 1) {
      maxValue = minValue + 1;
    }
    final double span = maxValue - minValue;

    double x(int index) =>
        points.length == 1 ? 0 : index / (points.length - 1) * size.width;
    double y(double value) =>
        topSpace + chartHeight - (value - minValue) / span * chartHeight;

    // شبكة أفقية: أعلى، وسط، وأقل قيمة.
    final Paint gridPaint = Paint()
      ..color = grid
      ..strokeWidth = 1;
    for (final double value in <double>[maxValue, (maxValue + minValue) / 2]) {
      final double gy = y(value);
      canvas.drawLine(Offset(0, gy), Offset(size.width, gy), gridPaint);
    }

    // خط الصفر: أهم خط في الرسم، لأنه اللي بيقول «هنا خلص الكاش».
    if (minValue < 0) {
      final Paint zeroPaint = Paint()
        ..color = negative.withOpacity(0.55)
        ..strokeWidth = 1.2;
      final double zy = y(0);
      double dx = 0;
      while (dx < size.width) {
        canvas.drawLine(
          Offset(dx, zy),
          Offset(math.min(dx + 6, size.width), zy),
          zeroPaint,
        );
        dx += 11;
      }
    }

    // المنطقة تحت الخط.
    final Path area = Path()..moveTo(x(0), topSpace + chartHeight);
    for (int i = 0; i < points.length; i++) {
      area.lineTo(x(i), y(points[i].balance));
    }
    area.lineTo(x(points.length - 1), topSpace + chartHeight);
    area.close();
    canvas.drawPath(area, Paint()..color = fill);

    // الخط نفسه.
    final Path stroke = Path()..moveTo(x(0), y(points[0].balance));
    for (int i = 1; i < points.length; i++) {
      stroke.lineTo(x(i), y(points[i].balance));
    }
    canvas.drawPath(
      stroke,
      Paint()
        ..color = line
        ..strokeWidth = 2.4
        ..style = PaintingStyle.stroke
        ..strokeJoin = StrokeJoin.round
        ..strokeCap = StrokeCap.round,
    );

    // نقط على أيام الالتزامات: المكان اللي الرصيد بينزل فيه.
    for (int i = 0; i < points.length; i++) {
      if (points[i].committed <= 0) continue;
      canvas.drawCircle(
        Offset(x(i), y(points[i].balance)),
        3.2,
        Paint()..color = negative,
      );
    }

    // أقل نقطة: دايرة أكبر ومبلغها.
    final BalancePoint? low = lowest;
    if (low != null) {
      final int index = points.indexOf(low);
      final Offset at = Offset(x(index), y(low.balance));
      canvas.drawCircle(at, 4.5, Paint()..color = line);
      _label(
        canvas,
        formatMoney(low.balance, withCurrency: false),
        at + const Offset(0, -18),
        size,
        low.balance < 0 ? negative : textColor,
      );
    }
  }

  /// نص فوق نقطة، مزحوز جوّه حدود الرسم لو قرب من الحرف.
  void _label(Canvas canvas, String text, Offset at, Size size, Color color) {
    final TextPainter painter = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          fontFamily: AppTheme.fontFamily,
          fontSize: 10.5,
          color: color,
          fontWeight: FontWeight.w600,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    double dx = at.dx - painter.width / 2;
    dx = dx.clamp(0.0, math.max(0.0, size.width - painter.width));
    final double dy = at.dy.clamp(0.0, size.height - painter.height);
    painter.paint(canvas, Offset(dx, dy));
  }

  @override
  bool shouldRepaint(covariant _PathPainter oldDelegate) =>
      oldDelegate.points != points ||
      oldDelegate.line != line ||
      oldDelegate.negative != negative;
}

/// «١٥ ديسمبر».
String _dayLabel(DateTime day) => '${day.day} ${kArabicMonths[day.month - 1]}';
