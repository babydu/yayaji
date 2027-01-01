package site.foxzzz.yayaji.widget

import android.content.Context
import android.content.SharedPreferences

/**
 * 小部件统一快照存储（P0 底座）。
 * Dart 通过 yayaji/widget 通道把已算好的统计与纪念文案写入这里；
 * 原生只读 SharedPreferences，不跨进程连数据库、不申请媒体权限。
 */
object WidgetSnapshotStore {
    private const val PREFS = "yayaji_widget_snapshot"

    private val KEYS = listOf(
        "consentAccepted", "langCode", "dayKey", "dayStartMin",
        "babyId", "babyName", "birth", "dueDate",
        "feedLabel", "feedValue", "sleepLabel", "sleepValue",
        "diaperLabel", "diaperValue", "openLabel", "moreLabel",
        "ageTitle", "milestoneLabel", "milestoneDays", "milestoneDaysText",
        "photoCount", "albumCoverPath", "albumCountText",
    )

    fun prefs(context: Context): SharedPreferences =
        context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)

    fun save(context: Context, snapshot: Map<*, *>) {
        val editor = prefs(context).edit().clear()
        for (key in KEYS) {
            if (!snapshot.containsKey(key)) continue
            when (val value = snapshot[key]) {
                is Boolean -> editor.putBoolean(key, value)
                is Int -> editor.putInt(key, value)
                is Long -> editor.putLong(key, value)
                else -> editor.putString(key, value?.toString() ?: "")
            }
        }
        editor.apply()
    }

    fun clear(context: Context) {
        prefs(context).edit().clear().apply()
    }

    fun isReady(context: Context): Boolean =
        prefs(context).getBoolean("consentAccepted", false)

    fun string(context: Context, key: String, fallback: String = ""): String =
        prefs(context).getString(key, fallback) ?: fallback

    fun int(context: Context, key: String, fallback: Int = 0): Int =
        prefs(context).getInt(key, fallback)
}
