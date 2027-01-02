package site.foxzzz.yayaji.widget

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.Context
import android.content.Intent
import android.util.TypedValue
import android.view.View
import android.widget.RemoteViews
import site.foxzzz.yayaji.R

/** 二、年龄 / 满月 / 百天 / 周岁倒计时小部件（按天刷新，最低功耗）。 */
class AgeMilestoneWidgetProvider : AppWidgetProvider() {
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
    ) {
        for (id in appWidgetIds) render(context, appWidgetManager, id)
        WidgetUpdateDispatcher.scheduleDailyRefresh(context)
    }

    override fun onReceive(context: Context, intent: Intent) {
        super.onReceive(context, intent)
        // DATE_CHANGED 是系统保护广播，外部应用无法伪造；其余自定义 action 一律忽略。
        if (intent.action == Intent.ACTION_DATE_CHANGED) {
            WidgetUpdateDispatcher.updateAll(context, WidgetUpdateDispatcher.TYPE_AGE)
        }
    }

    override fun onEnabled(context: Context) {
        WidgetUpdateDispatcher.scheduleDailyRefresh(context)
    }

    companion object {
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
                    21000 + widgetId,
                    intent,
                    PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
                ),
            )

            if (!WidgetSnapshotStore.isReady(context)) {
                views.setTextViewText(R.id.widget_age_baby, context.getString(R.string.app_name_short))
                views.setTextViewText(R.id.widget_age_title, context.getString(R.string.widget_init_hint))
                views.setTextViewTextSize(R.id.widget_age_title, TypedValue.COMPLEX_UNIT_SP, 16f)
                views.setViewVisibility(R.id.widget_ms_row, View.GONE)
                views.setViewVisibility(R.id.widget_age_badge, View.GONE)
                views.setTextViewText(R.id.widget_ms_label, "")
                views.setTextViewText(R.id.widget_ms_days, "")
                manager.updateAppWidget(widgetId, views)
                return
            }
            views.setTextViewTextSize(R.id.widget_age_title, TypedValue.COMPLEX_UNIT_SP, 22f)

            val babyName = WidgetSnapshotStore.string(context, "babyName")
            // 每次渲染都按出生日期 / 预产期基于当前日历日重算，避免快照未同步时年龄滞留。
            val daily = WidgetDailyCalculator.compute(
                langCode = WidgetSnapshotStore.string(context, "langCode", "zh"),
                birthKey = WidgetSnapshotStore.string(context, "birth"),
                dueKey = WidgetSnapshotStore.string(context, "dueDate"),
            )
            views.setTextViewText(R.id.widget_age_baby, babyName.ifEmpty { context.getString(R.string.app_name_short) })
            views.setTextViewText(
                R.id.widget_age_title,
                daily.ageTitle.ifEmpty { context.getString(R.string.widget_no_birthday) },
            )
            val hasMilestone = daily.milestoneLabel.isNotEmpty()
            views.setViewVisibility(R.id.widget_ms_row, if (hasMilestone) View.VISIBLE else View.GONE)
            views.setViewVisibility(R.id.widget_age_badge, if (hasMilestone) View.VISIBLE else View.GONE)
            views.setTextViewText(R.id.widget_ms_label, daily.milestoneLabel)
            views.setTextViewText(R.id.widget_ms_days, daily.milestoneDaysText)
            manager.updateAppWidget(widgetId, views)
        }
    }
}
