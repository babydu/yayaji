package site.foxzzz.yayaji.widget

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.Context
import android.widget.RemoteViews
import site.foxzzz.yayaji.R

/** 一、快捷新建记录 + 今日基本统计小部件（2x1 / 4x2 自适应）。 */
class QuickStatsWidgetProvider : AppWidgetProvider() {
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
    ) {
        for (id in appWidgetIds) render(context, appWidgetManager, id)
    }

    companion object {
        fun render(context: Context, manager: AppWidgetManager, widgetId: Int) {
            val views = RemoteViews(context.packageName, R.layout.widget_quick_stats)
            if (!WidgetSnapshotStore.isReady(context)) {
                views.setTextViewText(R.id.widget_baby_name, "芽芽记")
                views.setTextViewText(R.id.widget_placeholder, context.getString(R.string.widget_init_hint))
                views.setViewVisibility(R.id.widget_placeholder, android.view.View.VISIBLE)
                views.setViewVisibility(R.id.widget_stats_row, android.view.View.GONE)
                views.setViewVisibility(R.id.widget_actions_row, android.view.View.GONE)
                views.setOnClickPendingIntent(
                    R.id.widget_root,
                    pending(context, 100, WidgetDeepLink.createIntent(context, WidgetDeepLink.ACTION_OPEN_APP)),
                )
                manager.updateAppWidget(widgetId, views)
                return
            }

            views.setViewVisibility(R.id.widget_placeholder, android.view.View.GONE)
            views.setViewVisibility(R.id.widget_stats_row, android.view.View.VISIBLE)
            views.setViewVisibility(R.id.widget_actions_row, android.view.View.VISIBLE)

            val name = WidgetSnapshotStore.string(context, "babyName")
            views.setTextViewText(R.id.widget_baby_name, name.ifEmpty { "芽芽记" })
            views.setTextViewText(
                R.id.widget_feed_value,
                "${WidgetSnapshotStore.string(context, "feedLabel")} ${WidgetSnapshotStore.string(context, "feedValue")}",
            )
            views.setTextViewText(
                R.id.widget_sleep_value,
                "${WidgetSnapshotStore.string(context, "sleepLabel")} ${WidgetSnapshotStore.string(context, "sleepValue")}",
            )
            views.setTextViewText(
                R.id.widget_diaper_value,
                "${WidgetSnapshotStore.string(context, "diaperLabel")} ${WidgetSnapshotStore.string(context, "diaperValue")}",
            )
            views.setTextViewText(R.id.widget_btn_milk, WidgetSnapshotStore.string(context, "feedLabel", "喂奶"))
            views.setTextViewText(R.id.widget_btn_sleep, WidgetSnapshotStore.string(context, "sleepLabel", "睡眠"))
            views.setTextViewText(R.id.widget_btn_diaper, WidgetSnapshotStore.string(context, "diaperLabel", "换尿裤"))
            views.setTextViewText(R.id.widget_btn_more, WidgetSnapshotStore.string(context, "moreLabel", "更多"))

            val babyId = WidgetSnapshotStore.string(context, "babyId")
            val homeIntent = WidgetDeepLink.createIntent(context, WidgetDeepLink.ACTION_OPEN_TODAY, babyId = babyId)
            views.setOnClickPendingIntent(R.id.widget_root, pending(context, 101, homeIntent))
            views.setOnClickPendingIntent(
                R.id.widget_btn_milk,
                pending(context, 102, WidgetDeepLink.createIntent(context, WidgetDeepLink.ACTION_QUICK_RECORD, "milk", babyId)),
            )
            views.setOnClickPendingIntent(
                R.id.widget_btn_sleep,
                pending(context, 103, WidgetDeepLink.createIntent(context, WidgetDeepLink.ACTION_QUICK_RECORD, "sleep", babyId)),
            )
            views.setOnClickPendingIntent(
                R.id.widget_btn_diaper,
                pending(context, 104, WidgetDeepLink.createIntent(context, WidgetDeepLink.ACTION_QUICK_RECORD, "diaper", babyId)),
            )
            views.setOnClickPendingIntent(
                R.id.widget_btn_more,
                pending(context, 105, WidgetDeepLink.createIntent(context, WidgetDeepLink.ACTION_OPEN_TODAY, babyId = babyId)),
            )
            manager.updateAppWidget(widgetId, views)
        }

        private fun pending(context: Context, code: Int, intent: android.content.Intent): PendingIntent =
            PendingIntent.getActivity(
                context,
                code,
                intent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
            )
    }
}
