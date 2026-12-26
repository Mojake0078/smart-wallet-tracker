/// تسجيل المسار في نقطة التسجيل اللي في `lib/ora/track_registry.dart`.
///
/// السطر الوحيد اللي مسار الدمج بيضيفه في القايمة هو `ingestBTrack`. الملف
/// ده هو كل اللي المسار بيملكه في الواجهة: صف واحد في الإعدادات بيفتح شاشة
/// «سجّل مصروف»، ومن غير أي تعديل على `lib/main.dart` أو
/// `lib/settings_page.dart`.
library;

import 'package:flutter/material.dart';

import '../../app_icons.dart';
import '../track_registry.dart';
import 'ingest_b_page.dart';

/// الصف اللي بيظهر في الإعدادات تحت صف سجل التغييرات.
Widget buildIngestBSettingsRow(BuildContext context) {
  return ListTile(
    key: const Key('settings-ora-ingest-b'),
    leading: const Icon(AppIcons.headset),
    title: const Text('سجّل مصروف'),
    subtitle: const Text('بالصوت، أو بصورة فاتورة، أو بجملة واحدة'),
    trailing: const Icon(AppIcons.caretLeft),
    onTap: () =>
        Navigator.of(context)
            .push(MaterialPageRoute<void>(builder: (_) => const IngestBPage())),
  );
}

/// المسار نفسه. مسار الدمج بيضيف السطر ده في `oraTracks`.
const OraTrack ingestBTrack = OraTrack(
  id: 'ingest-b',
  arabicTitle: 'سجّل مصروف',
  buildSettingsRow: buildIngestBSettingsRow,
);
