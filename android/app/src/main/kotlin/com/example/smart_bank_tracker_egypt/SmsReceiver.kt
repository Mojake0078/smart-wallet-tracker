package com.example.smart_bank_tracker_egypt

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.provider.Telephony
import org.json.JSONObject
import java.io.File
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale

/**
 * Receives SMS_RECEIVED and appends one JSON line per message to
 * files/sms_inbox.jsonl in the app's private storage.
 *
 * The point of writing to disk instead of holding the message in memory: an SMS
 * that arrives while the app is closed, or after it was force-stopped, must not
 * be lost. The receiver is started by the system broadcast, so it runs with no
 * Flutter engine attached.
 *
 * Multi-part messages (a long SMS split by the network) are joined here before
 * being written, so the parser sees one body.
 *
 * MainActivity exposes a rename-based drain/ack channel; Dart imports each
 * batch into SQLite before acknowledging it, so interrupted imports can retry.
 */
class SmsReceiver : BroadcastReceiver() {

    override fun onReceive(context: Context, intent: Intent) {
        if (intent.action != Telephony.Sms.Intents.SMS_RECEIVED_ACTION) return
        val messages = try {
            Telephony.Sms.Intents.getMessagesFromIntent(intent)
        } catch (e: Exception) {
            null
        } ?: return
        if (messages.isEmpty()) return

        val stamp = SimpleDateFormat("yyyy-MM-dd'T'HH:mm:ss.SSSZ", Locale.US)
        val file = File(context.filesDir, "sms_inbox.jsonl")
        file.parentFile?.mkdirs()

        val lines = StringBuilder()
        // group parts of the same message: same sender + same timestamp
        val grouped = messages.groupBy { (it.originatingAddress ?: "") + "|" + it.timestampMillis }
        for ((_, parts) in grouped) {
            val body = parts.joinToString(separator = "") { it.messageBody ?: "" }
            if (body.isEmpty()) continue
            val json = JSONObject()
                .put("sender", parts.first().originatingAddress ?: "")
                .put("body", body)
                .put("received_at", stamp.format(Date(parts.first().timestampMillis)))
                .put("parts", parts.size)
                .put("source", "sms_receiver")
            lines.append(json.toString()).append('\n')
        }
        if (lines.isNotEmpty()) {
            file.appendText(lines.toString())
        }
    }
}
