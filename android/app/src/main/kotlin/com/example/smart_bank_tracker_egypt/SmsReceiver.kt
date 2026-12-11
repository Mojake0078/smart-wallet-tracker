package com.example.smart_bank_tracker_egypt

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.provider.Telephony
import android.util.Log
import org.json.JSONObject
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale
import java.util.concurrent.Executors

/**
 * Receives SMS_RECEIVED and appends one JSON line per message to
 * files/sms_inbox.jsonl in the app's private storage.
 *
 * This receiver can persist messages while the app process is not running,
 * provided Android is still allowed to deliver broadcasts to the app.
 * Android suppresses these broadcasts after a force-stop until the user
 * launches the app again. Such messages remain in the system SMS inbox and
 * can be imported later through the app's explicit READ_SMS inbox-sync action;
 * they are not captured by this receiver.
 *
 * Disk I/O is performed off the receiver's main thread. A single-thread
 * executor preserves the order of received broadcasts while goAsync keeps
 * the process alive until each durable append has completed.
 */
class SmsReceiver : BroadcastReceiver() {

    override fun onReceive(context: Context, intent: Intent) {
        if (intent.action != Telephony.Sms.Intents.SMS_RECEIVED_ACTION) return

        val messages = try {
            Telephony.Sms.Intents.getMessagesFromIntent(intent)
        } catch (error: Exception) {
            Log.e(TAG, "Unable to decode incoming SMS broadcast", error)
            return
        } ?: return
        if (messages.isEmpty()) return

        val lines = try {
            encodeMessages(messages)
        } catch (error: Exception) {
            Log.e(TAG, "Unable to encode incoming SMS broadcast", error)
            return
        }
        if (lines.isEmpty()) return

        val pendingResult = goAsync()
        val appContext = context.applicationContext
        try {
            diskExecutor.execute {
                try {
                    SmsInboxStore.append(appContext, lines)
                } catch (error: Exception) {
                    Log.e(TAG, "Unable to persist incoming SMS batch", error)
                } finally {
                    pendingResult.finish()
                }
            }
        } catch (error: Exception) {
            // If scheduling fails, finish the broadcast rather than leaking
            // a pending result. The system SMS inbox remains the recovery path.
            pendingResult.finish()
            Log.e(TAG, "Unable to schedule SMS persistence", error)
        }
    }

    private fun encodeMessages(messages: Array<android.telephony.SmsMessage>): String {
        val stamp = SimpleDateFormat("yyyy-MM-dd'T'HH:mm:ss.SSSZ", Locale.US)
        val lines = StringBuilder()

        // Group multipart segments by sender and timestamp before persisting.
        val grouped = messages.groupBy {
            (it.originatingAddress ?: "") + "|" + it.timestampMillis
        }
        for ((_, parts) in grouped) {
            val body = parts.joinToString(separator = "") { it.messageBody ?: "" }
            if (body.isEmpty()) continue
            val json = JSONObject()
                .put("sender", parts.first().originatingAddress ?: "")
                .put("body", body)
                .put("received_at", stamp.format(Date(parts.first().timestampMillis)))
                .put("parts", parts.size)
                .put("source", "sms_receiver")
            lines.append(json.toString()).append('\\n')
        }
        return lines.toString()
    }

    companion object {
        private const val TAG = "SmartWalletSmsReceiver"

        // One worker serializes writes from consecutive SMS broadcasts.
        private val diskExecutor = Executors.newSingleThreadExecutor()
    }
}
