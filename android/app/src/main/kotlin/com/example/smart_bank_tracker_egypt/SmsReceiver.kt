package com.example.smart_bank_tracker_egypt

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.provider.Telephony
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.embedding.engine.dart.DartExecutor
import io.flutter.plugin.common.MethodChannel
import java.util.concurrent.ConcurrentLinkedQueue

/**
 * Catches bank SMS while the app is not running.
 *
 * Parsing, de-duplication and the database write all stay in Dart: this
 * receiver only queues the text and starts a headless Flutter engine with
 * smsBackgroundMain, which pulls the queue over [CHANNEL] and calls the same
 * DatabaseService.processIncomingSms the UI uses. No second parser, no second
 * copy of the rules.
 */
class SmsReceiver : BroadcastReceiver() {

    override fun onReceive(context: Context, intent: Intent) {
        if (intent.action != Telephony.Sms.Intents.SMS_RECEIVED_ACTION) return
        val parts = Telephony.Sms.Intents.getMessagesFromIntent(intent) ?: return
        if (parts.isEmpty()) return

        // A long SMS arrives as several parts: join them per sender.
        val joined = LinkedHashMap<String, StringBuilder>()
        for (part in parts) {
            val sender = part.originatingAddress ?: continue
            val body = part.messageBody ?: continue
            joined.getOrPut(sender) { StringBuilder() }.append(body)
        }
        if (joined.isEmpty()) return

        for ((sender, body) in joined) {
            pending.add(sender to body.toString())
        }
        startEngine(context.applicationContext)
    }

    private fun startEngine(appContext: Context) {
        synchronized(LOCK) {
            if (engine != null) return
            val newEngine = FlutterEngine(appContext)
            newEngine.dartExecutor.executeDartEntrypoint(
                DartExecutor.DartEntrypoint(
                    "package:smart_bank_tracker_egypt/sms_background.dart",
                    "smsBackgroundMain"
                )
            )
            MethodChannel(newEngine.dartExecutor.binaryMessenger, CHANNEL)
                .setMethodCallHandler { call, result ->
                    when (call.method) {
                        "takePending" -> {
                            val batch = ArrayList<HashMap<String, String>>()
                            while (true) {
                                val item = pending.poll() ?: break
                                batch.add(
                                    hashMapOf(
                                        "sender" to item.first,
                                        "body" to item.second
                                    )
                                )
                            }
                            result.success(batch)
                        }
                        "finished" -> {
                            result.success(null)
                            synchronized(LOCK) {
                                engine?.destroy()
                                engine = null
                            }
                        }
                        else -> result.notImplemented()
                    }
                }
            engine = newEngine
        }
    }

    companion object {
        private const val CHANNEL = "smart_wallet/sms_background"
        private val LOCK = Any()
        private var engine: FlutterEngine? = null
        private val pending = ConcurrentLinkedQueue<Pair<String, String>>()
    }
}
