// بلوك «تقدر تصرف كام النهاردة» في أول الرئيسية، والشيت اللي بيشرح الرقم.
//
// الشاشة هنا بترسم بس: كل رقم جاي من [SpendToday] في money_truth.dart، وكل
// رقم فيه بيتعرض في الشيت مع السبب اللي جابه. الرقم اللي المستخدم ما يعرفش
// مصدره هو رقم هيشك فيه، والرقم اللي بيشك فيه أسوأ من مفيش رقم.
import 'package:flutter/material.dart';

import 'app_colors.dart';
import 'app_icons.dart';
import 'app_theme.dart';
import 'commitments.dart';
import 'money_format.dart';
import 'money_truth.dart';
import 'month_compare.dart';
import 'arabic_plural.dart';

/// بلوك الرقم: العنوان، والرقم، وشريط اللي اتصرف من المعتاد، وسطر آخر الشهر.
///
/// لما الداتا مش كفاية، البلوك مابيعرضش رقم خالص: بيعرض سبب واحد واضح
/// («مفيش حساب مفتوح» أو «مفيش صرف مسجّل») عشان المستخدم يعرف يعمل إيه.
class SpendTodayCard extends StatelessWidget {
  const SpendTodayCard({
    super.key,
    required this.data,
    this.monthEnd,
    required this.onExplain,
  });

  final SpendToday data;
  final MonthEndProjection? monthEnd;

  /// دوسة على البلوك: شيت «الرقم ده جاي منين».
  final VoidCallback onExplain;

  @override
  Widget build(BuildContext context) {
    final bool dark = Theme.of(context).brightness == Brightness.dark;
    final Color ink = Theme.of(context).colorScheme.onSurface;
    final Color secondary = AppColors.secondaryText(context);
    final MonthEndProjection? end = monthEnd;

    return Container(
      key: const Key('spend-today-card'),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: kBrandGreen.withOpacity(dark ? 0.5 : 0.28),
          width: 1.2,
        ),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: kBrandGreen.withOpacity(dark ? 0.10 : 0.10),
            blurRadius: 14,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(24),
          onTap: onExplain,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(18, 16, 18, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Expanded(
                      child: Text(
                        'تقدر تصرف النهاردة',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: secondary,
                        ),
                      ),
                    ),
                    _DaysLeftPill(data: data),
                  ],
                ),
                const SizedBox(height: 6),
                if (data.hasNumber)
                  MoneyText(
                    formatMoney(data.perDay),
                    key: const Key('spend-today-amount'),
                    textDirection: TextDirection.ltr,
                    style: TextStyle(
                      fontSize: 32,
                      fontWeight: FontWeight.bold,
                      color: ink,
                    ),
                  )
                else
                  _GapNote(gaps: data.gaps),
                if (data.hasNumber) ...<Widget>[
                  const SizedBox(height: 12),
                  _SpentBar(data: data),
                  const SizedBox(height: 12),
                  Row(
                    children: <Widget>[
                      if (end != null && end.hasNumber)
                        Expanded(
                          // الكلمة والمبلغ في نصّين: المبلغ بيتقرأ LTR فالعلامة
                          // بتفضل قبل الرقم، والكلمة هي اللي بتقصّ لو ضاق المكان.
                          child: Row(
                            key: const Key('spend-today-month-end'),
                            children: <Widget>[
                              Flexible(
                                child: Text(
                                  'آخر الشهر:',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: data.isShort
                                        ? AppColors.debit(context)
                                        : secondary,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 4),
                              MoneyText(
                                formatMoney(end.projected),
                                style: TextStyle(
                                  fontSize: 12,
                                  color: data.isShort
                                      ? AppColors.debit(context)
                                      : secondary,
                                ),
                              ),
                            ],
                          ),
                        )
                      else
                        const Spacer(),
                      Text(
                        'من فين الرقم؟',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: AppColors.brand(context),
                        ),
                      ),
                      const Icon(AppIcons.caretLeft,
                          size: 14, color: kBrandGreen),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// «باقي ١٢ يوم»، أو «باقي ١٢ يوم لآخر الشهر» لما يوم المرتب مش محدد.
///
/// العربي بيميّز: «باقي يوم واحد»، «باقي يومين»، «باقي ٨ أيام»، و«باقي ١٢ يوم».
String _daysLeftText(int days) => arabicPlural(
      days,
      one: 'يوم واحد',
      two: 'يومين',
      few: '$days أيام',
      many: '$days يوم',
    );
class _DaysLeftPill extends StatelessWidget {
  const _DaysLeftPill({required this.data});

  final SpendToday data;

  @override
  Widget build(BuildContext context) {
    final String text = data.period.paydayKnown
        ? 'باقي ${_daysLeftText(data.period.daysLeft)}'
        : 'باقي ${_daysLeftText(data.period.daysLeft)} لآخر الشهر';
    return Container(
      key: const Key('spend-today-days'),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: kBrandGreen.withOpacity(0.14),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        text,
        style: const TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w600,
          color: Color(0xFF047857),
        ),
      ),
    );
  }
}

/// شريط اللي اتصرف من صرفك المعتاد للدورة.
class _SpentBar extends StatelessWidget {
  const _SpentBar({required this.data});

  final SpendToday data;

  @override
  Widget build(BuildContext context) {
    final Color secondary = AppColors.secondaryText(context);
    final bool over = data.spentSoFar > data.usualSpendForPeriod &&
        data.usualSpendForPeriod > 0;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        ClipRRect(
          borderRadius: BorderRadius.circular(999),
          child: LinearProgressIndicator(
            key: const Key('spend-today-bar'),
            value: data.spentShare,
            minHeight: 6,
            backgroundColor: kBrandGreen.withOpacity(0.16),
            valueColor: AlwaysStoppedAnimation<Color>(
                over ? AppColors.debit(context) : kBrandGreen),
          ),
        ),
        const SizedBox(height: 6),
        Text(
          'اتصرف ${formatMoney(data.spentSoFar)} من '
          '${formatMoney(data.usualSpendForPeriod)} معتاد '
          'على ${data.period.lengthDays} يوم',
          style: TextStyle(fontSize: 11, color: secondary),
        ),
      ],
    );
  }
}

