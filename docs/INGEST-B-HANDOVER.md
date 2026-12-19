# تسليم مسار استقبال المدخلات (ب): صوت، صورة فاتورة، جملة واحدة

الفرع: `work/ora-ingest-b`، مبني على `work/ora-1.0` عند `c3c600c`.
البنود: ٦ (تسجيل بالصوت وأوفلاين مع حصة شهرية)، ٧ (تصوير فاتورة وقراءتها)،
٨ (تسجيل من جملة واحدة).

## الملفات اللي المسار عملها

| الملف | إيه فيه |
|---|---|
| `lib/ora/ingest_b/draft.dart` | `IngestDraft` و`IngestSource` وحد الثقة `kReadyConfidence` |
| `lib/ora/ingest_b/arabic_match.dart` | توحيد النص العربي، مطابقة الكلمات، قراءة الأرقام والتواريخ |
| `lib/ora/ingest_b/sentence_parser.dart` | `parseExpenseSentence(raw, {now, source})` |
| `lib/ora/ingest_b/invoice_parser.dart` | `parseInvoiceText(ocrText, {now})` |
| `lib/ora/ingest_b/voice_quota.dart` | `VoiceQuotaStore` و`MetaStore` (الحصة الشهرية) |
| `lib/ora/ingest_b/voice_intake.dart` | `SpeechRecognizer` و`PlatformSpeechRecognizer` (قناة `ora/ingest_b/voice`) |
| `lib/ora/ingest_b/invoice_image.dart` | `InvoiceImagePicker` (منتقي النظام) و`InvoiceTextReader` |
| `lib/ora/ingest_b/ingest_store.dart` | `IngestSink` و`ReviewQueueSink` و`DatabaseMetaStore` |
| `lib/ora/ingest_b/ingest_draft_page.dart` | شاشة تأكيد المدخل |
| `lib/ora/ingest_b/ingest_b_page.dart` | شاشة «سجّل مصروف» |
| `lib/ora/ingest_b/track.dart` | `ingestBTrack` (صف الإعدادات) |
| `android/app/src/main/kotlin/.../ora/OraIngestBVoice.kt` | التعرف على الكلام أوفلاين من خدمة أندرويد |
| `test/ora/ingest_b_*.dart` | اختبارات البنود + مولّد اللقطات |
| `test/shots/ora-ingest-b/*.png` | اللقطات |

## اللي مسار الدمج بيضيفه (سطر واحد لكل حاجة، ومفيش تعديل على كود قائم)

1. `lib/ora/track_registry.dart` — في `oraTracks`:

   ```dart
   ingestBTrack,
   ```

   ومعاها في أول الملف: `import 'ingest_b/track.dart';`

   كده صف «سجّل مصروف» بيظهر في الإعدادات تحت سجل التغييرات، والشاشة بتتفتح
   من غير أي لمسة في `lib/main.dart` أو `lib/settings_page.dart`.

2. `android/app/src/main/AndroidManifest.xml` — إذن الميكروفون:

   ```xml
   <uses-permission android:name="android.permission.RECORD_AUDIO" />
   ```

3. `MainActivity.configureFlutterEngine` — بعد باقي القنوات:

   ```kotlin
   OraIngestBVoice.attach(flutterEngine, this)
   ```

   الـ`this` هو الـActivity، وهو اللي بيدّي الـContext. مش بنقرا الـContext من
   الـ`FlutterEngine`: `engine.applicationContext` مش موجودة في نسخة الـengine
   اللي بنتبني عليها، والبناء فشل عليها (`unresolved reference`).

   ومعاها: `import com.example.smart_bank_tracker_egypt.ora.OraIngestBVoice`

من غير (٢) و(٣) الشاشة شغالة بالكامل ما عدا الصوت: بترجّع رسالة عربية
(«خدمة التعرف على الكلام مش على الجهاز») والكتابة شغالة زي ما هي.

## مسار التسجيل

مفيش دفتر تاني. المدخل بيمر على:

1. `ReviewQueueSink.queuePending(...)` → `DatabaseService.recordRejectedMessages`
   → صف `pending` في `sms_review_queue` (نفس جدول رسايل البنك اللي المحلّل
   رفضها، وبيظهر في نفس شاشة «رسايل محتاجة مراجعة»).
2. بعد تأكيد المستخدم: `ReviewQueueSink.saveConfirmed(...)` →
   `DatabaseService.createTransactionFromReviewMessage` → صف في `transactions`،
   صف المراجعة بيبقى `created`، والرصيد بيتحرك — كله في ترانزاكشن واحدة.

`raw_sms` بياخد النص اللي اتقال أو اللي اتقرا زي ما هو، و`dedupe_key` بيبدأ
بـ`review|`، فالمدخل ما بيتسجلش مرتين.

## قاعدة القرار

`IngestDraft.ready` بيبقى صح لما المبلغ والمتجر موجودين والثقة ≥ `0.75`.
اللي مش جاهز بيظهر في الشاشة بلون تحذيري مع سبب النقص، وزرار «سجّل المعاملة»
مقفول — الطريق الوحيد «حفظ في المراجعة». لو المستخدم هو اللي كتب المبلغ
والمتجر الناقصين، الزرار بيفتح: ده كلامه هو مش تخمين المحلّل.

## اللي لسه مش متوصل

- **محرّك قراءة الفواتير (OCR).** الواجهة `InvoiceTextReader` موجودة، والتنفيذ
  الحالي `MissingInvoiceTextReader` بيرجّع رسالة عربية واضحة. السبب: ML Kit
  (اللي البند بيسميه) مالوش دعم للسكربت العربي، والبديل المجاني على الجهاز
  محتاج حزمة أو ملف نموذج جديد، ودي حاجة بتتقرر قبل ما تتضاف.
- **الكوتلن**: الملف `OraIngestBVoice.kt` بيتكمبايل نضيف (صفر أخطاء وصفر
  تحذيرات) بمترجم Kotlin على `android.jar` بتاع API 36 وعلى
  `flutter_embedding_release` بتاع نفس الـengine (9512202666)، والنسخة القديمة
  اللي بتقرا `engine.applicationContext` بتفشل بنفس الخطأ اللي وقّف البناء.
  اللي ما كملش هنا هو `assembleRelease` كامل: البيئة عندي ١ جيجا رام وسقف
  ١٢٠ ثانية للأمر، وGradle محتاج يخلص إعداد المشروع في مرة واحدة. الـCI بتاع
  المشروع هو اللي بيكمّل الـAPK.
- **الشاشة مش متسجلة في `oraTracks`**: السطر بيضيفه مسار الدمج زي ما القاعدة
  بتقول.

## اللقطات

`test/shots/ora-ingest-b/` فيها: الشاشة نهاري وليلي، تأكيد مدخل واضح، تأكيد
مدخل مش واضح، وشيت الجملة. الملف `test/ora/ingest_b_shots_test.dart` مولّد
لقطات (بيحدّث الصور ويعدّي) مش مقارنة، فمفيش لقطة موجودة بتتحرك.
