// البند ٦ (الجزء اللي بيتقاس من غير جهاز): حصة التسجيل الصوتي الشهرية،
// ورسايل التعرف الصوتي بالعربي.
//
// الحصة عدّاد محلي في `app_meta`: بيزيد مع كل تسجيل اتسمع، وبيبدأ من صفر لوحده
// أول ما الشهر يتغيّر، وما بيزيدش لما تكون خلصت.
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/tracks/ingest_b/voice_intake.dart';
import 'package:smart_bank_tracker_egypt/tracks/ingest_b/voice_quota.dart';

import 'ingest_b_fakes.dart';

/// الاختبارات دي عن القناة مش عن الإذن: بنعدّي الإذن عشان نوصل للقناة.
Future<bool> _micGranted() async => true;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('حصة الصوت', () {
    test('العدّاد بيزيد مع كل تسجيل، والباقي بينقص', () async {
      final MemoryMeta meta = MemoryMeta();
      const VoiceQuotaStore store = VoiceQuotaStore(monthlyLimit: 3);
      final DateTime now = DateTime(2026, 12, 17, 10);
      expect((await store.read(meta, now: now)).remaining, 3);
      await store.consume(meta, now: now);
      final VoiceQuota after = await store.consume(meta, now: now);
      expect(after.used, 2);
      expect(after.remaining, 1);
      expect(after.exhausted, isFalse);
    });

    test('لما الحصة تخلص، العدّاد ما بيزيدش والواجهة بتقول خلصت', () async {
      final MemoryMeta meta = MemoryMeta();
      const VoiceQuotaStore store = VoiceQuotaStore(monthlyLimit: 2);
      final DateTime now = DateTime(2026, 12, 17, 10);
      await store.consume(meta, now: now);
      await store.consume(meta, now: now);
      final VoiceQuota exhausted = await store.consume(meta, now: now);
      expect(exhausted.exhausted, isTrue);
      expect(exhausted.used, 2);
      expect(exhausted.remaining, 0);
      expect(exhausted.arabicSummary, 'فاضل 0 من 2 تسجيل صوتي في الشهر ده');
    });

    test('أول الشهر الجديد العدّاد بيرجع صفر لوحده', () async {
      final MemoryMeta meta = MemoryMeta();
      const VoiceQuotaStore store = VoiceQuotaStore(monthlyLimit: 2);
      await store.consume(meta, now: DateTime(2026, 12, 31, 23, 50));
      await store.consume(meta, now: DateTime(2026, 12, 31, 23, 55));
      final VoiceQuota january = await store.read(
        meta,
        now: DateTime(2027, 1, 1, 0, 5),
      );
      expect(january.month, '2027-01');
      expect(january.used, 0);
      expect(january.remaining, 2);
    });

    test('عدّاد مكتوب بايظ ما بيكسرش الشاشة', () async {
      final MemoryMeta meta = MemoryMeta();
      await meta.writeMeta(kVoiceQuotaKey, 'مش JSON');
      const VoiceQuotaStore store = VoiceQuotaStore(monthlyLimit: 5);
      final VoiceQuota quota = await store.read(
        meta,
        now: DateTime(2026, 12, 17),
      );
      expect(quota.used, 0);
      expect(quota.remaining, 5);
    });

    test('الشهر بصيغة سنة-شهر', () {
      expect(voiceQuotaMonth(DateTime(2026, 3, 9)), '2026-03');
      expect(voiceQuotaMonth(DateTime(2026, 12, 1)), '2026-12');
    });
  });

  group('رسايل التعرف الصوتي', () {
    test('كل كود خطأ ليه رسالة عربية بتقول للمستخدم يعمل إيه', () {
      expect(speechErrorInArabic('offline_unavailable'), contains('أوفلاين'));
      expect(speechErrorInArabic('no_match'), contains('ما سمعتش'));
      expect(speechErrorInArabic('busy'), contains('مشغول'));
      expect(speechErrorInArabic('permission'), contains('الميكروفون'));
      expect(speechErrorInArabic(null), contains('جرّب تاني'));
    });

    test('قناة الجهاز الغايبة بترجع رسالة عربية مش استثناء', () async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(PlatformSpeechRecognizer.channel, (
            MethodCall call,
          ) async {
            throw MissingPluginException('no channel');
          });
      addTearDown(() {
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(PlatformSpeechRecognizer.channel, null);
      });
      final SpeechOutcome outcome = await const PlatformSpeechRecognizer(
        ensurePermission: _micGranted,
      ).listenOnce();
      expect(outcome.hasText, isFalse);
      expect(outcome.error, contains('مش متاح'));
    });

    test('القناة بترجّع نص: بيتقرا زي ما هو', () async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(PlatformSpeechRecognizer.channel, (
            MethodCall call,
          ) async {
            expect(call.method, 'recognize');
            expect(
              (call.arguments as Map<Object?, Object?>)['locale'],
              'ar-EG',
            );
            return 'صرفت ٥٠ على القهوة';
          });
      addTearDown(() {
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(PlatformSpeechRecognizer.channel, null);
      });
      final SpeechOutcome outcome = await const PlatformSpeechRecognizer(
        ensurePermission: _micGranted,
      ).listenOnce();
      expect(outcome.text, 'صرفت ٥٠ على القهوة');
      expect(outcome.error, isNull);
    });

    test('خطأ أوفلاين من الجهاز بيوصل للمستخدم بالعربي', () async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(PlatformSpeechRecognizer.channel, (
            MethodCall call,
          ) async {
            throw PlatformException(code: 'offline_unavailable');
          });
      addTearDown(() {
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(PlatformSpeechRecognizer.channel, null);
      });
      final SpeechOutcome outcome = await const PlatformSpeechRecognizer(
        ensurePermission: _micGranted,
      ).listenOnce();
      expect(outcome.hasText, isFalse);
      expect(outcome.error, contains('حزمة اللغة العربية'));
    });
  });
}
