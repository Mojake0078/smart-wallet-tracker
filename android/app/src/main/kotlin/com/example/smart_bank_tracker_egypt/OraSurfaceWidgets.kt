package com.example.smart_bank_tracker_egypt

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.content.ComponentName
import android.content.Context
import android.content.Intent

/**
 * أدوات مشتركة بين ودجت الملخص وودجت الإضافة: تحديث الاتنين مرة واحدة،
 * وPendingIntent بيفتح التطبيق.
 */
object OraSurfaceWidgets {

    /** بيطلب من النظام يعيد رسم ودجت السطح اللي على الشاشة. */
    fun refresh(context: Context) {
        try {
            val manager = AppWidgetManager.getInstance(context)
            for (provider in providers()) {
                val ids = manager.getAppWidgetIds(ComponentName(context, provider))
                if (ids.isEmpty()) continue
                val intent = Intent(context, provider).apply {
                    action = AppWidgetManager.ACTION_APPWIDGET_UPDATE
                    putExtra(AppWidgetManager.EXTRA_APPWIDGET_IDS, ids)
                }
                context.sendBroadcast(intent)
            }
        } catch (_: Exception) {
            // مفيش ودجت على الشاشة أو النظام رفض: مفيش حاجة تتعمل.
        }
    }

    fun providers(): List<Class<*>> = listOf(
        OraSummaryWidgetProvider::class.java,
        OraQuickAddWidgetProvider::class.java,
    )

    /** فتح التطبيق نفسه (مش ورقة الإضافة) — ده سلوك الضغط على الملخص. */
    fun openApp(context: Context): PendingIntent? {
        // نافذة التطبيق اللي الشاشة الرئيسية بتفتحها، مش كلاس متحدد: لو
        // نقطة الدخول اتغيّرت، الودجت بيفضل بيفتح التطبيق.
        val intent = context.packageManager
            .getLaunchIntentForPackage(context.packageName)
            ?.apply { flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP }
            ?: return null
        return PendingIntent.getActivity(
            context,
            1001,
            intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
    }
}
