// رسالة واحدة لازم تبقى معاملة واحدة.
//
// صاحب المشروع، ١٢ ديسمبر: صفين بـ-717.00، واحد «خصم من الحساب» والتاني «hawawshi»،
// نفس المرسل ونفس المبلغ. التطبيق بيقرا الرسالة من مكانين: مستقبل الرسايل،
// وإشعار تطبيق الرسايل. نص الإشعار ساعات مختصر، فالمفتاح مابيتطابقش والرسالة
// بتتسجل مرتين.
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/main.dart';

void main() {
  test('إشعار تطبيق رسايل بيتساب للصندوق لما الصلاحية موجودة', () {
    expect(
      NotificationTrackerService.shouldReadNotification(
        'com.google.android.apps.messaging',
        smsPermissionGranted: true,
      ),
      isFalse,
      reason: 'الرسالة دي واصلة من الصندوق، والإشعار نسخة تانية منها',
    );
    expect(
      NotificationTrackerService.shouldReadNotification(
        'com.samsung.android.messaging',
        smsPermissionGranted: true,
      ),
      isFalse,
    );
  });

  test('من غير صلاحية الرسايل، الإشعار هو المصدر الوحيد', () {
    expect(
      NotificationTrackerService.shouldReadNotification(
        'com.google.android.apps.messaging',
        smsPermissionGranted: false,
      ),
      isTrue,
    );
  });

  test('إنستاباي مش رسالة، إشعاره بيتقرا في الحالتين', () {
    for (final bool granted in <bool>[true, false]) {
      expect(
        NotificationTrackerService.shouldReadNotification(
          'com.egyptianbanks.instapay',
          smsPermissionGranted: granted,
        ),
        isTrue,
      );
    }
  });

  test('أي تطبيق تاني مابيتقراش', () {
    expect(
      NotificationTrackerService.shouldReadNotification(
        'com.whatsapp',
        smsPermissionGranted: true,
      ),
      isFalse,
    );
  });
}
