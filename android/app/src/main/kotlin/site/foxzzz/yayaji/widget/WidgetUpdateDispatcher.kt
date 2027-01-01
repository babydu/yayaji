package site.foxzzz.yayaji.widget

import android.appwidget.AppWidgetManager
import android.content.ComponentName
import android.content.Context

/**
 * 按类型分发刷新（P0 底座）。以后新增小部件在这里加一行对应关系即可。
 */
object WidgetUpdateDispatcher {
    const val TYPE_QUICK = "quick"
    const val TYPE_AGE = "age"
    const val TYPE_ALBUM = "album"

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
            AgeMilestoneWidgetProvider.scheduleNextDayRefresh(context)
        }
        if (type == null || type == TYPE_ALBUM) {
            val provider = ComponentName(context, AlbumCoverWidgetProvider::class.java)
            val ids = manager.getAppWidgetIds(provider)
            for (id in ids) AlbumCoverWidgetProvider.render(context, manager, id)
        }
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
