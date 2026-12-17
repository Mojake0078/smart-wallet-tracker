package com.example.smart_bank_tracker_egypt

import android.content.Context
import org.json.JSONArray
import org.json.JSONObject
import java.io.File

/**
 * ملفات سطح الشاشة الرئيسية.
 *
 * نفس المجلد اللي التطبيق (Dart) بيكتب فيه: `<app>/files/ora_surface/`.
 * الودجت بيقرا منه، ومابيحسبش أي رقم بنفسه — الأرقام بتوصله جاهزة منسّقة.
 */
object OraSurfaceFiles {
    const val DIR = "ora_surface"
    const val SNAPSHOT = "snapshot.json"
    const val SETTINGS = "settings.json"
    const val PENDING = "quick_saves.jsonl"

    fun dir(context: Context): File = File(context.filesDir, DIR).apply { mkdirs() }

    fun snapshotFile(context: Context): File = File(dir(context), SNAPSHOT)

    fun settingsFile(context: Context): File = File(dir(context), SETTINGS)

    fun pendingFile(context: Context): File = File(dir(context), PENDING)

    /** الأرقام اللي التطبيق نشرها، أو null لو لسه مفيش ولا مرة. */
    fun readSnapshot(context: Context): Snapshot? = try {
        val file = snapshotFile(context)
        if (!file.exists()) null else Snapshot.from(JSONObject(file.readText()))
    } catch (_: Exception) {
        null
    }

    /**
     * إعداد التأكيد قبل الحفظ السريع. الافتراضي مفعّل، وملف مش مفهوم بيرجع
     * مفعّل كمان: الأسوأ إننا نسأل سؤال زيادة مش إننا نسجّل من غير سؤال.
     */
    fun confirmBeforeSave(context: Context): Boolean = try {
        val file = settingsFile(context)
        if (!file.exists()) {
            true
        } else {
            JSONObject(file.readText()).optBoolean("confirm_before_save", true)
        }
    } catch (_: Exception) {
        true
    }

    /** عدد الإدخالات اللي لسه ما اتسجلتش في التطبيق. */
    fun pendingCount(context: Context): Int = try {
        val file = pendingFile(context)
        if (!file.exists()) 0 else file.readLines().count { it.isNotBlank() }
    } catch (_: Exception) {
        0
    }

    /**
     * بيضيف إدخال للطابور بسطر واحد. الكتابة بـappend عشان إدخالين في نفس
     * اللحظة ما يدوسوش على بعض.
     */
    fun appendPending(context: Context, entry: JSONObject): Boolean = try {
        synchronized(this) {
            pendingFile(context).appendText(entry.toString() + "\n")
        }
        true
    } catch (_: Exception) {
        false
    }

    /** اللي الودجت بيعرضه، مقروء من ملف التطبيق زي ما هو. */
    data class Snapshot(
        val hasNumbers: Boolean,
        val month: String,
        val expense: String,
        val income: String,
        val net: String,
        val updated: String,
        val reason: String?,
        val accounts: List<Account>,
    ) {
        data class Account(val id: Int, val label: String)

        companion object {
            fun from(json: JSONObject): Snapshot {
                val accounts = ArrayList<Account>()
                val array: JSONArray? = json.optJSONArray("accounts")
                if (array != null) {
                    for (i in 0 until array.length()) {
                        val item = array.optJSONObject(i) ?: continue
                        val id = item.optInt("id", -1)
                        val label = item.optString("label", "")
                        if (id > 0 && label.isNotEmpty()) {
                            accounts.add(Account(id, label))
                        }
                    }
                }
                val reason = json.optString("reason", "")
                return Snapshot(
                    hasNumbers = json.optBoolean("has_numbers", false),
                    month = json.optString("month", ""),
                    expense = json.optString("expense", ""),
                    income = json.optString("income", ""),
                    net = json.optString("net", ""),
                    updated = json.optString("updated", ""),
                    reason = reason.ifEmpty { null },
                    accounts = accounts,
                )
            }
        }
    }
}
