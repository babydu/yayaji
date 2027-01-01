package site.foxzzz.yayaji.widget

import android.content.Context
import android.content.Intent
import site.foxzzz.yayaji.MainActivity

/**
 * 小部件统一点击协议（P0 底座）：新增小部件只需增加 action / category 组合。
 * Intent extra: widget_action, category, baby_id, attachment_id。
 */
object WidgetDeepLink {
    const val EXTRA_ACTION = "widget_action"
    const val EXTRA_CATEGORY = "category"
    const val EXTRA_BABY_ID = "baby_id"
    const val EXTRA_ATTACHMENT_ID = "attachment_id"

    const val ACTION_QUICK_RECORD = "quick_record"
    const val ACTION_OPEN_TODAY = "open_today"
    const val ACTION_OPEN_AGE = "open_age"
    const val ACTION_OPEN_ALBUM = "open_album"
    const val ACTION_OPEN_APP = "open_app"

    fun createIntent(
        context: Context,
        action: String,
        category: String = "",
        babyId: String = "",
        attachmentId: String = "",
    ): Intent = Intent(context, MainActivity::class.java).apply {
        this.action = "site.foxzzz.yayaji.WIDGET_ACTION"
        putExtra(EXTRA_ACTION, action)
        if (category.isNotEmpty()) putExtra(EXTRA_CATEGORY, category)
        if (babyId.isNotEmpty()) putExtra(EXTRA_BABY_ID, babyId)
        if (attachmentId.isNotEmpty()) putExtra(EXTRA_ATTACHMENT_ID, attachmentId)
        addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP or Intent.FLAG_ACTIVITY_SINGLE_TOP)
    }

    fun fromIntent(intent: Intent?): Map<String, String>? {
        if (intent == null) return null
        val action = intent.getStringExtra(EXTRA_ACTION)
        if (intent.action != "site.foxzzz.yayaji.WIDGET_ACTION" || action.isNullOrEmpty()) {
            return null
        }
        // 清掉 extra，避免 Activity 因配置变化重建时重复弹窗。
        intent.action = null
        intent.removeExtra(EXTRA_ACTION)
        return buildMap {
            put("action", action)
            intent.getStringExtra(EXTRA_CATEGORY)?.let { put("category", it) }
            intent.getStringExtra(EXTRA_BABY_ID)?.let { put("babyId", it) }
            intent.getStringExtra(EXTRA_ATTACHMENT_ID)?.let { put("attachmentId", it) }
        }
    }
}
