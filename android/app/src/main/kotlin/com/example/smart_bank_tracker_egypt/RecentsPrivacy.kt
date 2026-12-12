package com.example.smart_bank_tracker_egypt

import android.app.Activity
import android.os.Build
import android.view.WindowManager

/**
 * بيمنع صورة التطبيق في شاشة التطبيقات الأخيرة (Recent apps) من إنها تبيّن أرقام.
 *
 * الطريقة بتختلف حسب إصدار أندرويد:
 *  - من أندرويد 13 (API 33): setRecentsScreenshotEnabled(false) بتخفي التطبيق من
 *    الصورة المصغّرة وبتسيب المستخدم ياخد سكرين شوت عادي جوه التطبيق.
 *  - أقل من كده: FLAG_SECURE، وهي الطريقة الوحيدة المتاحة. عيبها إنها بتمنع
 *    السكرين شوت كمان، مش بس صورة الـrecents.
 *
 * المنطق ده في object لوحده عشان اختبار JVM يشوف القرار من غير جهاز.
 */
object RecentsPrivacy {
    const val MODE_RECENTS_BLANK = "recents_blank"
    const val MODE_FLAG_SECURE = "flag_secure"

    fun modeFor(sdkInt: Int): String =
        if (sdkInt >= Build.VERSION_CODES.TIRAMISU) MODE_RECENTS_BLANK else MODE_FLAG_SECURE

    fun apply(activity: Activity) {
        if (modeFor(Build.VERSION.SDK_INT) == MODE_RECENTS_BLANK) {
            activity.setRecentsScreenshotEnabled(false)
        } else {
            activity.window.setFlags(
                WindowManager.LayoutParams.FLAG_SECURE,
                WindowManager.LayoutParams.FLAG_SECURE
            )
        }
    }
}
