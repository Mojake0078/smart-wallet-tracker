package com.example.smart_bank_tracker_egypt

import android.os.Bundle
import java.io.File

import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import com.example.smart_bank_tracker_egypt.ora.OraIngestBVoice
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel

// FlutterFragmentActivity مش FlutterActivity: قفل التطبيق بيستخدم local_auth،
// والـBiometricPrompt بتاع أندرويد بيطلب Activity فيها FragmentManager.
class MainActivity : FlutterFragmentActivity() {

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        // أرقام التطبيق ما تظهرش في صورة شاشة التطبيقات الأخيرة.
        RecentsPrivacy.apply(this)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        // قناة الصوت لمسار «سجّل مصروف»: الـContext من الـActivity، مش من الـengine.
        OraIngestBVoice.attach(flutterEngine, this)
        // النسخة الاحتياطية التلقائية: الكتابة في «التنزيلات/SmartWallet»،
        // مكان بره مساحة التطبيق بيفضل بعد إلغاء التثبيت.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "smart_wallet/backup_storage")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "saveToDownloads" -> {
                        val fileName = call.argument<String>("fileName")
                        val bytes = call.argument<ByteArray>("bytes")
                        if (fileName == null || bytes == null) {
                            result.error("bad_args", "fileName/bytes مطلوبين", null)
                        } else {
                            result.success(BackupStorage.write(this, fileName, bytes))
                        }
                    }
                    else -> result.notImplemented()
                }
            }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "smart_wallet/sms_inbox")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "inboxPath" -> result.success(File(filesDir, "sms_inbox.jsonl").absolutePath)
                    // وقت أول تثبيت التطبيق (مللي ثانية). الفتح الأول بيستخدمه
                    // كأرضية: رسالة وصلت بعد التثبيت جديدة، واللي قبله أرشيف.
                    "firstInstallTime" -> result.success(firstInstallTime())
                    "takeInbox" -> result.success(SmsInboxStore.take(this))
                    "ackInbox" -> result.success(SmsInboxStore.acknowledge(this))
                    else -> result.notImplemented()
                }
            }
        // سطح الشاشة الرئيسية: تحديث الودجت وتثبيته. المنطق كله في ملفه.
        OraSurfaceChannel.attach(this, flutterEngine.dartExecutor.binaryMessenger)
        // Tells the running app that the receiver queued a message, so it can
        // import and refresh immediately instead of waiting for a restart.
        EventChannel(flutterEngine.dartExecutor.binaryMessenger, "smart_wallet/sms_inbox_events")
            .setStreamHandler(object : EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                    SmsInboxEvents.attach(events)
                }

                override fun onCancel(arguments: Any?) {
                    SmsInboxEvents.attach(null)
                }
            })
    }

    /// وقت أول تثبيت التطبيق على الجهاز، أو null لو النظام ماعطاش الرقم.
    /// (getPackageInfo(String, int) مهجور في API 33 بس لسه بيشتغل، وبديله
    /// PackageInfoFlags مش موجود في الإصدارات الأقدم.)
    @Suppress("DEPRECATION")
    private fun firstInstallTime(): Long? = try {
        packageManager.getPackageInfo(packageName, 0).firstInstallTime
    } catch (error: Exception) {
        null
    }
}
