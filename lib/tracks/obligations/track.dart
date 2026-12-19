// نقطة دخول المسار في التطبيق.
//
// القاعدة في CONTRIBUTING-ORA-TRACKS.md: المسار مابيعدّلش `track_registry.dart`
// بنفسه. اللي هنا هو السطر الوحيد اللي مسار الدمج بيضيفه في `oraTracks`:
//
//   import 'tracks/obligations/track.dart' show oraObligationsTrack;
//   const List<OraTrack> oraTracks = <OraTrack>[oraObligationsTrack];
//
// الصف بيظهر في الإعدادات تحت سجل التغييرات من خلال `oraSettingsRows`.
import 'package:flutter/material.dart';

import '../../app_icons.dart';
import '../track_registry.dart';
import 'obligations_home_page.dart';
import 'store.dart';

/// المسار زي ما نقطة التسجيل بتستناه: معرّف داخلي، عنوان عربي، وصف الإعدادات.
final OraTrack oraObligationsTrack = OraTrack(
  id: 'obligations',
  arabicTitle: 'الالتزامات والأشخاص',
  buildSettingsRow: (BuildContext context) => const ObligationsSettingsRow(),
);

/// الصف اللي بيظهر في الإعدادات.
///
/// شكله زي باقي صفوف الإعدادات: فاصل، وبعده صف فيه أيقونة وعنوان وسهم.
class ObligationsSettingsRow extends StatelessWidget {
  const ObligationsSettingsRow({super.key, this.repository});

  /// الاختبار بيدّي مخزن مزيف. في التطبيق بيتعمل واحد على قاعدة التطبيق.
  final ObligationsRepository? repository;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        const Divider(height: 1),
        ListTile(
          key: const Key('settings-ora-obligations'),
          leading: const Icon(AppIcons.receipt),
          title: const Text('الالتزامات والأشخاص'),
          subtitle: Text(
            'علّم مدفوع، سداد الكروت، جمعية، سلف، تقسيم فاتورة',
            style: TextStyle(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
              fontSize: 11,
            ),
          ),
          trailing: const Icon(AppIcons.caretLeft),
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (BuildContext context) => ObligationsHomePage(
                repository: repository ?? SqliteObligationsRepository(),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
