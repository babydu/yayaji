package site.foxzzz.yayaji.widget

import android.app.AlarmManager
import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.view.View
import android.widget.RemoteViews
import site.foxzzz.yayaji.R
import java.util.Calendar

/** 二、年龄 / 满月 / 百天 / 周岁倒计时小部件（按天刷新，最低功耗）。 */
class AgeMilestoneWidgetProvider : AppWidgetProvider() {
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
    ) {
        for (id in appWidgetIds) render(context, appWidgetManager, id)
        scheduleNextDayRefresh(context)
    }

    override fun onReceive(context: Context, intent: Intent) {
        super.onReceive(context, intent)
        if (intent.action == ACTION_REFRESH_AGE || intent.action == Intent.ACTION_DATE_CHANGED) {
            WidgetUpdateDispatcher.updateAll(context, WidgetUpdateDispatcher.TYPE_AGE)
        }
    }

    override fun onEnabled(context: Context) {
        scheduleNextDayRefresh(context)
    }

    companion object {
        const val ACTION_REFRESH_AGE = "site.foxzzz.yayaji.action.REFRESH_AGE_WIDGET"

        fun render(context: Context, manager: AppWidgetManager, widgetId: Int) {
            val views = RemoteViews(context.packageName, R.layout.widget_age_milestone)
            val intent = WidgetDeepLink.createIntent(
                context,
                WidgetDeepLink.ACTION_OPEN_AGE,
                babyId = WidgetSnapshotStore.string(context, "babyId"),
            )
            views.setOnClickPendingIntent(
                R.id.widget_age_root,
                PendingIntent.getActivity(
                    context,
                    210,
                    intent,
                    PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
                ),
            )

            if (!WidgetSnapshotStore.isReady(context)) {
                views.setTextViewText(R.id.widget_age_baby, "芽芽记")
                views.setTextViewText(R.id.widget_age_title, context.getString(R.string.widget_init_hint))
                views.setTextViewText(R.id.widget_ms_label, "")
                views.setTextViewText(R.id.widget_ms_days, "")
                manager.updateAppWidget(widgetId, views)
                return
            }

            val babyName = WidgetSnapshotStore.string(context, "babyName")
            val ageTitle = WidgetSnapshotStore.string(context, "ageTitle")
            views.setTextViewText(R.id.widget_age_baby, babyName.ifEmpty { "芽芽记" })
            views.setTextViewText(
                R.id.widget_age_title,
                ageTitle.ifEmpty { context.getString(R.string.widget_no_birthday) },
            )
            val label = WidgetSnapshotStore.string(context, "milestoneLabel")
            views.setViewVisibility(R.id.widget_ms_row, if (label.isEmpty()) View.GONE else View.VISIBLE)
            views.setTextViewText(R.id.widget_ms_label, label)
            views.setTextViewText(R.id.widget_ms_days, WidgetSnapshotStore.string(context, "milestoneDaysText"))
            manager.updateAppWidget(widgetId, views)
        }

        /**
         * 用非精确 AlarmManager.setWindow 在次日 00:05 唤醒刷新；
         * 不申请 SCHEDULE_EXACT_ALARM，也不使用 30 分钟轮询。
         */
        fun scheduleNextDayRefresh(context: Context) {
            val next = Calendar.getInstance().apply {
                add(Calendar.DAY_OF_YEAR, 1)
                set(Calendar.HOUR_OF_DAY, 0)
                set(Calendar.MINUTE, 5)
                set(Calendar.SECOND, 0)
                set(Calendar.MILLISECOND, 0)
            }.timeInMillis
            val intent = Intent(context, AgeMilestoneWidgetProvider::class.java).apply {
                action = ACTION_REFRESH_AGE
            }
            val pi = PendingIntent.getBroadcast(
                context,
                220,
                intent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
            )
            val alarmManager = context.getSystemService(Context.ALARM_SERVICE) as? AlarmManager ?: return
            alarmManager.setWindow(AlarmManager.RTC, next, 15 * 60 * 1000L, pi)
        }
    }
}
