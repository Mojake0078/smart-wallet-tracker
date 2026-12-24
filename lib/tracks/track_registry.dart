// نقطة التسجيل اللي كل مسار بيحط فيها سطره الوحيد.
//
// القاعدة: المسار بيملك ملفاته الجديدة، وبيلمس الملفات المشتركة من هنا بس.
// مفيش مسار بيعدّل منطقة مسار تاني، ومفيش مسار بيعدّل lib/main.dart أو
// lib/settings_page.dart بنفسه — التعديل فيهم بيحصل مرة واحدة من مسار الدمج،
// والمسارات بتضيف عناصرها في القايمة اللي تحت.
import 'package:flutter/widgets.dart';

import 'ingest_b/track.dart' show ingestBTrack;
import 'assistant/assistant_track.dart' show kOraAssistantTrack;
import 'budgets/budgets_track.dart' show budgetsTrack;
import 'data/data_hub_page.dart' show oraDataTrack;
import 'ingest_a/ingest_a_track.dart' show oraIngestATrack;
import 'insight/insight_track.dart' show insightTrack;
import 'obligations/track.dart' show oraObligationsTrack;
import 'surface/surface_track.dart';
import 'wealth/wealth_track.dart' show wealthTrack;

/// مسار واحد في شغل ORA: اسمه الداخلي، وعنوانه العربي اللي بيظهر للمستخدم،
/// وطريقة بناء صفه في الإعدادات (أو null لو المسار مالوش صف).
class OraTrack {
  const OraTrack({
    required this.id,
    required this.arabicTitle,
    this.buildSettingsRow,
  });

  /// اسم داخلي بالإنجليزي، بيتكتب في السجل والأخطاء بس. مش بيظهر على شاشة.
  final String id;

  /// العنوان اللي المستخدم بيشوفه. عربي دايماً.
  final String arabicTitle;

  /// صف واحد في الإعدادات، أو null لو المسار مالوش إعدادات.
  final Widget Function(BuildContext context)? buildSettingsRow;
}

/// كل المسارات المسجّلة. الترتيب هنا هو ترتيب الظهور في الإعدادات.
///
/// سطر واحد لكل مسار، وبيتضاف من مسار الدمج وقت ما المسار يتقبل:
///   const OraTrack(id: 'budgets', arabicTitle: 'الميزانيات', ...),
final List<OraTrack> oraTracks = <OraTrack>[
  oraIngestATrack,
  ingestBTrack,
  insightTrack,
  oraDataTrack,
  oraObligationsTrack,
  oraSurfaceTrack,
  wealthTrack,
  budgetsTrack,
  kOraAssistantTrack,
];

/// الصفوف اللي الإعدادات بتحطها تحت صفوفها. فاضية لحد ما أول مسار يتسجل.
List<Widget> oraSettingsRows(BuildContext context) {
  final List<Widget> rows = <Widget>[];
  for (final OraTrack track in oraTracks) {
    final Widget Function(BuildContext)? build = track.buildSettingsRow;
    if (build == null) continue;
    rows.add(build(context));
  }
  return rows;
}
