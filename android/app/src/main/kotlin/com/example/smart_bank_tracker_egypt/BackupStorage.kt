package com.example.smart_bank_tracker_egypt

import android.content.ContentValues
import android.content.Context
import android.os.Build
import android.os.Environment
import android.provider.MediaStore
import java.io.File

/**
 * بيكتب ملف النسخة الاحتياطية في مكان بره مساحة التطبيق: مجلد «التنزيلات /
 * SmartWallet». المكان ده بيفضل بعد إلغاء تثبيت التطبيق، والمستخدم بيلاقيه من
 * أي مدير ملفات.
 *
 * الطريقة بتختلف حسب إصدار أندرويد:
 *  - من أندرويد ١٠ (API 29): MediaStore.Downloads — من غير أي صلاحية، والملف
 *    بيظهر في «التنزيلات» زي أي تنزيل عادي.
 *  - أقل من كده: مجلد التنزيلات العام بصلاحية الكتابة (WRITE_EXTERNAL_STORAGE
 *    اللي في المانيفست بحد أقصى ٢٨).
 *
 * المنطق مفصول في object عشان اختبار JVM يشوف القرار من غير جهاز.
 */
object BackupStorage {
    /**
     * اسم مجلد «التنزيلات» العلوي زي ما أندرويد بيسميه.
     *
     * مكتوب هنا بدل `Environment.DIRECTORY_DOWNLOADS` عن قصد: اختبار الوحدة
     * على الـJVM بيقرا القيمة من android.jar الوهمي اللي بيحطّه AGP، مش من
     * جهاز، فكانت بترجع null وبتخلي الاختبار بيختبر الـstub مش التطبيق. القيمة
     * دي هي نفسها اللي أندرويد بيستخدمها، والمسار اللي بيتكتب على الجهاز
     * زي ما هو: Download/SmartWallet.
     */
    const val DOWNLOADS_DIR = "Download"

    const val FOLDER = "SmartWallet"
    const val MODE_MEDIASTORE = "mediastore"
    const val MODE_LEGACY = "legacy"

    fun modeFor(sdkInt: Int): String =
        if (sdkInt >= Build.VERSION_CODES.Q) MODE_MEDIASTORE else MODE_LEGACY

    /** المسار النسبي اللي بيتخزن في MediaStore، واللي بيتعرض للمستخدم. */
    fun relativeFolder(): String = "$DOWNLOADS_DIR/$FOLDER"

    /** بيرجّع المسار اللي بيتعرض للمستخدم، أو null لو فشل. */
    fun write(context: Context, fileName: String, bytes: ByteArray): String? =
        if (modeFor(Build.VERSION.SDK_INT) == MODE_MEDIASTORE) {
            writeViaMediaStore(context, fileName, bytes)
        } else {
            writeToPublicDownloads(fileName, bytes)
        }

    fun mimeTypeFor(fileName: String): String =
        if (fileName.endsWith(".zip", ignoreCase = true)) "application/zip" else "application/json"

    private fun writeViaMediaStore(
        context: Context,
        fileName: String,
        bytes: ByteArray,
    ): String? {
        val resolver = context.contentResolver
        val values = ContentValues().apply {
            put(MediaStore.Downloads.DISPLAY_NAME, fileName)
            put(MediaStore.Downloads.MIME_TYPE, mimeTypeFor(fileName))
            put(MediaStore.Downloads.RELATIVE_PATH, relativeFolder())
            put(MediaStore.Downloads.IS_PENDING, 1)
        }
        val uri = resolver.insert(MediaStore.Downloads.EXTERNAL_CONTENT_URI, values)
            ?: return null
        return try {
            resolver.openOutputStream(uri)?.use { it.write(bytes); it.flush() }
                ?: return null
            values.clear()
            values.put(MediaStore.Downloads.IS_PENDING, 0)
            resolver.update(uri, values, null, null)
            "${relativeFolder()}/$fileName"
        } catch (error: Exception) {
            resolver.delete(uri, null, null)
            null
        }
    }

    private fun writeToPublicDownloads(fileName: String, bytes: ByteArray): String? =
        try {
            val dir = File(
                Environment.getExternalStoragePublicDirectory(Environment.DIRECTORY_DOWNLOADS),
                FOLDER,
            )
            if (!dir.exists() && !dir.mkdirs()) return null
            val file = File(dir, fileName)
            file.writeBytes(bytes)
            "${relativeFolder()}/$fileName"
        } catch (error: Exception) {
            null
        }
}
