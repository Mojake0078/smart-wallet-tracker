// المنطقة الزمنية للتذكيرات: صفر وUTC كانوا بيكسروا التهيئة.
//
// الخط اللي كان بيتكرر في كل رن: `REMINDER_INIT_FAILED >>> Location with the
// name "Etc/GMT-0" doesn't exist`. السبب إن الاسم كان بيتكتب بالصيغة العادية
// لفرق الصفر، وصفر مالوش اسم بالصيغة دي في داتا `timezone` (الموجود Etc/GMT).
// الاختبارات دي بتقفل الباب على الحالة دي وعلى الحالات اللي حواليها.
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/reminder_zone.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

void main() {
  setUpAll(tzdata.initializeTimeZones);

  test('صفر بيرجع Etc/GMT — الاسم اللي في الداتا', () {
    expect(etcGmtZoneName(0), 'Etc/GMT');
    // اللي كان بيحصل: الصيغة العادية على صفر.
    expect(() => tz.getLocation('Etc/GMT-0'), throwsA(anything),
        reason: 'Etc/GMT-0 مش في داتا الحزمة، وده كان سبب فشل التهيئة');
    expect(tz.getLocation(etcGmtZoneName(0)).name, 'Etc/GMT');
  });

  test('الإشارة معكوسة زي قاعدة البيانات', () {
    expect(etcGmtZoneName(2), 'Etc/GMT-2');
    expect(etcGmtZoneName(-5), 'Etc/GMT+5');
    final tz.Location cairoish = tz.getLocation(etcGmtZoneName(2));
    expect(
      tz.TZDateTime.now(cairoish).timeZoneOffset,
      const Duration(hours: 2),
      reason: 'Etc/GMT-2 يعني +02:00',
    );
    final tz.Location west = tz.getLocation(etcGmtZoneName(-5));
    expect(tz.TZDateTime.now(west).timeZoneOffset, const Duration(hours: -5));
  });

  test('كل فرق من -12 لـ14 بيدي منطقة موجودة فعلًا', () {
    for (int hours = -12; hours <= 14; hours += 1) {
      final String name = etcGmtZoneName(hours);
      expect(() => tz.getLocation(name), returnsNormally,
          reason: 'ساعة $hours → $name');
    }
  });

  test('فرق بره المدى بيرجع UTC بدل ما يرمي', () {
    expect(etcGmtZoneName(20), 'Etc/GMT');
    expect(etcGmtZoneName(-20), 'Etc/GMT');
    expect(tz.getLocation(etcGmtZoneName(20)).name, 'Etc/GMT');
  });

  test('تثبيت المنطقة على UTC بينجح ويرجّع الاسم', () {
    final String used = setLocalZoneFromOffsetHours(0);
    expect(used, 'Etc/GMT');
    expect(tz.local.name, 'Etc/GMT');
    expect(tz.TZDateTime.now(tz.local).timeZoneOffset, Duration.zero);
  });

  test('تثبيت المنطقة على القاهرة (+2) بينجح ويرجّع الاسم', () {
    final String used = setLocalZoneFromOffsetHours(2);
    expect(used, 'Etc/GMT-2');
    expect(tz.TZDateTime.now(tz.local).timeZoneOffset, const Duration(hours: 2));
  });
}
