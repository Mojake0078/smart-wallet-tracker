// تهيئة التذكيرات المشتركة: المناطق الزمنية، ومنطقة الجهاز، ثم تهيئة البلجن.
//
// التلات منبّهات (الاشتراكات، الدخل، البطاقات) كانوا بيكرّروا نفس الجسم
// حرفيًا، والفرق الوحيد اسم الوسم في سطر الفشل. الفانكشن دي بتاخد تهيئة كل
// واحد واسم الوسم بتاعه، وبترجّع false بدل ما ترمي — نفس السلوك القديم.
import 'package:flutter/foundation.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest.dart' as tzdata;

import 'reminder_zone.dart';

Future<bool> initializeReminderPlugin({
  required Future<void> Function() initializePlugin,
  required String failureTag,
}) async {
  try {
    tzdata.initializeTimeZones();
    // معرّف المنطقة من الجهاز هو الأولوية: هو اللي بيعرف التوقيت الصيفي.
    // الإزاحة فولباك بس (وبتقع على UTC لو مش ساعة كاملة) — التفاصيل في
    // reminder_zone.dart.
    String? identifier;
    try {
      identifier = (await FlutterTimezone.getLocalTimezone()).identifier;
    } catch (error) {
      debugPrint('REMINDER_ZONE_FALLBACK >>> $error');
    }
    final LocalZone zone = setLocalZone(
      identifier: identifier,
      offset: DateTime.now().timeZoneOffset,
    );
    if (!zone.exact) {
      debugPrint('REMINDER_ZONE_NOT_EXACT >>> التذكيرات على ${zone.name}');
    }
    await initializePlugin();
    return true;
  } catch (error) {
    debugPrint('$failureTag >>> $error');
    return false;
  }
}