/// ليه مفيش رقم. كل سبب بجملته، والجملة بتقول للمستخدم يعمل إيه.
class _GapNote extends StatelessWidget {
  const _GapNote({required this.gaps});

  final List<MoneyTruthGap> gaps;

  @override
  Widget build(BuildContext context) {
    final Color secondary = AppColors.secondaryText(context);
    final List<String> lines = <String>[
      if (gaps.contains(MoneyTruthGap.noAccounts))
        'مفيش حساب مفتوح، فمش عارف رصيدك. ضيف حسابك الأول.',
      if (gaps.contains(MoneyTruthGap.noHistory))
        'مفيش صرف مسجّل في آخر ٣٠ يوم، فمش عارف صرفك المعتاد.',
    ];
    return Column(
      key: const Key('spend-today-gap'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        for (final String line in lines)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Icon(AppIcons.info, size: 14, color: secondary),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(line,
                      style: TextStyle(fontSize: 12.5, color: secondary)),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

/// شيت «الرقم ده جاي منين»: كل مكوّن من مكوّنات الرقم بنصه، والقاعدة مكتوبة.
Future<void> showSpendTodaySheet(
  BuildContext context, {
  required SpendToday data,
  MonthEndProjection? monthEnd,
  VoidCallback? onOpenPath,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    backgroundColor: Theme.of(context).cardColor,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (BuildContext sheetContext) => SpendTodaySheet(
      data: data,
      monthEnd: monthEnd,
      onOpenPath: onOpenPath == null
          ? null
          : () {
              Navigator.of(sheetContext).pop();
              onOpenPath();
            },
    ),
  );
}

/// الشيت نفسه، مفصول عن الدالة عشان الاختبارات تفتحه لوحدها.
class SpendTodaySheet extends StatelessWidget {
  const SpendTodaySheet({
    super.key,
    required this.data,
    this.monthEnd,
    this.onOpenPath,
  });

  final SpendToday data;
  final MonthEndProjection? monthEnd;
  final VoidCallback? onOpenPath;

  @override
  Widget build(BuildContext context) {
    final Color secondary = AppColors.secondaryText(context);
    final Color ink = Theme.of(context).colorScheme.onSurface;
    final MonthEndProjection? end = monthEnd;

    return SafeArea(
      key: const Key('spend-sheet'),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.86,
        ),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              const Text(
                'الرقم ده جاي منين',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 4),
              Text(
                data.period.paydayKnown
                    ? 'دورة من ${_dayLabel(data.period.start)} '
                        'لـ ${_dayLabel(data.period.end)} (المرتب).'
                    : 'مفيش يوم مرتب محدد، فالدورة هي الشهر: '
                        '${_dayLabel(data.period.start)} لـ ${_dayLabel(data.period.end)}. '
                        'حدده من الإعدادات عشان العدّاد يمشي على مرتبك.',
                style: TextStyle(fontSize: 12, color: secondary, height: 1.5),
              ),
              const SizedBox(height: 16),
              if (!data.hasNumber)
                _GapNote(gaps: data.gaps)
              else ...<Widget>[
                _line(context, 'الكاش اللي في الحسابات',
                    '(${data.cashAccounts} حساب مفتوح)',
                    formatMoney(data.cash), ink, secondary),
                _line(
                  context,
                  'الالتزامات قبل المرتب',
                  '(${data.commitments.length} التزام)',
                  '−${formatMoney(data.commitmentsTotal)}',
                  ink,
                  secondary,
                ),
                if (data.commitments.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: Column(
                      children: <Widget>[
                        for (final Commitment commitment
                            in data.commitments.take(4))
                          Padding(
                            padding: const EdgeInsets.only(bottom: 4),
                            child: Row(
                              children: <Widget>[
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    '${commitment.name} · '
                                    '${_dayLabel(commitment.dueDate)}',
                                    style: TextStyle(
                                        fontSize: 11.5, color: secondary),
                                  ),
                                ),
                                MoneyText(
                                  formatMoney(commitment.amount),
                                  textDirection: TextDirection.ltr,
                                  style: TextStyle(
                                      fontSize: 11.5, color: secondary),
                                ),
                              ],
                            ),
                          ),
                        if (data.commitments.length > 4)
                          Align(
                            alignment: AlignmentDirectional.centerStart,
                            child: Padding(
                              padding: const EdgeInsets.only(right: 8, left: 8),
                              child: Text(
                                'و${data.commitments.length - 4} التزام كمان',
                                style: TextStyle(
                                    fontSize: 11.5, color: secondary),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                _line(
                  context,
                  'اللي فاضل من صرفك المعتاد',
                  '(${formatMoney(data.averageDailySpend)} × '
                      '${data.period.lengthDays} يوم)',
                  '−${formatMoney(data.remainingUsualSpend)}',
                  ink,
                  secondary,
                ),
                Padding(
                  padding: const EdgeInsets.only(bottom: 10, right: 4),
                  child: Text(
                    'اتصرف ${formatMoney(data.spentSoFar)} من '
                    '${formatMoney(data.usualSpendForPeriod)} في الدورة، '
                    'والمعدل من آخر ${data.sampleDays} يوم صرف مسجّل.',
                    style: TextStyle(fontSize: 11.5, color: secondary),
                  ),
                ),
                const Divider(height: 18),
                _line(
                  context,
                  'الفاضي للتوزيع',
                  '',
                  formatMoney(data.freeToSpread),
                  data.isShort ? AppColors.debit(context) : ink,
                  secondary,
                  bold: true,
                ),
                _line(
                  context,
                  '÷ ${data.period.daysLeft} يوم باقي',
                  '',
                  formatMoney(data.perDay),
                  kBrandGreen,
                  secondary,
                  bold: true,
                  key: const Key('spend-sheet-per-day'),
                ),
                if (data.isShort)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(
                      'اللي جاي عليك قبل المرتب أكبر من اللي في حسابك بـ '
                      '${formatMoney(data.freeToSpread.abs())}. الرقم اللي فوق '
                      'صفر لأنه مش فاضي لحاجة.',
                      style: TextStyle(
                          fontSize: 12,
                          color: AppColors.debit(context),
                          height: 1.5),
                    ),
                  ),
                if (end != null && end.expectedIncome > 0)
                  Padding(
                    padding: const EdgeInsets.only(top: 4, bottom: 4),
                    child: Text(
                      'فيه ${formatMoney(end.expectedIncome)} دخل متوقع لسه ما '
                      'نزلش، ومش محسوب في الرقم اللي فوق — بيتحسب لما ينزل.',
                      key: const Key('spend-sheet-expected-income'),
                      style: TextStyle(fontSize: 11.5, color: secondary),
                    ),
                  ),
                if (end != null && end.hasNumber) ...<Widget>[
                  const SizedBox(height: 14),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: kBrandGreen.withOpacity(0.08),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Row(
                          key: const Key('spend-sheet-month-end'),
                          children: <Widget>[
                            Text(
                              'آخر الشهر:',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: end.projected < 0
                                    ? AppColors.debit(context)
                                    : ink,
                              ),
                            ),
                            const SizedBox(width: 4),
                            Flexible(
                              child: MoneyText(
                                formatMoney(end.projected),
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                  color: end.projected < 0
                                      ? AppColors.debit(context)
                                      : ink,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'بمعدل صرفك ${formatMoney(end.averageDailySpend)} '
                          'في اليوم (من آخر ${end.sampleDays} يوم)، '
                          'و${formatMoney(end.committed)} التزام جاي. '
                          'مفيش دخل جديد محسوب.',
                          style:
                              TextStyle(fontSize: 11.5, color: secondary),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
              if (onOpenPath != null) ...<Widget>[
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    key: const Key('spend-sheet-open-path'),
                    style: FilledButton.styleFrom(
                      backgroundColor: kBrandGreen,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                    onPressed: onOpenPath,
                    icon: const Icon(AppIcons.chartLineUp, size: 18),
                    label: const Text('شوف مسار الرصيد ٤٥ يوم'),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _line(
    BuildContext context,
    String label,
    String note,
    String value,
    Color valueColor,
    Color secondary, {
    bool bold = false,
    Key? key,
  }) {
    return Padding(
      key: key,
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  label,
                  style: TextStyle(
                    fontSize: bold ? 13.5 : 13,
                    fontWeight: bold ? FontWeight.bold : FontWeight.w500,
                    color: Theme.of(context).colorScheme.onSurface,
                  ),
                ),
                if (note.isNotEmpty)
                  Text(note, style: TextStyle(fontSize: 11, color: secondary)),
              ],
            ),
          ),
          const SizedBox(width: 10),
          MoneyText(
            value,
            textDirection: TextDirection.ltr,
            style: TextStyle(
              fontSize: bold ? 15 : 13.5,
              fontWeight: bold ? FontWeight.bold : FontWeight.w600,
              color: valueColor,
            ),
          ),
        ],
      ),
    );
  }
}

/// «١٥ ديسمبر» — يوم ومonth بالعربي، من غير سنة: المدى كله في نفس السنة أو
/// اللي بعدها بشهر، والسنة في السطر بتزوّد ضوضاء من غير فايدة.
String _dayLabel(DateTime day) => '${day.day} ${kArabicMonths[day.month - 1]}';
