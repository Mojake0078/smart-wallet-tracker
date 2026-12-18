package com.example.smart_bank_tracker_egypt

import org.junit.Assert.assertEquals
import org.junit.Test

/**
 * قرار مكان النسخة: MediaStore من أندرويد ١٠، ومجلد التنزيلات العام قبله.
 * الاختبار على القرار بس (مفيش جهاز) — الكتابة نفسها بتتحقق على جهاز.
 */
class BackupStorageTest {
    @Test
    fun `older versions write to the public downloads folder`() {
        assertEquals(BackupStorage.MODE_LEGACY, BackupStorage.modeFor(21))
        assertEquals(BackupStorage.MODE_LEGACY, BackupStorage.modeFor(28))
    }

    @Test
    fun `android ten and up write through MediaStore`() {
        assertEquals(BackupStorage.MODE_MEDIASTORE, BackupStorage.modeFor(29))
        assertEquals(BackupStorage.MODE_MEDIASTORE, BackupStorage.modeFor(33))
    }

    @Test
    fun `portable archive keeps its zip MIME type in Downloads`() {
        assertEquals("application/zip", BackupStorage.mimeTypeFor("wallet.zip"))
        assertEquals("application/json", BackupStorage.mimeTypeFor("wallet.json"))
    }

    @Test
    fun `the folder is visible under Downloads`() {
        // النص ده هو اللي بيتكتب على الجهاز فعلاً، ومصدره التطبيق نفسه
        // (BackupStorage.DOWNLOADS_DIR) مش `Environment.DIRECTORY_DOWNLOADS`:
        // القيمة التانية بتيجي من android.jar الوهمي في اختبار الـJVM، فكانت
        // الاختبار بيقارن التطبيق بحاجة مش من التطبيق.
        assertEquals("Download/SmartWallet", BackupStorage.relativeFolder())
        assertEquals("Download", BackupStorage.DOWNLOADS_DIR)
    }
}
