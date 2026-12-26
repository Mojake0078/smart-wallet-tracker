// سطر المسار في نقطة التسجيل: الودجت والحفظ السريع.
//
// الملف ده هو كل اللي نقطة التسجيل في track_registry.dart محتاجاه: كائن واحد
// بيوصف المسار وبيسلّم صفّه في الإعدادات.
import 'package:flutter/widgets.dart';

import '../track_registry.dart';
import 'surface_settings_row.dart';

/// الاسم الداخلي بيتباني في السجل والأخطاء بس؛ اللي المستخدم بيشوفه هو
/// [OraTrack.arabicTitle] وصفوف الإعدادات.
const OraTrack oraSurfaceTrack = OraTrack(
  id: 'home-surface',
  arabicTitle: 'ودجت الشاشة الرئيسية',
  buildSettingsRow: _buildSettingsRow,
);

Widget _buildSettingsRow(BuildContext context) =>
    const OraSurfaceSettingsRows();
