/// شاشة «أعلى من المعتاد» — البند 17.
///
/// أول حاجة على الشاشة هي الأساس: «المعتاد محسوب من كام يوم، بين تاريخين، من
/// كام عملية». واللي بيدوس على السطر ده بيشوف الأيام نفسها ومجموع كل يوم.
/// بعد كده التنبيهات، وكل واحد بيقول رقمه والمعتاد اللي اتقارن بيه.
///
/// ولما التاريخ ما يكفيش، الشاشة مابتطبعش رقم: بتقول عندنا كام يوم ومحتاجين
/// كام. رقم واحد مش مبني على تاريخ هو أسوأ من شاشة فاضية.
library;

import 'package:flutter/material.dart';

import '../../app_colors.dart';
import '../../app_icons.dart';
import '../../money_format.dart';
import 'insight_anomaly.dart';
import 'insight_snapshot.dart';
import 'insight_ui.dart';

class InsightAnomalyScreen extends StatefulWidget {
  const InsightAnomalyScreen({super.key, required this.load});

  final Future<InsightSnapshot> Function() load;

  @override
  State<InsightAnomalyScreen> createState() => _InsightAnomalyScreenState();
}

class _InsightAnomalyScreenState extends State<InsightAnomalyScreen> {
  late final Future<InsightSnapshot> _snapshot = widget.load();

  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: TextDirection.rtl,
    child: Scaffold(
      appBar: AppBar(title: const Text('أعلى من المعتاد')),
      body: FutureBuilder<InsightSnapshot>(
        future: _snapshot,
        builder: (BuildContext context, AsyncSnapshot<InsightSnapshot> async) {
          if (async.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          final InsightSnapshot? snapshot = async.data;
          if (snapshot == null) {
            return const Padding(
              padding: EdgeInsets.all(16),
              child: InsightEmptyState(
                title: 'مقدرناش نقرا بياناتك',
                note: 'جرّب تفتح الشاشة تاني.',
              ),
            );
          }
          return _body(context, analyseAnomalies(snapshot));
        },
      ),
    ),
  );

  Widget _body(BuildContext context, InsightAnomalyReport report) {
    final Color muted = AppColors.secondaryText(context);
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: <Widget>[
        if (!report.hasEnoughHistory) ...<Widget>[
          InsightCard(
            key: const Key('insight-anomaly-reason'),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Icon(AppIcons.timer, size: 20, color: muted),
                    const SizedBox(width: 8),
                    const Expanded(
                      child: Text(
                        'لسه مفيش تاريخ كفاية للمقارنة',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  report.reasonAr ?? '',
                  style: TextStyle(fontSize: 12.5, height: 1.6, color: muted),
                ),
              ],
            ),
          ),
          const InsightNote(
            'مش بنعرض رقم من غير تاريخ. أول ما الأيام تكفي، الشاشة هتقولك '
            'اليوم المعتاد عندك كام.',
            icon: AppIcons.info,
          ),
        ] else ...<Widget>[
          _baselineCard(context, report),
          const InsightSectionTitle('اللي أعلى من المعتاد'),
          if (report.isEmpty)
            InsightCard(
              key: const Key('insight-anomaly-clear'),
              child: Row(
                children: <Widget>[
                  Icon(
                    AppIcons.checkCircle,
                    size: 20,
                    color: AppColors.credit(context),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      report.allClearAr,
                      style: const TextStyle(fontSize: 12.5, height: 1.6),
                    ),
                  ),
                ],
              ),
            )
          else
            for (int i = 0; i < report.items.length; i++)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: _anomalyCard(context, report.items[i], i),
              ),
        ],
      ],
    );
  }

  Widget _baselineCard(BuildContext context, InsightAnomalyReport report) {
    final Color muted = AppColors.secondaryText(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        InsightCard(
          key: const Key('insight-anomaly-basis'),
          child: InkWell(
            borderRadius: BorderRadius.circular(20),
            onTap: () => _showDays(context, report),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Expanded(
                      child: Text(
                        'اليوم المعتاد عندك',
                        style: TextStyle(fontSize: 11.5, color: muted),
                      ),
                    ),
                    Icon(AppIcons.caretDown, size: 16, color: muted),
                  ],
                ),
                const SizedBox(height: 4),
                MoneyText(
                  formatMoney(report.baseline.usualDay),
                  key: const Key('insight-anomaly-usual'),
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  report.baseline.basisAr,
                  style: TextStyle(fontSize: 11.5, height: 1.6, color: muted),
                ),
              ],
            ),
          ),
        ),
        const InsightNote(
          'دوس على الكارت تشوف الأيام اللي اتحسب منها الرقم.',
          icon: AppIcons.info,
        ),
      ],
    );
  }

  Widget _anomalyCard(BuildContext context, InsightAnomaly anomaly, int index) {
    final bool isDay = anomaly.kind == InsightAnomalyKind.day;
    // لون واحد للتنبيهين: التنبيه معناه «شوف الرقم ده»، مش حكم على اليوم.
    final Color accent = AppColors.debit(context);
    return InsightCard(
      key: Key('insight-anomaly-item-$index'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Icon(
                isDay ? AppIcons.gauge : AppIcons.receipt,
                size: 18,
                color: accent,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  anomaly.titleAr,
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              InsightChip(text: isDay ? 'اليوم' : 'فاتورة', color: accent),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            anomaly.detailAr,
            style: TextStyle(
              fontSize: 12.5,
              height: 1.6,
              color: AppColors.secondaryText(context),
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: <Widget>[
              MoneyText(
                formatMoney(anomaly.amount),
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: accent,
                ),
              ),
              const SizedBox(width: 8),
              Text(
                'المعتاد ${formatMoney(anomaly.usual, decimals: false)}',
                style: TextStyle(
                  fontSize: 11.5,
                  color: AppColors.secondaryText(context),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _showDays(
    BuildContext context,
    InsightAnomalyReport report,
  ) async {
    final List<InsightDayTotal> days = report.baseline.days.reversed.toList();
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).colorScheme.surfaceContainerLow,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (BuildContext sheetContext) => Directionality(
        textDirection: TextDirection.rtl,
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 18, 16, 12),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                const Text(
                  'الأيام اللي اتحسب منها المعتاد',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 4),
                Text(
                  '${days.length} يوم فيهم مصروف. الوسيط بتاعهم هو الرقم اللي '
                  'فوق، ومجموع كل يوم جاي من عملياته المسجّلة.',
                  style: TextStyle(
                    fontSize: 11.5,
                    height: 1.6,
                    color: AppColors.secondaryText(sheetContext),
                  ),
                ),
                const SizedBox(height: 10),
                Flexible(
                  child: ListView.separated(
                    key: const Key('insight-anomaly-days'),
                    shrinkWrap: true,
                    itemCount: days.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 8),
                    itemBuilder: (BuildContext context, int i) {
                      final InsightDayTotal day = days[i];
                      return Row(
                        children: <Widget>[
                          Expanded(
                            child: Text(
                              '${insightDateAr(day.day)} — ${day.count} عملية',
                              style: const TextStyle(fontSize: 12.5),
                            ),
                          ),
                          MoneyText(
                            formatMoney(day.total),
                            style: const TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
