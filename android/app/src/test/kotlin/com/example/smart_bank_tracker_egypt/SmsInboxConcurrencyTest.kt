package com.example.smart_bank_tracker_egypt

import org.junit.After
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Before
import org.junit.Test
import java.io.File
import java.nio.file.Files
import java.util.Collections
import java.util.concurrent.Executors
import java.util.concurrent.TimeUnit
import java.util.concurrent.atomic.AtomicBoolean
import java.util.concurrent.atomic.AtomicInteger

/**
 * Item 38/39 of REPAIR_CHECKLIST: messages that arrive while a batch is being
 * taken and acknowledged must not be lost, and the in-process lock must
 * serialize writers and the drainer. Runs on a plain JVM; the real broadcast
 * path still needs a device or emulator run.
 */
class SmsInboxConcurrencyTest {
    private lateinit var dir: File

    @Before
    fun setUp() {
        dir = Files.createTempDirectory("sms-inbox-concurrency").toFile()
    }

    @After
    fun tearDown() {
        dir.deleteRecursively()
    }

    private fun idOf(record: String): Int =
        Regex("\"id\":(\\d+)").find(record)!!.groupValues[1].toInt()

    @Test
    fun messagesArrivingDuringTakeAndAcknowledgeAreNotLost() {
        val writers = Executors.newFixedThreadPool(4)
        val drainer = Executors.newSingleThreadExecutor()
        val seen = Collections.synchronizedSet(mutableSetOf<Int>())
        val duplicates = AtomicInteger()
        val writingDone = AtomicBoolean(false)
        val total = 100

        try {
            val drainFuture = drainer.submit {
                while (true) {
                    val batch = SmsInboxStore.takeFrom(dir)
                    if (batch.isBlank()) {
                        if (writingDone.get()) break
                        Thread.sleep(1)
                        continue
                    }
                    batch.lineSequence().filter { it.isNotBlank() }.forEach { record ->
                        if (!seen.add(idOf(record))) duplicates.incrementAndGet()
                    }
                    // Acknowledge only after the whole batch was consumed.
                    assertTrue("acknowledge failed", SmsInboxStore.acknowledgeIn(dir))
                }
            }

            val futures = (0 until 4).map { writer ->
                writers.submit {
                    for (index in 0 until total / 4) {
                        SmsInboxStore.appendTo(
                            dir,
                            """{"id":${writer * (total / 4) + index}}""" + "\n"
                        )
                    }
                }
            }
            futures.forEach { it.get(30, TimeUnit.SECONDS) }
            writingDone.set(true)
            drainFuture.get(30, TimeUnit.SECONDS)
        } finally {
            writers.shutdown()
            drainer.shutdown()
            assertTrue(writers.awaitTermination(10, TimeUnit.SECONDS))
            assertTrue(drainer.awaitTermination(10, TimeUnit.SECONDS))
        }

        assertEquals("every appended record must be drained exactly once",
            total, seen.size)
        assertEquals("no record may be drained twice", 0, duplicates.get())
    }

    @Test
    fun aMessageThatArrivesWhileABatchIsPendingIsKeptForTheNextBatch() {
        SmsInboxStore.appendTo(dir, """{"id":1}""" + "\n")
        val pendingBatch = SmsInboxStore.takeFrom(dir)
        assertTrue(pendingBatch.contains("\"id\":1"))

        // New SMS arrive while the first batch is still being imported.
        SmsInboxStore.appendTo(dir, """{"id":2}""" + "\n")
        SmsInboxStore.appendTo(dir, """{"id":3}""" + "\n")

        // Acknowledging the first batch must not delete the newer records.
        assertTrue(SmsInboxStore.acknowledgeIn(dir))
        val nextBatch = SmsInboxStore.takeFrom(dir)
        val ids = nextBatch.lineSequence().filter { it.isNotBlank() }.map { idOf(it) }.toSet()
        assertEquals(setOf(2, 3), ids)
    }

    @Test
    fun repeatedTakeWithoutAcknowledgeReturnsTheSameBatch() {
        SmsInboxStore.appendTo(dir, """{"id":7}""" + "\n")

        val first = SmsInboxStore.takeFrom(dir)
        val second = SmsInboxStore.takeFrom(dir)

        assertEquals(first, second)
        assertTrue(first.contains("\"id\":7"))
    }

    @Test
    fun theHandoffMovesTheQueueAndTheAcknowledgeDeletesIt() {
        SmsInboxStore.appendTo(dir, """{"id":9}""" + "\n")

        assertEquals("""{"id":9}""" + "\n", SmsInboxStore.takeFrom(dir))
        assertFalse("the source queue is moved, not copied",
            File(dir, InboxStore.SOURCE).exists())
        assertTrue(File(dir, InboxStore.PENDING).exists())

        assertTrue(SmsInboxStore.acknowledgeIn(dir))
        assertFalse(File(dir, InboxStore.PENDING).exists())
    }
}
