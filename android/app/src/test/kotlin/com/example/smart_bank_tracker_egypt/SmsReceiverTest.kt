package com.example.smart_bank_tracker_egypt

import android.content.Context
import android.content.Intent
import org.json.JSONObject
import org.junit.After
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Before
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.RuntimeEnvironment
import java.io.File

/**
 * Item 31/40 of REPAIR_CHECKLIST: the receiver writes the durable queue with no
 * Activity and no Flutter engine attached. The force-stop and restart cases
 * still need a real device or emulator run.
 */
@RunWith(RobolectricTestRunner::class)
class SmsReceiverTest {
    private lateinit var context: Context
    private lateinit var dir: File

    @Before
    fun setUp() {
        context = RuntimeEnvironment.getApplication()
        dir = context.filesDir
        clearInboxFiles()
    }

    @After
    fun tearDown() {
        clearInboxFiles()
    }

    private fun records(): List<JSONObject> {
        val file = File(dir, InboxStore.SOURCE)
        if (!file.exists()) return emptyList()
        return file.readLines().filter { it.isNotBlank() }.map { JSONObject(it) }
    }

    @Test
    fun anIncomingMessageIsPersistedWithoutAnyActivity() {
        SmsReceiver().persist(
            context,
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
    fun twoMessagesFromDifferentSendersInOneBatchAreBothPersisted() {
        SmsReceiver().persist(
            context,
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
    fun anEmptyBatchWritesNothing() {
        SmsReceiver().persist(context, emptyList())
        SmsReceiver().persist(context, listOf(SmsPart("CIB", 1L, "")))

        assertFalse(File(dir, InboxStore.SOURCE).exists())
    }

    @Test
    fun aNonSmsIntentIsIgnored() {
        val intent = Intent(Intent.ACTION_BOOT_COMPLETED)
        SmsReceiver().onReceive(context, intent)

        assertFalse(File(dir, InboxStore.SOURCE).exists())
    }

    @Test
    fun anSmsIntentWithoutSegmentsDoesNotCrashOrWrite() {
        val intent = Intent("android.provider.Telephony.SMS_RECEIVED")
        SmsReceiver().onReceive(context, intent)

        assertFalse(File(dir, InboxStore.SOURCE).exists())
    }

    @Test
    fun aSecondBroadcastAppendsToTheQueueInsteadOfReplacingIt() {
        val receiver = SmsReceiver()
        receiver.persist(context, listOf(SmsPart("CIB", 1_765_000_000_000L, "أولى")))
        receiver.persist(context, listOf(SmsPart("CIB", 1_765_000_001_000L, "ثانية")))

        val out = records()
        assertEquals(2, out.size)
        assertEquals("أولى", out[0].getString("body"))
        assertEquals("ثانية", out[1].getString("body"))
    }

    private fun clearInboxFiles() {
        listOf(InboxStore.SOURCE, InboxStore.PENDING, InboxStore.STAGING).forEach { name ->
            File(dir, name).delete()
        }
    }
}
