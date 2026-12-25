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
        // Replace the queue atomically instead of appending directly. A process
        // death during a direct append could leave a torn final JSONL record.
        // Build the complete next file beside the destination, fsync it, then
        // rename it over the old queue so readers see either version, never a
        // partially appended record.
        val temp = File(context.filesDir, "$SOURCE.tmp")
        FileOutputStream(temp, false).use { output ->
            if (file.exists()) file.inputStream().use { input -> input.copyTo(output) }
            output.write(lines.toByteArray(StandardCharsets.UTF_8))
            output.fd.sync()
        }
        try {
            // File.renameTo is rename(2) on Android. Both paths live in
            // filesDir, so the replacement is atomic and a reader sees either
            // the old queue or the new one in full, never a half-written
            // record. (main uses the same call: android.system.Os.rename is a
            // silent no-op under Robolectric, so the JVM tests could not see
            // the queue at all.)
            if (!temp.renameTo(file)) {
                throw IllegalStateException(
                    "rename failed: ${temp.name} -> ${file.name}"
                )
            }
        } catch (error: Exception) {
            temp.delete()
            throw IllegalStateException("Unable to atomically replace SMS inbox", error)
        }
    }

    @Synchronized
    fun take(context: Context): String {
        val source = File(context.filesDir, SOURCE)
        val pending = File(context.filesDir, PENDING)
        if (!pending.exists() && source.exists()) {
            try {
                // Keep the queue-to-processing handoff on the same atomic
                // rename primitive used by append; both files share filesDir.
                if (!source.renameTo(pending)) {
                    throw IllegalStateException(
                        "rename failed: ${source.name} -> ${pending.name}"
                    )
                }
            } catch (error: Exception) {
                throw IllegalStateException("Unable to move SMS inbox into processing queue", error)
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
