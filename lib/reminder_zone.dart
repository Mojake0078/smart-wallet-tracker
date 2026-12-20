// المنطقة الزمنية اللي التذكيرات بتتظبط عليها.
//
// الترتيب مقصود:
//  ١. معرّف المنطقة اللي الجهاز بيديه (`Africa/Cairo`, `Asia/Kolkata`): ده
//     اللي بيعرف التوقيت الصيفي وتغيّره. لو موجود وصالح، هو المستخدم ومفيش
//     أي حساب إزاحة.
//  ٢. لو الجهاز مادّاش معرّف معروف، فولباك بإزاحة ثابتة — وبس لما الإزاحة
//     ساعة كاملة، لأن `Etc/GMT±n` مابتغطيش أنصاف الساعات.
//  ٣. إزاحة كسرية (الهند +5:30، نيبال +5:45): مفيش اسم بيوصفها هنا، فبنرجع
//     UTC وبنقول إن ده مش دقيق بدل ما نجدول في الساعة الغلط في سكوت.
//
// الفخ اللي كان بيوقع التهيئة: `Etc/GMT±n` إشارته **معكوسة** (Etc/GMT-2 يعني
// +02:00)، وصفر مالوش اسم بالصيغة دي. الداتا اللي بتشحن مع `timezone` فيها
// `Etc/GMT` بس، مش `Etc/GMT-0` — فجهاز توقيته UTC كان بيطلع
// `Location with the name "Etc/GMT-0" doesn't exist` والتهيئة كلها تفشل.
import 'package:flutter/foundation.dart';
import 'package:timezone/timezone.dart' as tz;

/// نتيجة تثبيت المنطقة: الاسم اللي استخدم، وهل هو دقيق.
class LocalZone {
  const LocalZone({required this.name, required this.exact});

  /// اسم المنطقة اللي اتحطت في `tz.local`.
  final String name;

  /// `false` معناها إن التذكيرات هتطلع في توقيت مش توقيت الجهاز بالظبط.
  final bool exact;
}

/// اسم منطقة `Etc/GMT` لفرق [hours] ساعة عن UTC.
///
/// صفر بيرجع `Etc/GMT` (الاسم الوحيد الموجود في داتا الحزمة)، والفرق اللي بره
/// المدى اللي المنطقة بتغطيه بيرجع `Etc/GMT` كمان بدل ما يرمي.
String etcGmtZoneName(int hours) {
  if (hours == 0) return 'Etc/GMT';
  // Etc/GMT بتغطي -14..+12 (بإشارة معكوسة).
  if (hours < -14 || hours > 12) return 'Etc/GMT';
  return hours > 0 ? 'Etc/GMT-$hours' : 'Etc/GMT+${-hours}';
}

/// بيحط منطقة الجهاز ويرجّع اسمها وهل هي دقيقة.
///
/// [identifier] هو معرّف IANA اللي الجهاز بيديه (أو null لو القراءة فشلت)،
/// و[offset] فرق التوقيت الحالي — بيتستخدم كفولباك بس.
LocalZone setLocalZone({String? identifier, required Duration offset}) {
  final String? raw = identifier?.trim();
  // بعض الأجهزة بتبعت `UTC`، والحزمة فيها `Etc/UTC` — نفس الحاجة باسم تاني.
  final String? id = raw == 'UTC' ? 'Etc/UTC' : raw;
  if (id != null && id.isNotEmpty) {
    try {
      tz.setLocalLocation(tz.getLocation(id));
      return LocalZone(name: id, exact: true);
    } catch (error) {
      debugPrint('REMINDER_ZONE_ID_UNKNOWN >>> $id ($error)');
    }
  }
  // فولباك: ساعة كاملة بس. الإزاحة الكسرية مالهاش اسم هنا.
  if (offset.inMinutes % 60 == 0) {
    final String name = etcGmtZoneName(offset.inHours);
    try {
      tz.setLocalLocation(tz.getLocation(name));
      return LocalZone(name: name, exact: true);
    } catch (error) {
      debugPrint('REMINDER_ZONE_NAME_UNKNOWN >>> $name ($error)');
    }
  }
  // آخر حل: UTC، وبنقول بصراحة إنه مش توقيت الجهاز.
  tz.setLocalLocation(tz.UTC);
  debugPrint(
      'REMINDER_ZONE_INEXACT >>> الجهاز إزاحته ${offset.inMinutes} دقيقة، '
      'ومفيش منطقة بالاسم تناسبها؛ التذكيرات هتتحسب على UTC.');
  return const LocalZone(name: 'UTC', exact: false);
}

/// فولباك بالإزاحة لوحدها (من غير معرّف). بيتساب للاختبارات وللنداءات القديمة.
LocalZone setLocalZoneFromOffsetHours(int hours) =>
    setLocalZone(offset: Duration(hours: hours));
