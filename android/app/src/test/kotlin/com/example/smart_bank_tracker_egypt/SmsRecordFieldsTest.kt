package com.example.smart_bank_tracker_egypt

import org.json.JSONObject
import org.junit.After
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Before
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import java.io.File
import java.nio.file.Files
import java.text.SimpleDateFormat
import java.util.Locale

/**
 * Items 32/33 of REPAIR_CHECKLIST: a multipart message becomes one record, and
 * the record keeps the operator's timestamp — not the moment the app imported
 * it. The queue tests next door assert sender, body and source; these assert
 * the two fields that were never read back: `received_at` and `parts`.
 */
@RunWith(RobolectricTestRunner::class)
class SmsRecordFieldsTest {
    private lateinit var dir: File

    @Before
    fun setUp() {
        dir = Files.createTempDirectory("sms-record-fields").toFile()
    }

    @After
    fun tearDown() {
        dir.deleteRecursively()
    }

    private fun records(): List<JSONObject> {
        val file = File(dir, InboxStore.SOURCE)
        if (!file.exists()) return emptyList()
        return file.readLines().filter { it.isNotBlank() }.map { JSONObject(it) }
    }

    @Test
    fun theRecordKeepsTheOperatorsTimestampNotTheImportMoment() {
        // 2025-12-05T00:26:40Z تقريبًا: وقت قديم عن وقت تشغيل الاختبار، فلو
        // الحقل اتكتب بوقت الاستيراد الرقم هيختلف.
        val sentAt = 1_765_000_000_000L
        persistSmsBatch(dir, listOf(SmsPart("CIB", sentAt, "خصم 250.00 ج.م")))

        val out = records()
        assertEquals(1, out.size)
        val stamp = SimpleDateFormat("yyyy-MM-dd'T'HH:mm:ss.SSSZ", Locale.US)
        val kept = stamp.parse(out[0].getString("received_at"))
        assertEquals(sentAt, kept.time)
    }

    @Test
    fun aMultipartMessageIsOneRecordWithItsPartCount() {
        val sentAt = 1_765_000_000_000L
        persistSmsBatch(
            dir,
            listOf(
                SmsPart("CIB", sentAt, "تم خصم 250.00 "),
                SmsPart("CIB", sentAt, "ج.م من حسابك "),
                SmsPart("CIB", sentAt, "المنتهي 6520"),
            )
        )

        val out = records()
        assertEquals(1, out.size)
        assertEquals("تم خصم 250.00 ج.م من حسابك المنتهي 6520", out[0].getString("body"))
        assertEquals(3, out[0].getInt("parts"))
    }

    @Test
    fun twoMessagesFromOneSenderAtDifferentTimesAreTwoRecords() {
        persistSmsBatch(
            dir,
            listOf(
                SmsPart("CIB", 1_765_000_000_000L, "الأولى"),
                SmsPart("CIB", 1_765_000_060_000L, "الثانية"),
            )
        )

        val out = records()
        assertEquals(2, out.size)
        assertEquals(listOf("الأولى", "الثانية"), out.map { it.getString("body") })
        assertTrue(out.all { it.getInt("parts") == 1 })
    }
}
