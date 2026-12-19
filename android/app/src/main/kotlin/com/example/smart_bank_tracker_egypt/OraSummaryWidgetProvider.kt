package com.example.smart_bank_tracker_egypt

import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.Context
import android.view.View
import android.widget.RemoteViews

/**
 * ودجت ملخص الشهر.
 *
 * كل رقم بيتعرض زي ما التطبيق بعته. مفيش أي جمع ولا قسمة هنا، ولو التطبيق
 * قال إن الشهر مفيهوش أرقام، الودجت بيقول السبب اللي التطبيق كتبه بدل ما
 * يعرض أصفار. ولو مفيش ملف خالص (التطبيق ما اتفتحش ولا مرة)، الودجت بيقول
 * إن الأرقام لسه ما اتحسبتش.
 */
class OraSummaryWidgetProvider : AppWidgetProvider() {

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
        val views = RemoteViews(context.packageName, R.layout.surface_summary)
        val snapshot = OraSurfaceFiles.readSnapshot(context)

        views.setTextViewText(R.id.surface_summary_title, context.getString(R.string.surface_summary_title))
        views.setTextViewText(R.id.surface_summary_expense_label, context.getString(R.string.surface_summary_expense_label))
        views.setTextViewText(R.id.surface_summary_income_label, context.getString(R.string.surface_summary_income_label))
        views.setTextViewText(R.id.surface_summary_net_label, context.getString(R.string.surface_summary_net_label))

        if (snapshot == null || !snapshot.hasNumbers) {
            views.setViewVisibility(R.id.surface_summary_numbers, View.GONE)
            views.setViewVisibility(R.id.surface_summary_reason, View.VISIBLE)
            views.setTextViewText(
                R.id.surface_summary_reason,
                snapshot?.reason ?: context.getString(R.string.surface_summary_never),
            )
            views.setTextViewText(R.id.surface_summary_month, snapshot?.month ?: "")
            views.setTextViewText(
                R.id.surface_summary_updated,
                snapshot?.updated ?: context.getString(R.string.surface_summary_open_app),
            )
        } else {
            views.setViewVisibility(R.id.surface_summary_numbers, View.VISIBLE)
            views.setViewVisibility(R.id.surface_summary_reason, View.GONE)
            views.setTextViewText(R.id.surface_summary_month, snapshot.month)
            views.setTextViewText(R.id.surface_summary_expense, snapshot.expense)
            views.setTextViewText(R.id.surface_summary_income, snapshot.income)
            views.setTextViewText(R.id.surface_summary_net, snapshot.net)
            views.setTextViewText(R.id.surface_summary_updated, snapshot.updated)
        }

        val pending = OraSurfaceFiles.pendingCount(context)
        if (pending > 0) {
            views.setViewVisibility(R.id.surface_summary_pending, View.VISIBLE)
            views.setTextViewText(
                R.id.surface_summary_pending,
                context.getString(R.string.surface_summary_pending, pending),
            )
        } else {
            views.setViewVisibility(R.id.surface_summary_pending, View.GONE)
        }

        OraSurfaceWidgets.openApp(context)?.let {
            views.setOnClickPendingIntent(R.id.surface_summary_root, it)
        }
        return views
    }
}
