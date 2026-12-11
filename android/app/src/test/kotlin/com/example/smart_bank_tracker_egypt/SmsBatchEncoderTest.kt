package com.example.smart_bank_tracker_egypt

import org.json.JSONObject
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner

/**
 * Item 32/33/42 of REPAIR_CHECKLIST: multipart assembly, the original
 * timestamp and source, and messages from different senders in the same
 * millisecond. Runs under Robolectric because the encoder uses org.json, whose
 * android.jar stub throws in a plain unit test.
 */
@RunWith(RobolectricTestRunner::class)
class SmsBatchEncoderTest {

    private fun records(parts: List<SmsPart>): List<JSONObject> =
        SmsBatchEncoder.encode(parts)
            .lineSequence()
            .filter { it.isNotBlank() }
            .map { JSONObject(it) }
            .toList()

    @Test
    fun mergesTheSegmentsOfOneMultipartMessage() {
        val out = records(
            listOf(
                SmsPart("CIB", 1_765_000_000_000L, "تم خصم 250.00 ج.م "),
                SmsPart("CIB", 1_765_000_000_000L, "من حسابك 6520"),
            )
        )

        assertEquals(1, out.size)
        assertEquals("تم خصم 250.00 ج.م من حسابك 6520", out[0].getString("body"))
        assertEquals(2, out[0].getInt("parts"))
    }

    @Test
    fun keepsTwoSendersThatArriveInTheSameMillisecondApart() {
        val stamp = 1_765_000_000_123L
        val out = records(
            listOf(
                SmsPart("CIB", stamp, "خصم 250"),
                SmsPart("NBE", stamp, "إيداع 1000"),
            )
        )

        assertEquals(2, out.size)
        assertEquals("CIB", out[0].getString("sender"))
        assertEquals("NBE", out[1].getString("sender"))
        assertEquals("خصم 250", out[0].getString("body"))
        assertEquals("إيداع 1000", out[1].getString("body"))
    }

    @Test
    fun groupsEachSenderSegmentsSeparatelyWhenBothAreMultipart() {
        val stamp = 1_765_000_000_123L
        val out = records(
            listOf(
                SmsPart("CIB", stamp, "أ1 "),
                SmsPart("NBE", stamp, "ب1 "),
                SmsPart("CIB", stamp, "أ2"),
                SmsPart("NBE", stamp, "ب2"),
            )
        )

        assertEquals(2, out.size)
        assertEquals("أ1 أ2", out[0].getString("body"))
        assertEquals("ب1 ب2", out[1].getString("body"))
    }

    @Test
    fun keepsTheOperatorTimestampAndTheSource() {
        val out = records(listOf(SmsPart("VodafoneCash", 1_765_000_000_000L, "تم استلام 1,499.00 ج.م")))

        assertEquals(1, out.size)
        val receivedAt = out[0].getString("received_at")
        assertTrue("received_at must carry a date: $receivedAt", receivedAt.startsWith("2025-"))
        assertEquals(SmsBatchEncoder.SOURCE, out[0].getString("source"))
        assertEquals("sms_receiver", out[0].getString("source"))
    }

    @Test
    fun aSingleSegmentMessageIsMarkedAsOnePart() {
        val out = records(listOf(SmsPart("CIB", 1L, "رسالة واحدة")))

        assertEquals(1, out.size)
        assertEquals(1, out[0].getInt("parts"))
    }

    @Test
    fun dropsEmptySegmentsAndAnEmptyBatch() {
        assertEquals("", SmsBatchEncoder.encode(emptyList()))
        assertEquals("", SmsBatchEncoder.encode(listOf(SmsPart("CIB", 1L, ""))))
        val out = records(listOf(SmsPart("CIB", 1L, ""), SmsPart("CIB", 2L, "ok")))
        assertEquals(1, out.size)
        assertEquals("ok", out[0].getString("body"))
    }

    @Test
    fun everyRecordIsOneCompleteJsonLine() {
        val encoded = SmsBatchEncoder.encode(
            listOf(
                SmsPart("CIB", 1L, "أ"),
                SmsPart("NBE", 2L, "ب"),
            )
        )

        assertTrue("each record must end with a newline", encoded.endsWith("\n"))
        assertEquals(2, encoded.count { it == '\n' })
    }
}
