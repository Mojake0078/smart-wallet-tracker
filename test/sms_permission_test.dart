// قرار إذن قراءة الرسايل، والحالة اللي بتتحوّل من رد النظام.
//
// الاختبارات دي على المنطق لوحده: مفيش ويدجت ولا قاعدة بيانات، لأن الغلط اللي
// بنمنعه هو قرار («نسأل؟ نعرض صف؟ نودّي فين؟») مش رسمة.
import 'package:flutter_test/flutter_test.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:smart_bank_tracker_egypt/sms_permission.dart';

void main() {
  group('smsAccessFromStatus', () {
    test('granted stays granted', () {
      expect(smsAccessFromStatus(PermissionStatus.granted), SmsAccess.granted);
    });

    test('denied is denied, not blocked', () {
      expect(smsAccessFromStatus(PermissionStatus.denied), SmsAccess.denied);
    });

    test('permanently denied is its own state', () {
      expect(
        smsAccessFromStatus(PermissionStatus.permanentlyDenied),
        SmsAccess.permanentlyDenied,
      );
    });

    test('restricted takes the settings path too', () {
      // سياسة جهاز أو قيود أبوية: مفيش طلب بيظهر، فالطريق هو الإعدادات.
      expect(
        smsAccessFromStatus(PermissionStatus.restricted),
        SmsAccess.permanentlyDenied,
      );
    });

    test('limited and provisional count as granted', () {
      expect(smsAccessFromStatus(PermissionStatus.limited), SmsAccess.granted);
      expect(
        smsAccessFromStatus(PermissionStatus.provisional),
        SmsAccess.granted,
      );
    });
  });

  group('SmsAccessPrompt', () {
    test('asks on launch when denied and never asked', () {
      const SmsAccessPrompt prompt = SmsAccessPrompt(
        access: SmsAccess.denied,
        askedBefore: false,
      );
      expect(prompt.askOnLaunch, isTrue);
    });

    test('does not ask a second time after being asked', () {
      const SmsAccessPrompt prompt = SmsAccessPrompt(
        access: SmsAccess.denied,
        askedBefore: true,
      );
      expect(prompt.askOnLaunch, isFalse);
    });

    test('never asks when the permission is already granted', () {
      const SmsAccessPrompt prompt = SmsAccessPrompt(
        access: SmsAccess.granted,
        askedBefore: false,
      );
      expect(prompt.askOnLaunch, isFalse);
    });

    test('never asks when the platform did not answer', () {
      // «مش عارف» مش دليل على رفض: مفيش حوار على شكّ.
      const SmsAccessPrompt prompt = SmsAccessPrompt(
        access: SmsAccess.unknown,
        askedBefore: false,
      );
      expect(prompt.askOnLaunch, isFalse);
    });

    test('never asks when the permission is blocked for good', () {
      // الطلب مابيوصلش للنظام أصلاً؛ السؤال بيبقى حوار من غير أثر.
      const SmsAccessPrompt prompt = SmsAccessPrompt(
        access: SmsAccess.permanentlyDenied,
        askedBefore: false,
      );
      expect(prompt.askOnLaunch, isFalse);
    });

    test('the home row shows while the permission is missing', () {
      for (final SmsAccess access in <SmsAccess>[
        SmsAccess.denied,
        SmsAccess.permanentlyDenied,
      ]) {
        expect(
          SmsAccessPrompt(access: access, askedBefore: true).showHomeRow,
          isTrue,
          reason: 'الصف لازم يفضل بعد «مش دلوقتي» وبعد الرفض النهائي',
        );
      }
    });

    test('no home row when granted or unknown', () {
      for (final SmsAccess access in <SmsAccess>[
        SmsAccess.granted,
        SmsAccess.unknown,
      ]) {
        expect(
          SmsAccessPrompt(access: access, askedBefore: true).showHomeRow,
          isFalse,
        );
      }
    });

    test('only the blocked state sends the tap to settings', () {
      expect(
        const SmsAccessPrompt(
          access: SmsAccess.permanentlyDenied,
          askedBefore: true,
        ).tapOpensSettings,
        isTrue,
      );
      expect(
        const SmsAccessPrompt(
          access: SmsAccess.denied,
          askedBefore: true,
        ).tapOpensSettings,
        isFalse,
      );
    });
  });

  group('SmsAccessGateway', () {
    tearDown(SmsAccessGateway.reset);

    test('a platform that cannot answer is unknown, not denied', () async {
      SmsAccessGateway.status = () async =>
          throw StateError('no platform channel');
      expect(await SmsAccessGateway.read(), SmsAccess.unknown);
    });

    test('a failing request is unknown too', () async {
      SmsAccessGateway.status = () async => PermissionStatus.denied;
      SmsAccessGateway.request = () async =>
          throw StateError('no platform channel');
      expect(await SmsAccessGateway.ask(), SmsAccess.unknown);
    });

    test(
      'asking never re-requests when the permission is already there',
      () async {
        var requests = 0;
        SmsAccessGateway.status = () async => PermissionStatus.granted;
        SmsAccessGateway.request = () async {
          requests++;
          return PermissionStatus.granted;
        };
        expect(await SmsAccessGateway.ask(), SmsAccess.granted);
        expect(requests, 0);
      },
    );

    test('asking returns what the system answered', () async {
      SmsAccessGateway.status = () async => PermissionStatus.denied;
      SmsAccessGateway.request = () async => PermissionStatus.denied;
      expect(await SmsAccessGateway.ask(), SmsAccess.denied);
    });
  });
}
