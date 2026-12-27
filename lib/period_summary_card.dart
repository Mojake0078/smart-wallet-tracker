// كارت ملخّص الفترة (دخل/مصروف/استرداد/صافي). اتقال من lib/main.dart في
// بند ٥٦ مرحلة ٧ كودجت مستقلة بباراميترات صريحة بدل ما يقرا حقول الـState.
import 'package:flutter/material.dart';

import 'app_colors.dart';
import 'design_tokens.dart';
import 'money_format.dart';
import 'spending.dart';

class PeriodSummaryCard extends StatelessWidget {
  const PeriodSummaryCard({
    super.key,
    required this.totals,
    required this.movements,
    required this.accountSyncRunning,
  });

  final PeriodTotals totals;
  final int movements;
  final bool accountSyncRunning;

  @override
  Widget build(BuildContext context) {
  // الاسترداد مش دخل، فبيتعرض سطر لوحده بدل ما يتخبّى جوه المصروف: الصافي
  // بيتحسب دخل − مصروف + استرداد، واللي بيجمع بنفسه على الشاشة يوصل لنفس
  // الرقم.
  // الأربعة اللي بيتعرضوا لازم يجمعوا لبعضهم: الصافي بيتقرب من قيمته
  // الحقيقية، والتلاتة التانية بتتظبط بواحد جوه أو بره لو التقريب بوّظ
  // الجمع (spending.dart، roundedTotals). من غير كده الكارت بيقول 1,596
  // والصافي اللي بيتجمع من اللي جنبه 1,595.
  final RoundedTotals shown = roundedTotals(totals);
  final int net = shown.net;
  // الصفر لونه رمادي محايد، ومكتوب «0» من غير إشارة: «+0» شكله رقم اتحسب،
  // والأخضر والأحمر بيقولوا خبر حلو أو وحش، والصفر مش أي واحد فيهم.
  final Color muted = AppColors.secondaryText(context);
  String signed(int value, String sign) => value == 0
      ? formatMoney(0, decimals: false)
      : '$sign${formatMoney(value.abs(), decimals: false)}';
  // الفاصل حوالين كل خانة مش زينة: بأربع خانات («استرداد» بيفتح رابعة)
  // الأرقام بتلزق في بعض، و«-1,305 ج.م» و«+3,000 ج.م» بيبانوا رقم واحد.
  Widget cell(String label, String value, Color color) => Expanded(
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Column(
        children: [
          Text(label, style: TextStyle(color: muted, fontSize: 11)),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: AlignmentDirectional.center,
            child: MoneyText(
              value,
              textDirection: TextDirection.ltr,
              smallUnit: true,
              style: TextStyle(
                color: color,
                fontWeight: FontWeight.bold,
                fontSize: 15,
              ),
            ),
          ),
        ],
      ),
    ),
  );
  final String? emptyNote = movements == 0
      ? 'مفيش حركات مسجّلة في الفترة دي، فالأرقام دي صفر حقيقي.'
      : (totals.hasNoData
            ? 'الحركات اللي في الفترة دي كلها تحويلات بين حساباتك، فمفيش دخل ولا مصروف.'
            : null);
  return Container(
    padding: const EdgeInsets.all(20),
    decoration: BoxDecoration(
      color: Theme.of(context).colorScheme.surfaceContainerLow,
      borderRadius: BorderRadius.circular(AppRadius.card),
      border: Border.all(color: Theme.of(context).colorScheme.outlineVariant),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            cell(
              'دخل',
              signed(shown.income, '+'),
              shown.income == 0 ? muted : AppColors.credit(context),
            ),
            cell(
              'مصروف',
              signed(shown.expense, '-'),
              shown.expense == 0 ? muted : AppColors.debit(context),
            ),
            if (shown.refund > 0)
              cell(
                'استرداد',
                signed(shown.refund, '+'),
                AppColors.credit(context),
              ),
            cell(
              'الصافي',
              signed(net, net < 0 ? '-' : '+'),
              net == 0
                  ? muted
                  : (net < 0
                        ? AppColors.debit(context)
                        : AppColors.credit(context)),
            ),
          ],
        ),
        if (emptyNote != null) ...[
          const SizedBox(height: 10),
          Text(
            emptyNote,
            key: const Key('analytics-period-empty'),
            style: TextStyle(fontSize: 11, color: muted),
          ),
        ],
      ],
    ),
  );
  }
}
