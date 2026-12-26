// المحافظ التلاتة (101/102/103): إشعار بيتقرا بس لو فيه مبلغ.
//
// المشكلة: Ana Vodafone وetisalat money وOrange Max it هي تطبيق الشركة كله،
// مش محفظة معزولة — فواتير وعروض وإعلانات كمان، وأي رقم في إعلان ممكن يتقري
// كمعاملة. الحل: الحزمة مسموحة، والشرط على النص: فيه مبلغ ولا لأ. الشرط على
// شكل المبلغ مش على كلمة، عشان مايبقاش قايمة كلمات بتتفرّع.
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/main.dart';

const String vodafone = 'com.emeint.android.myservices';
const String etisalat = 'com.etisalat.flous';
const String orange = 'com.orange.mobinilandme';

bool read(String package, String? body, {bool smsPermissionGranted = true}) =>
    NotificationTrackerService.shouldReadNotification(
      package,
      smsPermissionGranted: smsPermissionGranted,
      body: body,
    );

void main() {
  group('المبلغ: إيه اللي بيتحسب مبلغ', () {
    test('رقم بعملة قبله أو بعده', () {
      expect(
        NotificationTrackerService.notificationCarriesAmount(
          'تم تحويل 500 جم من محفظتك',
        ),
        isTrue,
      );
      expect(
        NotificationTrackerService.notificationCarriesAmount(
          'تم خصم 1,250.75 EGP من محفظتك',
        ),
        isTrue,
      );
      expect(
        NotificationTrackerService.notificationCarriesAmount(
          'EGP 300 تم خصمها',
        ),
        isTrue,
      );
    });

    test('رقم بخانتين عشريتين من غير عملة', () {
      expect(
        NotificationTrackerService.notificationCarriesAmount(
          'رصيدك الحالي 9,000.00',
        ),
        isTrue,
      );
      expect(
        NotificationTrackerService.notificationCarriesAmount('مبلغ 250.50'),
        isTrue,
      );
    });

    test('النسبة المئوية والرقم اللي في عرض من غير عملة مش مبلغ', () {
      expect(
        NotificationTrackerService.notificationCarriesAmount(
          'خصم 20% على أول عملية',
        ),
        isFalse,
      );
      expect(
        NotificationTrackerService.notificationCarriesAmount(
          'وفر 15% في كل مرة',
        ),
        isFalse,
      );
      expect(
        NotificationTrackerService.notificationCarriesAmount(
          'اعرف أكتر عن خدماتنا الجديدة',
        ),
        isFalse,
      );
      expect(
        NotificationTrackerService.notificationCarriesAmount(null),
        isFalse,
      );
      expect(
        NotificationTrackerService.notificationCarriesAmount('   '),
        isFalse,
      );
    });
  });

  group('بوابة الحزم التلاتة', () {
    test('إشعار فيه مبلغ بيتقرا', () {
      for (final String package in <String>[vodafone, etisalat, orange]) {
        expect(
          read(package, 'تم خصم 100.00 جم من محفظتك'),
          isTrue,
          reason: package,
        );
        expect(
          read(package, 'تم تحويل 250 جم لرقم 01012345678'),
          isTrue,
          reason: package,
        );
      }
    });

    test('إشعار مالوش مبلغ مايتقراش خالص', () {
      for (final String package in <String>[vodafone, etisalat, orange]) {
        expect(
          read(package, 'خصم 20% على أول عملية'),
          isFalse,
          reason: package,
        );
        expect(read(package, 'عرض جديد: وفر 15%'), isFalse, reason: package);
        expect(
          read(package, 'فاتورتك الشهرية جاهزة'),
          isFalse,
          reason: package,
        );
        expect(read(package, null), isFalse, reason: package);
      }
    });

    test('الباقي زي ما كان: إنستاباي وتطبيقات الرسايل', () {
      expect(read('com.egyptianbanks.instapay', 'أي نص'), isTrue);
      expect(
        read('com.egyptianbanks.instapay', null),
        isTrue,
        reason: 'إنستاباي مالوش شرط مبلغ',
      );
      expect(
        read(
          'com.google.android.apps.messaging',
          'تم خصم 100 جم',
          smsPermissionGranted: false,
        ),
        isTrue,
      );
      expect(
        read(
          'com.google.android.apps.messaging',
          'تم خصم 100 جم',
          smsPermissionGranted: true,
        ),
        isFalse,
        reason: 'تطبيق رسايل بيتساب للصندوق لما الصلاحية موجودة',
      );
    });

    test('حزمة بره القايمة مايتقراش حتى لو فيها مبلغ', () {
      expect(read('com.whatsapp', 'تم خصم 500 جم'), isFalse);
      expect(read('com.orange.mobinilandme.ads', 'تم خصم 500 جم'), isFalse);
    });
  });
}
