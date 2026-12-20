package com.example.smart_bank_tracker_egypt

import android.content.Context
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import java.io.File

/**
 * قناة `smart_wallet/sms_inbox` في مكان واحد، عشان المحرّك اللي بيشتغل من غير
 * واجهة (لما رسالة تيجي والتطبيق مقفول) يلاقي نفس الأوامر اللي الـActivity
 * بتسجّلها.
 *
 * `takeInbox` بتنقل الملف المنتظر لـprocessing، فالاتنين ما ياخدوش نفس الدفعة.
 */
internal object SmsInboxChannel {

    fun attach(messenger: BinaryMessenger, context: Context) {
        MethodChannel(messenger, "smart_wallet/sms_inbox")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "inboxPath" -> result.success(File(context.filesDir, "sms_inbox.jsonl").absolutePath)
                    "takeInbox" -> result.success(SmsInboxStore.take(context))
                    "ackInbox" -> result.success(SmsInboxStore.acknowledge(context))
                    else -> result.notImplemented()
                }
            }
    }
}
