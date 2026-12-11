package com.example.smart_bank_tracker_egypt

import android.content.Context
import java.io.File
import java.io.FileOutputStream
import java.io.IOException
import java.nio.charset.StandardCharsets

/**
 * File primitives used by [InboxStore].
 *
 * They are a seam for the failure paths the queue has to survive: a write, a
 * rename or a delete failing because the volume is full, unmounted or
 * read-only. Production uses [SystemInboxFileOps]; tests inject failures.
 */
internal interface InboxFileOps {
    /** Writes [payload] to [temp] after copying the current queue in [existing]. */
    fun writeTemp(temp: File, existing: File?, payload: ByteArray)

    fun rename(from: File, to: File)

    fun delete(file: File): Boolean
}

internal object SystemInboxFileOps : InboxFileOps {
    override fun writeTemp(temp: File, existing: File?, payload: ByteArray) {
        FileOutputStream(temp, false).use { output ->
            if (existing != null && existing.exists()) {
                existing.inputStream().use { input -> input.copyTo(output) }
            }
            output.write(payload)
            // fsync before the rename, so a power loss cannot leave the new
            // name pointing at an empty or half-written queue.
            output.fd.sync()
        }
    }

    override fun rename(from: File, to: File) {
        // File.renameTo is rename(2) on Android. Both paths live in filesDir,
        // so the replacement is atomic and a reader sees either the old queue
        // or the new one in full, never a half-written record.
        if (!from.renameTo(to)) {
            throw IOException("rename failed: ${from.name} -> ${to.name}")
        }
    }

    override fun delete(file: File): Boolean = file.delete()
}

/**
 * The durable SMS queue in app-private storage.
 *
 * [SOURCE] receives records from the receiver. [take] moves it to [PENDING],
 * which is what the Dart side is importing, so a process death between the
 * handoff and the acknowledgement cannot lose the batch. New records keep
 * arriving in [SOURCE] while a batch sits in [PENDING].
 */
internal class InboxStore(
    private val dir: File,
    private val ops: InboxFileOps = SystemInboxFileOps,
) {
    private val source = File(dir, SOURCE)
    private val pending = File(dir, PENDING)
    private val staging = File(dir, STAGING)

    /**
     * Appends [lines] by building the next queue beside the destination and
     * renaming it into place. A torn final JSONL record is therefore never
     * visible, and a failed write leaves the previous queue untouched.
     */
    fun append(lines: String) {
        if (lines.isEmpty()) return
        dir.mkdirs()
        val payload = lines.toByteArray(StandardCharsets.UTF_8)
        try {
            ops.writeTemp(staging, source.takeIf { it.exists() }, payload)
        } catch (error: Exception) {
            discardStaging()
            throw IllegalStateException("Unable to write SMS inbox staging file", error)
        }
        try {
            ops.rename(staging, source)
        } catch (error: Exception) {
            discardStaging()
            throw IllegalStateException("Unable to atomically replace SMS inbox", error)
        }
        if (!source.exists()) {
            discardStaging()
            throw IllegalStateException("Unable to atomically replace SMS inbox")
        }
    }

    /** Hands the queue to [PENDING] and returns it, or returns the batch still in [PENDING]. */
    fun take(): String {
        if (!pending.exists() && source.exists()) {
            try {
                ops.rename(source, pending)
            } catch (error: Exception) {
                throw IllegalStateException("Unable to move SMS inbox into processing queue", error)
            }
            if (!pending.exists()) {
                throw IllegalStateException("Unable to move SMS inbox into processing queue")
            }
        }
        return if (pending.exists()) pending.readText() else ""
    }

    /** Deletes the processed batch. False means it is still on disk for a retry. */
    fun acknowledge(): Boolean {
        if (!pending.exists()) return true
        return try {
            ops.delete(pending)
        } catch (error: Exception) {
            false
        }
    }

    private fun discardStaging() {
        try {
            ops.delete(staging)
        } catch (error: Exception) {
            // Best effort: the next append overwrites a leftover staging file.
        }
    }

    internal companion object {
        const val SOURCE = "sms_inbox.jsonl"
        const val PENDING = "sms_inbox.processing.jsonl"
        const val STAGING = "sms_inbox.jsonl.tmp"
    }
}

/**
 * Serializes SMS queue append/drain/ack operations in the app process.
 * The manifest does not assign either component to a separate android:process,
 * so one monitor covers every writer and reader of the queue.
 *
 * The Context methods delegate to the directory methods below, so the same
 * lock and the same file behaviour are exercised by plain JVM tests.
 */
object SmsInboxStore {
    private val lock = Any()

    fun append(context: Context, lines: String) = appendTo(context.filesDir, lines)

    fun take(context: Context): String = takeFrom(context.filesDir)

    fun acknowledge(context: Context): Boolean = acknowledgeIn(context.filesDir)

    internal fun appendTo(dir: File, lines: String) {
        synchronized(lock) { InboxStore(dir).append(lines) }
    }

    internal fun takeFrom(dir: File): String = synchronized(lock) {
        InboxStore(dir).take()
    }

    internal fun acknowledgeIn(dir: File): Boolean = synchronized(lock) {
        InboxStore(dir).acknowledge()
    }
}
