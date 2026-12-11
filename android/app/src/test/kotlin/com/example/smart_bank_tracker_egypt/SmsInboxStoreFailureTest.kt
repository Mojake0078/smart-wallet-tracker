package com.example.smart_bank_tracker_egypt

import android.content.Context
import org.junit.After
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Assert.fail
import org.junit.Before
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.RuntimeEnvironment
import java.io.File
import java.io.IOException

/**
 * Item 41/43 of REPAIR_CHECKLIST: the queue must survive a failing write, a
 * failing rename and a failing delete without losing a record or leaving a
 * torn file behind. Failures are injected through [InboxFileOps].
 */
@RunWith(RobolectricTestRunner::class)
class SmsInboxStoreFailureTest {
    private lateinit var context: Context
    private lateinit var dir: File
    private lateinit var ops: ToggleableFileOps

    private class ToggleableFileOps : InboxFileOps {
        var failWrite = false
        var failRename = false
        var failDelete = false

        override fun writeTemp(temp: File, existing: File?, payload: ByteArray) {
            if (failWrite) throw IOException("no space left on device")
            SystemInboxFileOps.writeTemp(temp, existing, payload)
        }

        override fun rename(from: File, to: File) {
            if (failRename) throw IOException("rename failed")
            SystemInboxFileOps.rename(from, to)
        }

        override fun delete(file: File): Boolean {
            if (failDelete) throw IOException("delete failed")
            return SystemInboxFileOps.delete(file)
        }
    }

    @Before
    fun setUp() {
        context = RuntimeEnvironment.getApplication()
        dir = context.filesDir
        clearInboxFiles()
        ops = ToggleableFileOps()
    }

    @After
    fun tearDown() {
        clearInboxFiles()
    }

    private fun record(id: Int): String = """{"id":$id}""" + "\n"

    private fun sourceText(): String = File(dir, InboxStore.SOURCE).readText()

    private fun stagingExists(): Boolean = File(dir, InboxStore.STAGING).exists()

    private fun pendingExists(): Boolean = File(dir, InboxStore.PENDING).exists()

    @Test
    fun appendDoesNotLeaveAStagingFileBehind() {
        val store = InboxStore(dir, ops)

        store.append(record(1))
        store.append(record(2))

        assertFalse("staging file must not survive a successful append", stagingExists())
        assertEquals(record(1) + record(2), sourceText())
    }

    @Test
    fun aFailedRenameKeepsThePreviousQueueAndDropsTheStagingFile() {
        val store = InboxStore(dir, ops)
        store.append(record(1))

        ops.failRename = true
        try {
            store.append(record(2))
            fail("append must report a failed rename")
        } catch (expected: IllegalStateException) {
            assertTrue(expected.message!!.contains("replace"))
        }

        assertEquals(record(1), sourceText())
        assertFalse("a failed append must not leave a staging file", stagingExists())
    }

    @Test
    fun aFailedWriteKeepsThePreviousQueueIntact() {
        val store = InboxStore(dir, ops)
        store.append(record(1))

        ops.failWrite = true
        try {
            store.append(record(2))
            fail("append must report a failed write")
        } catch (expected: IllegalStateException) {
            assertTrue(expected.message!!.contains("staging"))
        }

        ops.failWrite = false
        assertEquals(record(1), sourceText())
        assertFalse(stagingExists())
    }

    @Test
    fun aStagingFileLeftByAnInterruptedAppendIsReplacedNotMerged() {
        val store = InboxStore(dir, ops)
        store.append(record(1))
        // Simulate a process death during append: a torn staging file is left.
        File(dir, InboxStore.STAGING).writeText("""{"id":99""")

        store.append(record(2))

        assertEquals(record(1) + record(2), sourceText())
        assertFalse(stagingExists())
    }

    @Test
    fun aFailedHandoffRenameKeepsTheQueueForTheNextAttempt() {
        val store = InboxStore(dir, ops)
        store.append(record(1))

        ops.failRename = true
        try {
            store.take()
            fail("take must report a failed handoff")
        } catch (expected: IllegalStateException) {
            assertTrue(expected.message!!.contains("processing"))
        }

        // The queue is still readable after the failure, and the retry works.
        assertEquals(record(1), sourceText())
        assertFalse(pendingExists())
        ops.failRename = false
        assertEquals(record(1), store.take())
    }

    @Test
    fun aFailedDeleteKeepsThePendingBatchForARetry() {
        val store = InboxStore(dir, ops)
        store.append(record(1))
        assertEquals(record(1), store.take())

        ops.failDelete = true
        assertFalse(store.acknowledge())

        assertTrue("the unacknowledged batch must stay on disk", pendingExists())
        assertEquals(record(1), store.take())

        ops.failDelete = false
        assertTrue(store.acknowledge())
        assertFalse(pendingExists())
    }

    @Test
    fun acknowledgingWithoutAPendingBatchIsNotAnError() {
        val store = InboxStore(dir, ops)
        assertTrue(store.acknowledge())
    }

    @Test
    fun anEmptyAppendDoesNotCreateTheQueueFile() {
        val store = InboxStore(dir, ops)
        store.append("")
        assertFalse(File(dir, InboxStore.SOURCE).exists())
    }

    private fun clearInboxFiles() {
        listOf(InboxStore.SOURCE, InboxStore.PENDING, InboxStore.STAGING).forEach { name ->
            File(dir, name).delete()
        }
    }
}
