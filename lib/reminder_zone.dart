// المنطقة الزمنية اللي التذكيرات بتتظبط عليها.
//
// الجهاز بيقول اسم منطقته (flutter_timezone)، و`timezone` بيحوّله لمنطقة. لو
// الاسم مش موجود في الداتا اللي مع الحزمة، بنقع على فرق التوقيت الحالي بدل ما
// نسيب الجدولة على UTC — تذكير ٩ الصبح بتوقيت جرينتش في القاهرة بيوصل ١١.
//
// الفخ اللي كان بيوقع التهيئة: `Etc/GMT±n` إشارته **معكوسة** (Etc/GMT-2 يعني
// +02:00)، وصفر مالوش اسم بالصيغة دي. الداتا اللي بتشحن مع `timezone` فيها
// `Etc/GMT` بس، مش `Etc/GMT-0` ولا `Etc/GMT+0` — فجهاز توقيته UTC كان بيطلع
// `Location with the name "Etc/GMT-0" doesn't exist` والتهيئة كلها تفشل.
import 'package:timezone/timezone.dart' as tz;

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

/// بيحط منطقة الجهاز من فرق التوقيت بالساعات، وبيرجّع الاسم اللي استخدم.
///
/// لو حتى `Etc/GMT` مش موجود (داتا ناقصة)، بيرجع UTC بدل ما يرمي: تذكير في
/// توقيت غلط أحسن من تطبيق مالوش تذكيرات خالص.
String setLocalZoneFromOffsetHours(int hours) {
  final String name = etcGmtZoneName(hours);
  try {
    tz.setLocalLocation(tz.getLocation(name));
    return name;
  } catch (_) {
    tz.setLocalLocation(tz.UTC);
    return 'UTC';
  }
}
