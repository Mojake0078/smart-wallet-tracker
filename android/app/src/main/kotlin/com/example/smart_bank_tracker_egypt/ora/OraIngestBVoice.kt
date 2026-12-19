package com.example.smart_bank_tracker_egypt.ora

import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Bundle
import android.speech.RecognitionListener
import android.speech.RecognizerIntent
import android.speech.SpeechRecognizer
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/**
 * التعرف على الكلام على الجهاز، أوفلاين.
 *
 * القناة: `ora/ingest_b/voice`، وطريقة واحدة: `recognize(locale)` بترجع النص.
 *
 * اللي بيعتمد عليه الطرف اللي في Dart: `lib/ora/ingest_b/voice_intake.dart`.
 *
 * مفيش حزمة جديدة هنا: كل حاجة من `android.speech` اللي في النظام. مفيش
 * سيرفر ومفيش مفتاح ومفيش فلوس، والطلب بيقول للخدمة إنه عايز التعرف **أوفلاين**
 * (`EXTRA_PREFER_OFFLINE`) عشان الصوت ما يترفعش للسحابة من غير ما المستخدم
 * يعرف. لو حزمة اللغة العربية مش متزّلة على الجهاز، الخدمة بترجع خطأ وبنرجّعه
 * بكود مفهوم والواجهة بتقوله بالعربي.
 *
 * التسجيل في التطبيق محتاج سطرين بره الملف ده، ومسارهما مسار الدمج:
 *
 *   1. `android/app/src/main/AndroidManifest.xml`:
 *        <uses-permission android:name="android.permission.RECORD_AUDIO"/>
 *   2. `MainActivity.configureFlutterEngine` بعد باقي القنوات:
 *        OraIngestBVoice.attach(flutterEngine, this)
 *
 * الاتنين سطر واحد لكل واحد، ومفيش أي تعديل على كود موجود غيرهم.
 */
object OraIngestBVoice {

    private const val CHANNEL = "ora/ingest_b/voice"

    private var pending: MethodChannel.Result? = null
    private var recognizer: SpeechRecognizer? = null

    fun attach(engine: FlutterEngine, context: Context) {
        // الـContext بييجي من الـActivity اللي بتنادي attach. مش بنقراه من
        // الـengine: `applicationContext` على FlutterEngine مش موجودة في
        // النسخة اللي بنتبني عليها، والبناء فشل عليها.
        val appContext = context.applicationContext ?: context
        MethodChannel(engine.dartExecutor.binaryMessenger, CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "recognize" -> recognize(
                        appContext,
                        call.argument<String>("locale"),
                        result,
                    )
                    else -> result.notImplemented()
                }
            }
    }

    /**
     * محاولة تعرف واحدة. بترجع النص أو كود خطأ، وبعدها بتقفل الخدمة.
     *
     * النداء كله على الخيط الرئيسي: `MethodChannel` بيوصل عليه، و
     * `SpeechRecognizer` لازم يتعمل ويتستخدم عليه.
     */
    private fun recognize(context: Context, localeTag: String?, result: MethodChannel.Result) {
        if (pending != null) {
            result.error("busy", "فيه محاولة تعرف شغالة", null)
            return
        }
        if (context.checkSelfPermission(android.Manifest.permission.RECORD_AUDIO) !=
            PackageManager.PERMISSION_GRANTED
        ) {
            result.error("permission", "التطبيق مش متسمح له بالميكروفون", null)
            return
        }
        if (!SpeechRecognizer.isRecognitionAvailable(context)) {
            result.error("unavailable", "خدمة التعرف على الكلام مش على الجهاز", null)
            return
        }

        pending = result
        val language = if (localeTag.isNullOrBlank()) "ar-EG" else localeTag
        val speech = SpeechRecognizer.createSpeechRecognizer(context)
        recognizer = speech
        speech.setRecognitionListener(object : RecognitionListener {
            override fun onResults(results: Bundle?) {
                val list = results?.getStringArrayList(SpeechRecognizer.RESULTS_RECOGNITION)
                finish(list?.firstOrNull(), null)
            }

            override fun onError(error: Int) {
                finish(null, codeFor(error))
            }

            override fun onReadyForSpeech(params: Bundle?) {}
            override fun onBeginningOfSpeech() {}
            override fun onRmsChanged(rmsdB: Float) {}
            override fun onBufferReceived(buffer: ByteArray?) {}
            override fun onEndOfSpeech() {}
            override fun onPartialResults(partialResults: Bundle?) {}
            override fun onEvent(eventType: Int, params: Bundle?) {}
        })

        val intent = Intent(RecognizerIntent.ACTION_RECOGNIZE_SPEECH).apply {
            putExtra(
                RecognizerIntent.EXTRA_LANGUAGE_MODEL,
                RecognizerIntent.LANGUAGE_MODEL_FREE_FORM
            )
            putExtra(RecognizerIntent.EXTRA_LANGUAGE, language)
            putExtra(RecognizerIntent.EXTRA_LANGUAGE_PREFERENCE, language)
            putExtra(RecognizerIntent.EXTRA_MAX_RESULTS, 1)
            putExtra(RecognizerIntent.EXTRA_PARTIAL_RESULTS, false)
            // أوفلاين صريح. لو الخدمة ما عندهاش حزمة اللغة، بترجع خطأ وبنقوله
            // للمستخدم بدل ما ترفع الصوت للسحابة.
            putExtra(RecognizerIntent.EXTRA_PREFER_OFFLINE, true)
        }
        speech.startListening(intent)
    }

    /** بيقفل المحاولة مرة واحدة، وبيرجّع الرد للـDart. */
    private fun finish(text: String?, error: String?) {
        val result = pending ?: return
        pending = null
        recognizer?.destroy()
        recognizer = null
        if (error != null) {
            result.error(error, null, null)
        } else {
            result.success(text)
        }
    }

    /** أكواد أندرويد، بالأسماء اللي `voice_intake.dart` بيفهمها. */
    private fun codeFor(error: Int): String = when (error) {
        SpeechRecognizer.ERROR_NO_MATCH,
        SpeechRecognizer.ERROR_SPEECH_TIMEOUT -> "no_match"

        SpeechRecognizer.ERROR_NETWORK,
        SpeechRecognizer.ERROR_NETWORK_TIMEOUT,
        SpeechRecognizer.ERROR_SERVER -> "offline_unavailable"

        SpeechRecognizer.ERROR_INSUFFICIENT_PERMISSIONS -> "permission"

        SpeechRecognizer.ERROR_RECOGNIZER_BUSY -> "busy"

        else -> "failed"
    }
}
