package com.example.smart_bank_tracker_egypt

import java.io.File

import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "smart_wallet/sms_inbox")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "inboxPath" -> result.success(File(filesDir, "sms_inbox.jsonl").absolutePath)
                    "takeInbox" -> result.success(SmsInboxStore.take(this))
                    "ackInbox" -> result.success(SmsInboxStore.acknowledge(this))
                    else -> result.notImplemented()
                }
            }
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
}
