/// التعرف على الكلام على الجهاز.
///
/// الملف ده واجهة واحدة صغيرة: `SpeechRecognizer`. التنفيذ الحقيقي بينادي
/// خدمة التعرف اللي في أندرويد نفسها (مش سيرفر ومش خدمة مدفوعة)، عبر قناة
/// `ora/ingest_b/voice` اللي الطرف الأندرويدي بتاعها في
/// `android/app/src/main/kotlin/.../ora/OraIngestBVoice.kt`.
///
/// القناة بتطلب التعرف **أوفلاين** صريح. لو حزمة اللغة العربية مش متزّلة على
/// الجهاز، الخدمة بترجع خطأ وبنقوله للمستخدم بالعربي — مفيش رفع للصوت
/// للسحابة من غير ما يعرف.
library;

import 'package:flutter/services.dart';
import 'package:permission_handler/permission_handler.dart';

/// نتيجة محاولة تعرف واحدة.
class SpeechOutcome {
  const SpeechOutcome.recognized(this.text) : error = null;

  const SpeechOutcome.failed(this.error) : text = null;

  final String? text;
  final String? error;

  bool get hasText => (text ?? '').trim().isNotEmpty;
}

/// اللي بيسمع. الاختبار بيحط واحد مزيّف مكانه.
abstract class SpeechRecognizer {
  Future<SpeechOutcome> listenOnce();
}

/// بيطلب إذن الميكروفون، ويرجّع اتسمح ولا لأ.
typedef MicrophonePermission = Future<bool> Function();

/// طلب الإذن الحقيقي من النظام.
///
/// الميكروفون إذن خطير في أندرويد: وجوده في الـmanifest لوحده مش كفاية، لازم
/// المستخدم يسمح وقت التشغيل. بنطلبه عند أول محاولة سماع، مش عند فتح الشاشة،
/// عشان السؤال يبقى في السياق اللي بيفسّره.
Future<bool> requestMicrophonePermission() async {
  final PermissionStatus status = await Permission.microphone.status;
  if (status.isGranted || status.isLimited) return true;
  final PermissionStatus asked = await Permission.microphone.request();
  return asked.isGranted || asked.isLimited;
}

/// التعرف الصوتي من خدمة الجهاز، أوفلاين.
class PlatformSpeechRecognizer implements SpeechRecognizer {
  const PlatformSpeechRecognizer({this.ensurePermission = requestMicrophonePermission});

  /// طلب الإذن. الاختبار بيحط دالة مكانها عشان مايفتحش قناة النظام.
  final MicrophonePermission ensurePermission;

  /// اسم القناة. الطرف الأندرويدي لازم يسمع نفس الاسم.
  static const MethodChannel channel = MethodChannel('ora/ingest_b/voice');

  @override
  Future<SpeechOutcome> listenOnce() async {
    bool allowed;
    try {
      allowed = await ensurePermission();
    } catch (error) {
      // طلب الإذن نفسه فشل: مفيش سماع، والسبب بيتقال زي ما هو.
      return const SpeechOutcome.failed(
          'التطبيق محتاج إذن الميكروفون عشان يسمعك.');
    }
    if (!allowed) {
      return const SpeechOutcome.failed(
          'التطبيق محتاج إذن الميكروفون عشان يسمعك.');
    }
    try {
      final String? text = await channel.invokeMethod<String>(
        'recognize',
        <String, Object?>{'locale': 'ar-EG'},
      );
      if ((text ?? '').trim().isEmpty) {
        return const SpeechOutcome.failed('ما سمعتش جملة واضحة. جرّب تاني.');
      }
      return SpeechOutcome.recognized(text);
    } on MissingPluginException {
      return const SpeechOutcome.failed(
          'التعرف على الكلام مش متاح في النسخة دي من التطبيق.');
    } on PlatformException catch (error) {
      return SpeechOutcome.failed(speechErrorInArabic(error.code));
    }
  }
}

/// كود الخطأ اللي جاي من أندرويد، بالعربي اللي المستخدم يفهمه.
String speechErrorInArabic(String? code) => switch (code) {
      'offline_unavailable' =>
        'التعرف أوفلاين مش متاح. نزّل حزمة اللغة العربية من إعدادات الجهاز، أو اكتب الجملة.',
      'no_match' => 'ما سمعتش جملة واضحة. جرّب تاني في مكان أهدى.',
      'busy' => 'التعرف مشغول دلوقتي. استنى ثانية وجرّب تاني.',
      'permission' => 'التطبيق محتاج إذن الميكروفون عشان يسمعك.',
      'unavailable' => 'خدمة التعرف على الكلام مش على الجهاز. تقدر تكتب الجملة بدل الصوت.',
      _ => 'التعرف على الكلام ما اشتغلش. جرّب تاني أو اكتب الجملة.',
    };
