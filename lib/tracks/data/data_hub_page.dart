/// صف مسار البيانات في الإعدادات، والصفحة اللي بتفتح منه.
///
/// المسار بيسجّل سطر واحد بس في `lib/tracks/track_registry.dart`، والسطر ده
/// بيتضاف من مسار الدمج وقت القبول (زي ما `CONTRIBUTING-TRACKS.md` بيقول).
/// الثابت `oraDataTrack` تحت جاهز، فالسطر في القايمة بيبقى:
///
///   oraDataTrack,
///
/// ولو المسار عايز يبني الصف بنفسه، `oraDataSettingsRow` دالة عامة هنا كمان.
library;

import 'package:flutter/material.dart';

import '../../app_colors.dart';
import '../../app_icons.dart';
import '../track_registry.dart' show OraTrack;
import 'bank_directory_page.dart';
import 'export_page.dart';
import 'recon_page.dart';
import 'reports_page.dart';

/// الصف اللي بيظهر في الإعدادات تحت سجل التغييرات.
Widget oraDataSettingsRow(BuildContext context) {
  return ListTile(
    key: const Key('settings-ora-data'),
    leading: const Icon(AppIcons.fileText, color: Color(0xFF2563EB)),
    title: const Text('التقارير والبيانات'),
    subtitle: const Text(
      'تقارير PDF وإكسل، جرد الحساب، دليل البنوك، وتصدير الحركات',
    ),
    trailing: const Icon(AppIcons.caretLeft),
    onTap: () => Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (_) => const OraDataHubPage())),
  );
}

/// تسجيل المسار. مسار الدمج بيحط السطر ده في `oraTracks`.
const OraTrack oraDataTrack = OraTrack(
  id: 'data',
  arabicTitle: 'التقارير والبيانات',
  buildSettingsRow: oraDataSettingsRow,
);

/// صفحة المسار: أربع أدوات، كل واحدة شاشتها.
class OraDataHubPage extends StatelessWidget {
  const OraDataHubPage({super.key});

  @override
  Widget build(BuildContext context) {
    final Color muted = AppColors.secondaryText(context);
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        appBar: AppBar(title: const Text('التقارير والبيانات')),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
          children: <Widget>[
            _item(
              context,
              key: const Key('ora-data-open-reports'),
              icon: AppIcons.receipt,
              color: const Color(0xFF2563EB),
              title: 'تقارير PDF وإكسل',
              subtitle: 'أي فترة تختارها، بأرقامك، وملف تحفظه على جهازك',
              page: const OraReportsPage(),
            ),
            _item(
              context,
              key: const Key('ora-data-open-recon'),
              icon: AppIcons.checkCircle,
              color: const Color(0xFF10B981),
              title: 'جرد الحساب',
              subtitle: 'طابق رصيد البنك مع التطبيق، وسجّل الفرق بتاريخه',
              page: const OraReconPage(),
            ),
            _item(
              context,
              key: const Key('ora-data-open-banks'),
              icon: AppIcons.bank,
              color: const Color(0xFF7C3AED),
              title: 'دليل البنوك والمحافظ',
              subtitle: 'سجل البنك المركزي المصري وبنوك سبع دول عربية',
              page: const OraBankDirectoryPage(),
            ),
            _item(
              context,
              key: const Key('ora-data-open-export'),
              icon: AppIcons.export,
              color: const Color(0xFFEA580C),
              title: 'تصدير البيانات',
              subtitle: 'حركاتك في CSV أو إكسل، كلها أو فترة',
              page: const OraExportPage(),
            ),
            const SizedBox(height: 12),
            Text(
              'كل الملفات بتتحفظ على جهازك بمكان تختاره. التطبيق مالوش صلاحية '
              'إنترنت، فمفيش رفع ولا إرسال تلقائي.',
              style: TextStyle(fontSize: 11, color: muted),
            ),
          ],
        ),
      ),
    );
  }

  Widget _item(
    BuildContext context, {
    required Key key,
    required IconData icon,
    required Color color,
    required String title,
    required String subtitle,
    required Widget page,
  }) {
    final Color muted = AppColors.secondaryText(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          key: key,
          borderRadius: BorderRadius.circular(16),
          onTap: () =>
              Navigator.of(context)
                  .push(MaterialPageRoute<void>(builder: (_) => page)),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
            child: Row(
              children: <Widget>[
                Container(
                  width: 40,
                  height: 40,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(icon, size: 20, color: color),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        title,
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        subtitle,
                        style: TextStyle(fontSize: 11, color: muted),
                      ),
                    ],
                  ),
                ),
                const Icon(AppIcons.caretLeft, size: 16),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
