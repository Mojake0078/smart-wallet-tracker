package com.example.smart_bank_tracker_egypt

import org.junit.Assert.assertEquals
import org.junit.Test

/**
 * الطريقة اللي بتخفي أرقام التطبيق من صورة شاشة التطبيقات الأخيرة.
 *
 * من 13: إخفاء الصورة المصغّرة بس، والسكرين شوت العادي شغال.
 * أقل من كده: FLAG_SECURE، ومفيش بديل.
 */
class RecentsPrivacyTest {

    @Test
    fun olderAndroidUsesFlagSecure() {
        assertEquals(RecentsPrivacy.MODE_FLAG_SECURE, RecentsPrivacy.modeFor(21))
        assertEquals(RecentsPrivacy.MODE_FLAG_SECURE, RecentsPrivacy.modeFor(29))
        assertEquals(RecentsPrivacy.MODE_FLAG_SECURE, RecentsPrivacy.modeFor(32))
    }

    @Test
    fun androidThirteenAndAboveOnlyBlanksTheRecentsShot() {
        assertEquals(RecentsPrivacy.MODE_RECENTS_BLANK, RecentsPrivacy.modeFor(33))
        assertEquals(RecentsPrivacy.MODE_RECENTS_BLANK, RecentsPrivacy.modeFor(34))
    }
}
