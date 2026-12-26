// نقطة التسجيل بتاعت المسار: صف واحد في الإعدادات، وشوية دوال بتفتح الشاشات.
//
// المسار ده مابيعدّلش `lib/main.dart` ولا `lib/settings_page.dart`: صفه بيوصل
// للإعدادات من `lib/tracks/track_registry.dart`، ومسار الدمج هو اللي بيضيف سطره
// الواحد هناك. أي مكان تاني عايز يفتح شاشة الإضافة بيكفي إنه ينادي
// `openOraAddEntry` بسطر واحد.
library;

import 'package:flutter/material.dart';

import '../../app_colors.dart';
import '../../app_icons.dart';
import '../track_registry.dart';
import 'add_entry_screen.dart';
import 'hub_screen.dart';
import 'import_screen.dart';
import 'queue_screen.dart';

/// المسار زي ما نقطة التسجيل بتشوفه.
const OraTrack oraIngestATrack = OraTrack(
  id: 'ingest_a',
  arabicTitle: 'استقبال المدخلات',
  buildSettingsRow: oraIngestASettingsRow,
);

/// صف الإعدادات اللي بيظهر تحت سجل التغييرات.
Widget oraIngestASettingsRow(BuildContext context) {
  return ListTile(
    key: const Key('settings-ora-ingest-a'),
    leading: const Icon(AppIcons.envelopeSimple),
    title: const Text('استقبال المدخلات'),
    subtitle: Text(
      'الصق رسالة بنك، استورد كشف حساب، وشوف الإدخالات المنتظرة',
      style: TextStyle(fontSize: 11, color: AppColors.secondaryText(context)),
    ),
    trailing: const Icon(AppIcons.caretLeft),
    onTap: () => openOraIngestHub(context),
  );
}

Future<void> openOraIngestHub(BuildContext context) => Navigator.of(context)
    .push<void>(
      MaterialPageRoute<void>(
        builder: (BuildContext _) => const OraIngestHubScreen(),
      ),
    );

/// بيفتح شاشة إضافة حركة، وبيرجّع true لو المستخدم سجّل حركة (أو حطها في
/// الطابور) — عشان الشاشة اللي فتحتها تحدّث اللي بيعرضه.
Future<bool> openOraAddEntry(BuildContext context) async {
  final bool? saved = await Navigator.of(context).push<bool>(
    MaterialPageRoute<bool>(
      builder: (BuildContext _) => const OraAddEntryScreen(),
    ),
  );
  return saved ?? false;
}

Future<void> openOraStatementImport(BuildContext context) =>
    Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (BuildContext _) => const OraStatementImportScreen(),
      ),
    );

Future<void> openOraQueue(BuildContext context) => Navigator.of(context)
    .push<void>(
      MaterialPageRoute<void>(
        builder: (BuildContext _) => const OraQueueScreen(),
      ),
    );
