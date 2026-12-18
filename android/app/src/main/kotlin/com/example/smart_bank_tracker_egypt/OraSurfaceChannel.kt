package com.example.smart_bank_tracker_egypt

import android.app.Activity
import android.appwidget.AppWidgetManager
import android.content.ComponentName
import android.os.Build
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import java.lang.ref.WeakReference

/**
 * نقطة التسجيل اللي MainActivity بتنادي عليها بسطر واحد.
 *
 * كل اللي التطبيق بيطلبه من أندرويد موجود هنا: تحديث الودجت حالاً بعد ما
 * الأرقام تتنشر، وفتح نافذة تثبيت الودجت من صف الإعدادات. مفيش أي منطق
 * أرقام في الملف ده.
 */
object OraSurfaceChannel {
    private const val CHANNEL = "smart_wallet/ora_surface"

    private var activityRef: WeakReference<Activity>? = null

    fun attach(activity: Activity, messenger: BinaryMessenger) {
        activityRef = WeakReference(activity)
        MethodChannel(messenger, CHANNEL).setMethodCallHandler { call, result ->
            when (call.method) {
                "refreshWidgets" -> {
                    OraSurfaceWidgets.refresh(activity.applicationContext)
                    result.success(true)
                }

                "requestPinWidget" -> result.success(requestPin(activity))

                else -> result.notImplemented()
            }
        }
    }

    /**
     * نافذة النظام اللي بتثبت الودجت. بترجع false لو الجهاز أو الشاشة
     * مش بتسمح، والتطبيق بيقول للمستخدم يعملها بنفسه.
     */
    private fun requestPin(activity: Activity): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return false
        return try {
            val manager = AppWidgetManager.getInstance(activity)
            if (!manager.isRequestPinAppWidgetSupported) return false
            manager.requestPinAppWidget(
                ComponentName(activity, OraSummaryWidgetProvider::class.java),
                null,
                null,
            )
        } catch (_: Exception) {
            false
        }
    }
}
