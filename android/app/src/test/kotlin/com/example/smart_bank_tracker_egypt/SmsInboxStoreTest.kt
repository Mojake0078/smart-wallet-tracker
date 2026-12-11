package com.example.smart_bank_tracker_egypt

import android.content.Context
import org.junit.After
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Before
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.RuntimeEnvironment
import java.io.File
import java.util.concurrent.Executors
import java.util.concurrent.TimeUnit

@RunWith(RobolectricTestRunner::class)
class SmsInboxStoreTest {
    private lateinit var context: Context

    @Before
    fun setUp() {
        context = RuntimeEnvironment.getApplication()
        clearInboxFiles()
    }

    @After
    fun tearDown() {
        clearInboxFiles()
    }

    @Test
    fun newMessagesRemainQueuedWhenAnOlderBatchIsBeingProcessed() {
        SmsInboxStore.append(context, """{"body":"old"}""" + "\n")
        val firstBatch = SmsInboxStore.take(context)
        assertTrue(firstBatch.contains("\"old\""))

        // A new SMS arrives after take() moved the old queue to processing.
        SmsInboxStore.append(context, """{"body":"new"}""" + "\n")

        // Acknowledging the old batch must not delete the newly arrived SMS.
        assertTrue(SmsInboxStore.acknowledge(context))
        val secondBatch = SmsInboxStore.take(context)
        assertTrue(secondBatch.contains("\"new\""))
        assertTrue(!secondBatch.contains("\"old\""))
    }

    @Test
    fun unacknowledgedBatchIsReturnedAgainForRecovery() {
        SmsInboxStore.append(context, """{"body":"retry"}""" + "\n")

        val firstRead = SmsInboxStore.take(context)
        val secondRead = SmsInboxStore.take(context)

        assertEquals(firstRead, secondRead)
        assertTrue(firstRead.contains("\"retry\""))
    }

    @Test
    fun concurrentAppendsAreSerializedWithoutDroppingRecords() {
        val workers = Executors.newFixedThreadPool(8)
        try {
            val futures = (0 until 40).map { index ->
                workers.submit {
                    SmsInboxStore.append(context, """{"id":$index}""" + "\n")
                }
            }
            futures.forEach { it.get(10, TimeUnit.SECONDS) }
        } finally {
            workers.shutdown()
            assertTrue(workers.awaitTermination(10, TimeUnit.SECONDS))
        }

        val records = SmsInboxStore.take(context)
            .lineSequence()
            .filter { it.isNotBlank() }
            .toList()
        assertEquals(40, records.size)
        assertEquals((0 until 40).toSet(), records.map { record ->
            Regex(""""id":(\d+)""").find(record)!!.groupValues[1].toInt()
        }.toSet())
    }

    private fun clearInboxFiles() {
        listOf(
            "sms_inbox.jsonl",
            "sms_inbox.processing.jsonl",
            "sms_inbox.jsonl.tmp"
        ).forEach { name ->
            File(context.filesDir, name).delete()
        }
    }
}
