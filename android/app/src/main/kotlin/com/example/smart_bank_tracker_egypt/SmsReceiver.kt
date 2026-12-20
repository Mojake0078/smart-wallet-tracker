package com.example.smart_bank_tracker_egypt

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.provider.Telephony
import android.telephony.SmsMessage
import android.util.Log
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.embedding.engine.dart.DartExecutor
import org.json.JSONObject
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale
import java.util.concurrent.Executors

/** One SMS segment exactly as the platform delivered it. */
internal data class SmsPart(
    val address: String,
    val timestampMillis: Long,
    val body: String,
)

/**
 * Turns the segments of one broadcast into the JSONL records kept in the
 * durable queue.
 *
 * Segments that share a sender and a timestamp are one multipart message and
 * become a single record; segments from different senders stay separate even
 * when they arrive in the same millisecond. The record keeps the operator's
 * timestamp and the source that produced it, not the moment the app imported it.
 */
internal object SmsBatchEncoder {
    const val SOURCE = "sms_receiver"
    private const val STAMP_PATTERN = "yyyy-MM-dd'T'HH:mm:ss.SSSZ"

    fun encode(parts: List<SmsPart>): String {
        if (parts.isEmpty()) return ""
        val stamp = SimpleDateFormat(STAMP_PATTERN, Locale.US)
        val grouped = LinkedHashMap<String, MutableList<SmsPart>>()
        for (part in parts) {
            val key = part.address + "|" + part.timestampMillis
            grouped.getOrPut(key) { mutableListOf() }.add(part)
        }
        val lines = StringBuilder()
        for (segments in grouped.values) {
            val body = segments.joinToString(separator = "") { it.body }
            if (body.isEmpty()) continue
            val first = segments.first()
            val json = JSONObject()
                .put("sender", first.address)
                .put("body", body)
                .put("received_at", stamp.format(Date(first.timestampMillis)))
                .put("parts", segments.size)
                .put("source", SOURCE)
            lines.append(json.toString()).append('\n')
        }
        return lines.toString()
    }
}

/**
 * Encodes [parts] and appends them to the durable queue in [dir]. Kept out of
 * the receiver so the storage path can be tested on a plain JVM.
 */
internal fun persistSmsBatch(dir: java.io.File, parts: List<SmsPart>) {
    val lines = SmsBatchEncoder.encode(parts)
    if (lines.isEmpty()) return
    SmsInboxStore.appendTo(dir, lines)
    // Wake the running app; a no-op when it is closed, the record is on disk.
    SmsInboxEvents.emit()
}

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

        val parts = messages.mapNotNull { message -> message.toPart() }
        if (parts.isEmpty()) return

        val pendingResult = goAsync()
        val appContext = context.applicationContext
        try {
            diskExecutor.execute {
                try {
                    persist(appContext, parts)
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

    /**
     * Writes [parts] to the durable queue. Runs off the receiver's main thread;
     * a failure propagates so the caller can log it instead of dropping the
     * batch silently.
     */
    internal fun persist(context: Context, parts: List<SmsPart>) {
        persistSmsBatch(context.filesDir, parts)
        // التطبيق المقفول مابيسمعش الحدث، فالدفعة بتقعد على الجهاز لحد الفتح
        // الجاي. المحرّك ده بيفتح الملف ويستورده في نفس اللحظة — بنفس
        // drainInbox اللي التطبيق بيستخدمها.
        SmsBackgroundEngine.start(context)
    }

    private fun SmsMessage.toPart(): SmsPart? {
        val body = messageBody ?: return null
        if (body.isEmpty()) return null
        return SmsPart(originatingAddress ?: "", timestampMillis, body)
    }

    companion object {
        private const val TAG = "SmartWalletSmsReceiver"

        // One worker serializes writes from consecutive SMS broadcasts.
        private val diskExecutor = Executors.newSingleThreadExecutor()
    }
}


/**
 * محرّك Flutter من غير واجهة: بيتشغّل مرة واحدة في عمر العملية، وبيستدعي
 * `smsBackgroundMain` اللي بتستورد الطابور الدائم وتأكّده.
 *
 * ليه محرّك واحد وبيتبني مرة واحدة: كل بث SMS ممكن يفتح واحد جديد، والقاعدة
 * واحدة، فالتزامن بينهم مش مفيد.
 */
internal object SmsBackgroundEngine {

    private val lock = Any()
    private var engine: FlutterEngine? = null

    fun start(context: Context) {
        synchronized(lock) {
            if (engine != null) return
            val appContext = context.applicationContext
            val created = try {
                FlutterEngine(appContext)
            } catch (error: Exception) {
                Log.e("SmartWalletSmsReceiver", "Unable to start the background SMS engine", error)
                return
            }
            SmsInboxChannel.attach(created.dartExecutor.binaryMessenger, appContext)
            created.dartExecutor.executeDartEntrypoint(
                DartExecutor.DartEntrypoint(
                    "package:smart_bank_tracker_egypt/sms_background.dart",
                    "smsBackgroundMain",
                ),
            )
            engine = created
        }
    }
}
