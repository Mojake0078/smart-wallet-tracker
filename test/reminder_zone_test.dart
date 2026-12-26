// المنطقة الزمنية للتذكيرات: صفر وUTC كانوا بيكسروا التهيئة.
//
// الخط اللي كان بيتكرر في كل رن: `REMINDER_INIT_FAILED >>> Location with the
// name "Etc/GMT-0" doesn't exist`. السبب إن الاسم كان بيتكتب بالصيغة العادية
// لفرق الصفر، وصفر مالوش اسم بالصيغة دي في داتا `timezone` (الموجود Etc/GMT).
//
// والاختبارات هنا بتغطي الترتيب كله: معرّف IANA الأول (وبيعرف التوقيت
// الصيفي)، وبعده فولباك بالساعة الكاملة، والإزاحة الكسرية بترجع UTC بتقول
// إنها مش دقيقة بدل ما تجدول في ساعة غلط.
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/reminder_zone.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

void main() {
  setUpAll(tzdata.initializeTimeZones);

  group('الفولباك بالإزاحة', () {
    test('صفر بيرجع Etc/GMT — الاسم اللي في الداتا', () {
      expect(etcGmtZoneName(0), 'Etc/GMT');
      // اللي كان بيحصل: الصيغة العادية على صفر.
      expect(
        () => tz.getLocation('Etc/GMT-0'),
        throwsA(anything),
        reason: 'Etc/GMT-0 مش في داتا الحزمة، وده كان سبب فشل التهيئة',
      );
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
        expect(
          () => tz.getLocation(name),
          returnsNormally,
          reason: 'ساعة $hours → $name',
        );
      }
    });

    test('فرق بره المدى بيرجع UTC بدل ما يرمي', () {
      expect(etcGmtZoneName(20), 'Etc/GMT');
      expect(etcGmtZoneName(-20), 'Etc/GMT');
      expect(tz.getLocation(etcGmtZoneName(20)).name, 'Etc/GMT');
    });

    test('تثبيت المنطقة على UTC بينجح ويرجّع الاسم', () {
      final LocalZone zone = setLocalZone(offset: Duration.zero);
      expect(zone.name, 'Etc/GMT');
      expect(zone.exact, isTrue);
      expect(tz.local.name, 'Etc/GMT');
      expect(tz.TZDateTime.now(tz.local).timeZoneOffset, Duration.zero);
    });

    test('تثبيت المنطقة على القاهرة (+2) بينجح ويرجّع الاسم', () {
      final LocalZone zone = setLocalZone(offset: const Duration(hours: 2));
      expect(zone.name, 'Etc/GMT-2');
      expect(zone.exact, isTrue);
      expect(
        tz.TZDateTime.now(tz.local).timeZoneOffset,
        const Duration(hours: 2),
      );
    });

    test('إزاحة كسرية (+5:30) بترجع UTC وتقول إنها مش دقيقة', () {
      final LocalZone zone = setLocalZone(
        offset: const Duration(hours: 5, minutes: 30),
      );
      expect(
        zone.exact,
        isFalse,
        reason: 'نص ساعة مالهاش اسم Etc/GMT، والسكوت معناه تذكير في ساعة غلط',
      );
      expect(zone.name, 'UTC');
      expect(
        tz.local.name,
        'Etc/UTC',
        reason: 'المنطقة اللي اتحطت فعلًا هي UTC',
      );
    });
  });

  test('الفولباك القديم كان بيأخر التذكير ٣٠ دقيقة بصمت', () {
    // اللي كان بيحصل: +5:30 → inHours = 5 → Etc/GMT-5 (+05:00)، فالتذكير
    // ٩ الصبح بيتحفظ 4:00Z بدل 3:30Z — نص ساعة تأخير من غير أي رسالة.
    final tz.Location old = tz.getLocation('Etc/GMT-5');
    final tz.TZDateTime oldAt = tz.TZDateTime(old, 2026, 12, 21, 9);
    final tz.Location kolkata = tz.getLocation('Asia/Kolkata');
    final tz.TZDateTime rightAt = tz.TZDateTime(kolkata, 2026, 12, 21, 9);
    expect(oldAt.toUtc(), DateTime.utc(2026, 12, 21, 4));
    expect(rightAt.toUtc(), DateTime.utc(2026, 12, 21, 3, 30));
    expect(
      oldAt.toUtc().difference(rightAt.toUtc()),
      const Duration(minutes: 30),
      reason: 'دي الـ٣٠ دقيقة اللي كانت بتضيع في سكوت',
    );
  });

  group('معرّف المنطقة من الجهاز', () {
    test('UTC بمعرّفه بيتحط (UTC = Etc/UTC في الحزمة)', () {
      final LocalZone zone = setLocalZone(
        identifier: 'UTC',
        offset: Duration.zero,
      );
      expect(zone.name, 'Etc/UTC');
      expect(zone.exact, isTrue);
      expect(tz.TZDateTime.now(tz.local).timeZoneOffset, Duration.zero);
    });

    test('القاهرة: المعرّف بيعرف التوقيت الصيفي، مش إزاحة ثابتة', () {
      final LocalZone zone = setLocalZone(
        identifier: 'Africa/Cairo',
        offset: const Duration(hours: 2),
      );
      expect(zone.name, 'Africa/Cairo');
      expect(zone.exact, isTrue);
      // يناير +02:00، يوليو +03:00 — الإزاحة الثابتة كانت هتغلط نص السنة.
      final tz.TZDateTime winter = tz.TZDateTime(tz.local, 2026, 1, 15, 9);
      final tz.TZDateTime summer = tz.TZDateTime(tz.local, 2026, 7, 15, 9);
      expect(winter.timeZoneOffset, const Duration(hours: 2));
      expect(summer.timeZoneOffset, const Duration(hours: 3));
      expect(winter.timeZoneName, isNotEmpty);
    });

    test('كولكاتا (+5:30): المعرّف بيدي النص ساعة بدل ما نقع على UTC', () {
      final LocalZone zone = setLocalZone(
        identifier: 'Asia/Kolkata',
        offset: const Duration(hours: 5, minutes: 30),
      );
      expect(zone.name, 'Asia/Kolkata');
      expect(zone.exact, isTrue);
      final tz.TZDateTime at = tz.TZDateTime(tz.local, 2026, 12, 20, 9);
      expect(at.timeZoneOffset, const Duration(hours: 5, minutes: 30));
      // ٩ الصبح في كولكاتا = 3:30 UTC، والجدولة بتتحفظ باللحظة دي.
      expect(at.toUtc(), DateTime.utc(2026, 12, 20, 3, 30));
    });

    test('معرّف مش معروف بيرجع للفولباك بالساعة الكاملة', () {
      final LocalZone zone = setLocalZone(
        identifier: 'Mars/Olympus',
        offset: const Duration(hours: 2),
      );
      expect(zone.name, 'Etc/GMT-2');
      expect(zone.exact, isTrue);
    });
  });

  group('الجدولة نفسها', () {
    test('تذكير ٩ الصبح على UTC بيتحفظ 9:00Z', () {
      setLocalZone(identifier: 'UTC', offset: Duration.zero);
      final tz.TZDateTime at = tz.TZDateTime(tz.local, 2026, 12, 21, 9);
      expect(at.toUtc(), DateTime.utc(2026, 12, 21, 9));
    });

    test('تذكير ٩ الصبح في القاهرة الشتا بيتحفظ 7:00Z', () {
      setLocalZone(
        identifier: 'Africa/Cairo',
        offset: const Duration(hours: 2),
      );
      final tz.TZDateTime at = tz.TZDateTime(tz.local, 2026, 12, 21, 9);
      expect(at.toUtc(), DateTime.utc(2026, 12, 21, 7));
    });
  });
}
