package com.example.smart_bank_tracker_egypt

import io.flutter.plugin.common.EventChannel

/**
 * Carries "a message was queued" from the receiver to the running Flutter app.
 *
 * The receiver runs whether or not the app has an engine, so [emit] is a no-op
 * when nothing is listening: the record is already on disk and the next drain
 * picks it up. When the app is in the foreground the event lets the dashboard
 * import and refresh without waiting for a restart.
 */
object SmsInboxEvents {
    private var sink: EventChannel.EventSink? = null

    @Synchronized
    fun attach(events: EventChannel.EventSink?) {
        sink = events
    }

    @Synchronized
    fun emit() {
        val current = sink ?: return
        try {
            current.success(null)
        } catch (error: Exception) {
            // The engine can go away between the check and the call; the queue
            // is still on disk, so losing the notification loses nothing.
            sink = null
        }
    }
}
