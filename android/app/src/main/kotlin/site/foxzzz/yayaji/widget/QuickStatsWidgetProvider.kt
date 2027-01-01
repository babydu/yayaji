package site.foxzzz.yayaji.widget

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.Context
import android.content.Intent
import android.view.View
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

    override fun onReceive(context: Context, intent: Intent) {
        super.onReceive(context, intent)
        // 监听系统日期变更（受系统保护不可伪造），跨天后重绘避免展示昨日统计。
        if (intent.action == Intent.ACTION_DATE_CHANGED) {
            WidgetUpdateDispatcher.updateAll(context, WidgetUpdateDispatcher.TYPE_QUICK)
        }
    }

    companion object {
        fun render(context: Context, manager: AppWidgetManager, widgetId: Int) {
            val views = RemoteViews(context.packageName, R.layout.widget_quick_stats)
            if (!WidgetSnapshotStore.isReady(context)) {
                views.setTextViewText(R.id.widget_baby_name, context.getString(R.string.app_name_short))
                views.setTextViewText(R.id.widget_placeholder, context.getString(R.string.widget_init_hint))
                views.setViewVisibility(R.id.widget_placeholder, View.VISIBLE)
                views.setViewVisibility(R.id.widget_stats_row, View.GONE)
                views.setViewVisibility(R.id.widget_actions_row, View.GONE)
                views.setOnClickPendingIntent(
                    R.id.widget_root,
                    pending(context, widgetId, 0, WidgetDeepLink.createIntent(context, WidgetDeepLink.ACTION_OPEN_APP)),
                )
                manager.updateAppWidget(widgetId, views)
                return
            }

            views.setViewVisibility(R.id.widget_actions_row, View.VISIBLE)
            views.setTextViewText(R.id.widget_btn_milk, WidgetSnapshotStore.string(context, "feedLabel", "喂奶"))
            views.setTextViewText(R.id.widget_btn_sleep, WidgetSnapshotStore.string(context, "sleepLabel", "睡眠"))
            views.setTextViewText(R.id.widget_btn_diaper, WidgetSnapshotStore.string(context, "diaperLabel", "换尿裤"))
            views.setTextViewText(R.id.widget_btn_more, WidgetSnapshotStore.string(context, "moreLabel", "更多"))

            val babyId = WidgetSnapshotStore.string(context, "babyId")
            val homeIntent = WidgetDeepLink.createIntent(context, WidgetDeepLink.ACTION_OPEN_TODAY, babyId = babyId)
            views.setOnClickPendingIntent(R.id.widget_root, pending(context, widgetId, 1, homeIntent))
            views.setOnClickPendingIntent(
                R.id.widget_btn_milk,
                pending(context, widgetId, 2, WidgetDeepLink.createIntent(context, WidgetDeepLink.ACTION_QUICK_RECORD, "milk", babyId)),
            )
            views.setOnClickPendingIntent(
                R.id.widget_btn_sleep,
                pending(context, widgetId, 3, WidgetDeepLink.createIntent(context, WidgetDeepLink.ACTION_QUICK_RECORD, "sleep", babyId)),
            )
            views.setOnClickPendingIntent(
                R.id.widget_btn_diaper,
                pending(context, widgetId, 4, WidgetDeepLink.createIntent(context, WidgetDeepLink.ACTION_QUICK_RECORD, "diaper", babyId)),
            )
            views.setOnClickPendingIntent(
                R.id.widget_btn_more,
                pending(context, widgetId, 5, WidgetDeepLink.createIntent(context, WidgetDeepLink.ACTION_OPEN_TODAY, babyId = babyId)),
            )

            // 快照跨天后 App 尚未重新同步时，不拿昨日数据冒充今日，提示打开更新但保留快捷记录入口。
            if (!WidgetSnapshotStore.isTodayStatsFresh(context)) {
                views.setTextViewText(R.id.widget_placeholder, context.getString(R.string.widget_stats_stale_hint))
                views.setViewVisibility(R.id.widget_placeholder, View.VISIBLE)
                views.setViewVisibility(R.id.widget_stats_row, View.GONE)
                manager.updateAppWidget(widgetId, views)
                return
            }

            views.setViewVisibility(R.id.widget_placeholder, View.GONE)
            views.setViewVisibility(R.id.widget_stats_row, View.VISIBLE)

            val name = WidgetSnapshotStore.string(context, "babyName")
            views.setTextViewText(R.id.widget_baby_name, name.ifEmpty { context.getString(R.string.app_name_short) })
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
            manager.updateAppWidget(widgetId, views)
        }

        private fun pending(context: Context, widgetId: Int, slot: Int, intent: android.content.Intent): PendingIntent =
            PendingIntent.getActivity(
                context,
                10000 + widgetId * 10 + slot,
                intent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
            )
    }
}
