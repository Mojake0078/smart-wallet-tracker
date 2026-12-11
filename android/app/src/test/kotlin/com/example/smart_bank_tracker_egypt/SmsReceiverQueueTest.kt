package com.example.smart_bank_tracker_egypt

import org.json.JSONObject
import org.junit.After
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Before
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import java.io.File
import java.nio.file.Files

/**
 * Item 31/42 of REPAIR_CHECKLIST: what the receiver writes to the durable queue
 * while the app is closed. Uses a temporary directory, and Robolectric for the
 * real org.json implementation.
 */
@RunWith(RobolectricTestRunner::class)
class SmsReceiverQueueTest {
    private lateinit var dir: File

    @Before
    fun setUp() {
        dir = Files.createTempDirectory("sms-receiver").toFile()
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
    fun anIncomingMessageIsPersistedAsOneJsonLine() {
        persistSmsBatch(
            dir,
            listOf(SmsPart("CIB", 1_765_000_000_000L, "تم خصم 250.00 ج.م من حسابك 6520"))
        )

        val out = records()
        assertEquals(1, out.size)
        assertEquals("CIB", out[0].getString("sender"))
        assertEquals("تم خصم 250.00 ج.م من حسابك 6520", out[0].getString("body"))
        assertEquals("sms_receiver", out[0].getString("source"))
        assertTrue(File(dir, InboxStore.SOURCE).readText().endsWith("\n"))
    }

    @Test
    fun twoSendersInTheSameBatchAreTwoRecords() {
        persistSmsBatch(
            dir,
            listOf(
                SmsPart("CIB", 1_765_000_000_000L, "خصم 250"),
                SmsPart("NBE", 1_765_000_000_000L, "إيداع 1000"),
            )
        )

        val out = records()
        assertEquals(2, out.size)
        assertEquals(setOf("CIB", "NBE"), out.map { it.getString("sender") }.toSet())
    }

    @Test
    fun aSecondBroadcastAppendsInsteadOfReplacingTheQueue() {
        persistSmsBatch(dir, listOf(SmsPart("CIB", 1_765_000_000_000L, "أولى")))
        persistSmsBatch(dir, listOf(SmsPart("CIB", 1_765_000_001_000L, "ثانية")))

        val out = records()
        assertEquals(2, out.size)
        assertEquals("أولى", out[0].getString("body"))
        assertEquals("ثانية", out[1].getString("body"))
    }

    @Test
    fun anEmptyBatchWritesNothing() {
        persistSmsBatch(dir, emptyList())
        persistSmsBatch(dir, listOf(SmsPart("CIB", 1L, "")))

        assertFalse(File(dir, InboxStore.SOURCE).exists())
    }

    @Test
    fun aNewMessageKeepsTheBatchThatIsStillPending() {
        persistSmsBatch(dir, listOf(SmsPart("CIB", 1_765_000_000_000L, "قيد المعالجة")))
        val pending = SmsInboxStore.takeFrom(dir)
        assertTrue(pending.contains("قيد المعالجة"))

        persistSmsBatch(dir, listOf(SmsPart("NBE", 1_765_000_002_000L, "وصلت أثناء المعالجة")))

        assertTrue(SmsInboxStore.acknowledgeIn(dir))
        val next = SmsInboxStore.takeFrom(dir)
        assertTrue(next.contains("وصلت أثناء المعالجة"))
        assertFalse(next.contains("قيد المعالجة"))
    }
}
