package com.example.smart_bank_tracker_egypt

import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

class MainActivity : FlutterActivity() {

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "smart_wallet/sms_inbox")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "inboxPath" -> result.success(File(filesDir, "sms_inbox.jsonl").absolutePath)
                    "takeInbox" -> {
                        val source = File(filesDir, "sms_inbox.jsonl")
                        val pending = File(filesDir, "sms_inbox.processing.jsonl")
                        if (!pending.exists() && source.exists()) {
                            source.renameTo(pending)
                        }
                        result.success(if (pending.exists()) pending.readText() else "")
                    }
                    "ackInbox" -> {
                        val pending = File(filesDir, "sms_inbox.processing.jsonl")
                        result.success(if (pending.exists()) pending.delete() else true)
                    }
                    else -> result.notImplemented()
                }
            }
    }
}
