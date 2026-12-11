package com.example.smart_bank_tracker_egypt

import android.system.Os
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
            // Os.rename maps to the platform rename syscall. Because both paths
            // are in filesDir, replacement is atomic on the same filesystem.
            Os.rename(temp.absolutePath, file.absolutePath)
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
                Os.rename(source.absolutePath, pending.absolutePath)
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
