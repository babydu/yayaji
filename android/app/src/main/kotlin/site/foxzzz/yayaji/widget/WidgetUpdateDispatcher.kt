package site.foxzzz.yayaji.widget

import android.app.AlarmManager
import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.content.BroadcastReceiver
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import java.util.Calendar

/**
 * 按类型分发刷新（P0 底座）。以后新增小部件在这里加一行对应关系即可。
 */
object WidgetUpdateDispatcher {
    const val TYPE_QUICK = "quick"
    const val TYPE_AGE = "age"
    const val TYPE_ALBUM = "album"
    const val ACTION_DAILY_REFRESH = "site.foxzzz.yayaji.action.DAILY_REFRESH_WIDGETS"

    fun updateAll(context: Context, type: String? = null) {
        val manager = AppWidgetManager.getInstance(context)
        if (type == null || type == TYPE_QUICK) {
            val provider = ComponentName(context, QuickStatsWidgetProvider::class.java)
            val ids = manager.getAppWidgetIds(provider)
            for (id in ids) QuickStatsWidgetProvider.render(context, manager, id)
        }
        if (type == null || type == TYPE_AGE) {
            val provider = ComponentName(context, AgeMilestoneWidgetProvider::class.java)
            val ids = manager.getAppWidgetIds(provider)
            for (id in ids) AgeMilestoneWidgetProvider.render(context, manager, id)
        }
        if (type == null || type == TYPE_ALBUM) {
            val provider = ComponentName(context, AlbumCoverWidgetProvider::class.java)
            val ids = manager.getAppWidgetIds(provider)
            for (id in ids) AlbumCoverWidgetProvider.render(context, manager, id)
        }
        if (type == null || type == TYPE_QUICK || type == TYPE_AGE) {
            scheduleDailyRefresh(context)
        }
    }

    /** 次日 00:05 非精确闹钟刷新统计与年龄小部件（显式指向非导出 Receiver）。 */
    fun scheduleDailyRefresh(context: Context) {
        val next = Calendar.getInstance().apply {
            add(Calendar.DAY_OF_YEAR, 1)
            set(Calendar.HOUR_OF_DAY, 0)
            set(Calendar.MINUTE, 5)
            set(Calendar.SECOND, 0)
            set(Calendar.MILLISECOND, 0)
        }.timeInMillis
        val intent = Intent(context, DailyRefreshReceiver::class.java).apply {
            action = ACTION_DAILY_REFRESH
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

    fun requestPin(context: Context, type: String): Boolean {
        val component: ComponentName = when (type) {
            TYPE_AGE -> ComponentName(context, AgeMilestoneWidgetProvider::class.java)
            TYPE_ALBUM -> ComponentName(context, AlbumCoverWidgetProvider::class.java)
            else -> ComponentName(context, QuickStatsWidgetProvider::class.java)
        }
        val manager = AppWidgetManager.getInstance(context)
        if (!manager.isRequestPinAppWidgetSupported) return false
        return manager.requestPinAppWidget(component, null, null)
    }
}

/** 仅接收本应用 AlarmManager 发出的显式广播（Manifest 中 exported=false）。 */
class DailyRefreshReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        if (intent.action != WidgetUpdateDispatcher.ACTION_DAILY_REFRESH) return
        WidgetUpdateDispatcher.updateAll(context, WidgetUpdateDispatcher.TYPE_QUICK)
        WidgetUpdateDispatcher.updateAll(context, WidgetUpdateDispatcher.TYPE_AGE)
    }
}
