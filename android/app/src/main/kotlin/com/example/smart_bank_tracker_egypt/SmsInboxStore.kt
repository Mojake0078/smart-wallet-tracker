package com.example.smart_bank_tracker_egypt

import android.content.Context
import java.io.File
import java.io.FileOutputStream
import java.nio.charset.StandardCharsets

/**
 * Serializes SMS queue append/drain/ack operations in the app process.
 * The manifest does not assign either component to a separate android:process.
 */
object SmsInboxStore {
    private const val SOURCE = "sms_inbox.jsonl"
    private const val PENDING = "sms_inbox.processing.jsonl"

    @Synchronized
    fun append(context: Context, lines: String) {
        if (lines.isEmpty()) return
        val file = File(context.filesDir, SOURCE)
        file.parentFile?.mkdirs()
        FileOutputStream(file, true).use { output ->
            output.write(lines.toByteArray(StandardCharsets.UTF_8))
            // Flush the queue record to storage before the receiver returns.
            output.fd.sync()
        }
    }

    @Synchronized
    fun take(context: Context): String {
        val source = File(context.filesDir, SOURCE)
        val pending = File(context.filesDir, PENDING)
        if (!pending.exists() && source.exists()) {
            if (!source.renameTo(pending)) {
                throw IllegalStateException("Unable to move SMS inbox into processing queue")
            }
        }
        return if (pending.exists()) pending.readText() else ""
    }

    @Synchronized
    fun acknowledge(context: Context): Boolean {
        val pending = File(context.filesDir, PENDING)
        return !pending.exists() || pending.delete()
    }
}
