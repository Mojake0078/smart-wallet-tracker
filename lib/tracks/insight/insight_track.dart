/// المسار نفسه: صفه الواحد في الإعدادات، وشاشته اللي بتجمع الأربع شاشات.
///
/// القاعدة في `CONTRIBUTING-ORA-TRACKS.md`: المسار بيملك ملفاته، والملفات
/// المشتركة بتتلمس من نقطة تسجيل واحدة بس. عشان كده الملف ده ما بيعدّلش
/// `lib/tracks/track_registry.dart` ولا `lib/main.dart`: بيعرّض `insightTrack`
/// (سطر واحد بيتضاف في القايمة) و`insightHomeCard` (سطر واحد في الرئيسية لو
/// المسار اتحط هناك).
library;

import 'package:flutter/material.dart';

import '../../app_colors.dart';
import '../../app_icons.dart';
import '../track_registry.dart';
import 'insight_anomaly_screen.dart';
import 'insight_day_close_screen.dart';
import 'insight_pending_screen.dart';
import 'insight_period_screen.dart';
import 'insight_source.dart';

/// السطر اللي بيتضاف في `oraTracks`:
///
/// ```dart
/// const OraTrack(id: 'insight', arabicTitle: 'الفهم والتحليل',
///     buildSettingsRow: insightSettingsRow),
/// ```
const OraTrack insightTrack = OraTrack(
  id: 'insight',
  arabicTitle: 'الفهم والتحليل',
  buildSettingsRow: insightSettingsRow,
);

/// صف الإعدادات اللي بيفتح الشاشة الجامعة.
Widget insightSettingsRow(BuildContext context) => ListTile(
      key: const Key('insight-settings-row'),
      leading: Icon(AppIcons.chartLineUp, color: AppColors.secondaryText(context)),
      title: const Text('الفهم والتحليل'),
      subtitle: Text(
        'أعلى من المعتاد، تحليلات الفترة، قفل اليوم، رسايل من مصدر مجهول',
        style: TextStyle(
          fontSize: 11.5,
          color: AppColors.secondaryText(context),
        ),
      ),
      trailing: const Icon(AppIcons.caretLeft),
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute<void>(builder: (_) => const InsightHubScreen()),
      ),
    );

/// كارت الرئيسية: النهارده والسلسلة والدرجة. بيتحط في الرئيسية بسطر واحد.
Widget insightHomeCard(BuildContext context) => InsightDayCloseCard(
      load: loadInsightSnapshot,
      store: insightDayCloseStore(),
      onOpen: () => Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => InsightDayCloseScreen(
            load: loadInsightSnapshot,
            store: insightDayCloseStore(),
          ),
        ),
      ),
    );

/// الشاشة الجامعة: أربع شاشات، وكل واحدة بجملة تقول بتعمل إيه.
class InsightHubScreen extends StatelessWidget {
  const InsightHubScreen({super.key});

  @override
  Widget build(BuildContext context) => Directionality(
        textDirection: TextDirection.rtl,
        child: Scaffold(
          appBar: AppBar(title: const Text('الفهم والتحليل')),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
            children: <Widget>[
              _entry(
                context,
                key: const Key('insight-hub-anomaly'),
                icon: AppIcons.gauge,
                title: 'أعلى من المعتاد',
                subtitle: 'أيام وفواتير عدّت اللي أنت متعوّد عليه، والمعتاد '
                    'محسوب من تاريخك أنت.',
                builder: (_) =>
                    InsightAnomalyScreen(load: loadInsightSnapshot),
              ),
              _entry(
                context,
                key: const Key('insight-hub-period'),
                icon: AppIcons.chartLineUp,
                title: 'تحليلات الفترة',
                subtitle: 'بالتصنيف وبالتاجر، وكل رقم جنبه الفترة اللي قبله.',
                builder: (_) =>
                    InsightPeriodScreen(load: loadInsightSnapshot),
              ),
              _entry(
                context,
                key: const Key('insight-hub-day'),
                icon: AppIcons.checkCircle,
                title: 'قفل اليوم',
                subtitle: 'تقفل يومك، وتشوف السلسلة، ودرجة صحة الفلوس بمحاورها.',
                builder: (_) => InsightDayCloseScreen(
                  load: loadInsightSnapshot,
                  store: insightDayCloseStore(),
                ),
              ),
              _entry(
                context,
                key: const Key('insight-hub-pending'),
                icon: AppIcons.warning,
                title: 'رسايل من مصدر مجهول',
                subtitle: 'رسالة من رقم أو بطاقة مش معروفة بتفضل معلّقة لحد '
                    'ما تأكدها.',
                builder: (_) =>
                    InsightPendingScreen(load: loadInsightSnapshot),
              ),
            ],
          ),
        ),
      );

  Widget _entry(
    BuildContext context, {
    required Key key,
    required IconData icon,
    required String title,
    required String subtitle,
    required WidgetBuilder builder,
  }) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Material(
          color: Theme.of(context).colorScheme.surfaceContainerLow,
          borderRadius: BorderRadius.circular(20),
          child: InkWell(
            key: key,
            borderRadius: BorderRadius.circular(20),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: builder),
            ),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
              child: Row(
                children: <Widget>[
                  Icon(icon, size: 20, color: AppColors.secondaryText(context)),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          title,
                          style: const TextStyle(
                              fontSize: 13.5, fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          subtitle,
                          style: TextStyle(
                            fontSize: 11.5,
                            height: 1.6,
                            color: AppColors.secondaryText(context),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Icon(AppIcons.caretLeft,
                      size: 16, color: AppColors.secondaryText(context)),
                ],
              ),
            ),
          ),
        ),
      );
}
