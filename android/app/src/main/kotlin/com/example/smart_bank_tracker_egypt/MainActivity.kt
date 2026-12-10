package com.example.smart_bank_tracker_egypt

import android.app.Activity
import android.content.Intent
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

class MainActivity : FlutterActivity() {

    private var statementResult: MethodChannel.Result? = null
    private var statementFile: File? = null
    private val statementRequest = 7118

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "smart_wallet/sms_inbox")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "inboxPath" -> result.success(File(filesDir, "sms_inbox.jsonl").absolutePath)
                    "clearInbox" -> {
                        val f = File(filesDir, "sms_inbox.jsonl")
                        result.success(if (f.exists()) f.delete() else true)
                    }
                    else -> result.notImplemented()
                }
            }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "smart_wallet/statements")
            .setMethodCallHandler { call, result ->
                if (call.method == "cachePath") {
                    result.success(cacheDir.absolutePath)
                    return@setMethodCallHandler
                }
                if (call.method != "save") {
                    result.notImplemented()
                    return@setMethodCallHandler
                }
                if (statementResult != null) {
                    result.error("PENDING", "A save is already open", null)
                    return@setMethodCallHandler
                }
                val source = call.argument<String>("path")?.let { File(it).canonicalFile }
                if (source == null || !source.path.startsWith(cacheDir.canonicalPath + File.separator) || !source.isFile) {
                    result.error("SOURCE", "Missing statement in app cache", null)
                    return@setMethodCallHandler
                }
                statementResult = result
                statementFile = source
                try {
                    startActivityForResult(Intent(Intent.ACTION_CREATE_DOCUMENT).apply {
                        addCategory(Intent.CATEGORY_OPENABLE)
                        type = call.argument<String>("mime") ?: "application/octet-stream"
                        putExtra(Intent.EXTRA_TITLE, call.argument<String>("name"))
                    }, statementRequest)
                } catch (error: Exception) {
                    statementResult = null
                    statementFile = null
                    result.error("PICKER", "Could not open the document picker", null)
                }
            }
    }

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode != statementRequest) return
        val result = statementResult ?: return
        val source = statementFile
        statementResult = null
        statementFile = null
        val uri = data?.data
        if (resultCode != Activity.RESULT_OK || uri == null || source == null) {
            result.success(false)
            return
        }
        Thread {
            try {
                val out = contentResolver.openOutputStream(uri, "w")
                    ?: throw IllegalStateException("No output stream")
                out.use { dst -> source.inputStream().use { src -> src.copyTo(dst) } }
                runOnUiThread { result.success(true) }
            } catch (error: Exception) {
                runOnUiThread { result.error("WRITE", "Could not write the statement", null) }
            }
        }.start()
    }
}
