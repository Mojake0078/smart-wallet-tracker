package com.example.smart_bank_tracker_egypt

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.Context
import android.content.Intent
import android.view.View
import android.widget.RemoteViews

/**
 * ودجت الإضافة السريعة: زرارين — مصروف ودخل.
 *
 * الضغط بيفتح ورقة صغيرة فيها المبلغ والحساب، وبعدين التأكيد بالبصمة أو رمز
 * الجهاز لو الإعداد مفعّل. الورقة دي مش التطبيق: التطبيق نفسه ما بيفتحش،
 * والإدخال بيتحفظ في الطابور ويتسجل أول ما التطبيق يفتح.
 *
 * الأرقام هنا نفس أرقام ملخص الشهر من نفس الملف، مش حساب تاني.
 */
class OraQuickAddWidgetProvider : AppWidgetProvider() {

    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
    ) {
        for (id in appWidgetIds) {
            appWidgetManager.updateAppWidget(id, buildViews(context))
        }
    }

    private fun buildViews(context: Context): RemoteViews {
        val views = RemoteViews(context.packageName, R.layout.surface_quick)
        val snapshot = OraSurfaceFiles.readSnapshot(context)

        views.setTextViewText(R.id.surface_quick_expense, context.getString(R.string.surface_quick_expense))
        views.setTextViewText(R.id.surface_quick_income, context.getString(R.string.surface_quick_income))

        views.setOnClickPendingIntent(
            R.id.surface_quick_expense,
            quickSave(context, OraQuickSaveActivity.TYPE_EXPENSE, 2001),
        )
        views.setOnClickPendingIntent(
            R.id.surface_quick_income,
            quickSave(context, OraQuickSaveActivity.TYPE_INCOME, 2002),
        )

        val pending = OraSurfaceFiles.pendingCount(context)
        val line = when {
            pending > 0 -> context.getString(R.string.surface_quick_pending, pending)
            snapshot == null -> context.getString(R.string.surface_quick_never)
            !snapshot.hasNumbers -> context.getString(R.string.surface_quick_no_data)
            else -> context.getString(
                R.string.surface_quick_month,
                snapshot.month,
                snapshot.expense,
            )
        }
        views.setTextViewText(R.id.surface_quick_line, line)
        views.setViewVisibility(R.id.surface_quick_line, View.VISIBLE)
        return views
    }

    private fun quickSave(context: Context, type: String, requestCode: Int): PendingIntent {
        val intent = Intent(context, OraQuickSaveActivity::class.java).apply {
            putExtra(OraQuickSaveActivity.EXTRA_TYPE, type)
            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TASK)
        }
        return PendingIntent.getActivity(
            context,
            requestCode,
            intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
    }
}
