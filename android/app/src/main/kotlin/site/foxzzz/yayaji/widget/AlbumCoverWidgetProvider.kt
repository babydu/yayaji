package site.foxzzz.yayaji.widget

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.Context
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.view.View
import android.widget.RemoteViews
import site.foxzzz.yayaji.R

/**
 * 三（基础卡片版）：相册封面小部件。展示当前宝宝封面缩略图与照片数，点击直达成长相册。
 * 图片解码限制在最长边 512px，避免 RemoteViews Binder 传输超过 1MB。
 */
class AlbumCoverWidgetProvider : AppWidgetProvider() {
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
    ) {
        for (id in appWidgetIds) render(context, appWidgetManager, id)
    }

    companion object {
        fun render(context: Context, manager: AppWidgetManager, widgetId: Int) {
            val views = RemoteViews(context.packageName, R.layout.widget_album_cover)
            val babyId = WidgetSnapshotStore.string(context, "babyId")
            val action = if (WidgetSnapshotStore.isReady(context)) {
                WidgetDeepLink.ACTION_OPEN_ALBUM
            } else {
                WidgetDeepLink.ACTION_OPEN_APP
            }
            val pi = PendingIntent.getActivity(
                context,
                31000 + widgetId,
                WidgetDeepLink.createIntent(context, action, babyId = babyId),
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
            )
            views.setOnClickPendingIntent(R.id.widget_album_root, pi)

            if (!WidgetSnapshotStore.isReady(context)) {
                views.setImageViewResource(R.id.widget_album_image, R.drawable.widget_album_placeholder)
                views.setTextViewText(R.id.widget_album_count, context.getString(R.string.widget_init_hint))
                manager.updateAppWidget(widgetId, views)
                return
            }

            val coverPath = WidgetSnapshotStore.string(context, "albumCoverPath")
            val bitmap = if (coverPath.isNotEmpty()) decodeSampled(coverPath, 512) else null
            if (bitmap != null) {
                views.setImageViewBitmap(R.id.widget_album_image, bitmap)
            } else {
                views.setImageViewResource(R.id.widget_album_image, R.drawable.widget_album_placeholder)
            }
            views.setTextViewText(
                R.id.widget_album_count,
                WidgetSnapshotStore.string(context, "albumCountText"),
            )
            views.setViewVisibility(R.id.widget_album_label, View.VISIBLE)
            manager.updateAppWidget(widgetId, views)
        }

        internal fun decodeSampled(path: String, maxEdge: Int): Bitmap? {
            return try {
                val bounds = BitmapFactory.Options().apply { inJustDecodeBounds = true }
                BitmapFactory.decodeFile(path, bounds)
                var sample = 1
                while (bounds.outWidth / sample > maxEdge || bounds.outHeight / sample > maxEdge) {
                    sample *= 2
                }
                val opts = BitmapFactory.Options().apply { inSampleSize = sample }
                BitmapFactory.decodeFile(path, opts)
            } catch (_: Throwable) {
                null
            }
        }
    }
}
