package com.yayangji.app.flutter

import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.os.Build
import androidx.core.app.NotificationCompat
import androidx.core.app.NotificationManagerCompat

/**
 * 轻量提醒通知实现，刻意不引入 AlarmManager / 精确闹钟 / 开机广播：
 * - 提醒走普通通道；计时走静默常驻通道，只用系统通知本身的计时能力；
 * - 不包含任何打开系统设置的代码路径。
 */
object NotifyPlugin {
    const val CHANNEL = "yayangji/notify"

    /// 计时通知上的「换侧」动作：只拉起 Activity 并把意图交给 Dart，
    /// 不使用广播接收器、后台服务或 AlarmManager。
    const val ACTION_SWITCH_SIDE = "com.yayangji.app.flutter.action.SWITCH_SIDE"
    const val EXTRA_TIMER_ID = "yayangji.timerId"

    private const val ALERT_CHANNEL_ID = "yayangji_alert"
    private const val TIMER_CHANNEL_ID = "yayangji_timer"

    fun show(context: Context, payload: Map<*, *>) {
        val id = (payload["id"] as? Number)?.toInt() ?: 1
        val title = payload["title"] as? String ?: "芽芽记"
        val body = payload["body"] as? String ?: ""
        val channelName =
            (payload["channelName"] as? String).orEmpty().ifBlank { "提醒" }
        val channelDesc =
            (payload["channelDesc"] as? String).orEmpty().ifBlank { "喂养、疫苗与用药提醒" }
        ensureChannel(context, channelName, channelDesc)

        val builder = NotificationCompat.Builder(context, ALERT_CHANNEL_ID)
            .setSmallIcon(R.drawable.ic_notify)
            .setContentTitle(title)
            .setContentText(body)
            .setStyle(NotificationCompat.BigTextStyle().bigText(body))
            .setAutoCancel(true)
            .setPriority(NotificationCompat.PRIORITY_DEFAULT)
            .setCategory(NotificationCompat.CATEGORY_REMINDER)
            .setDefaults(NotificationCompat.DEFAULT_ALL)

        val launch = context.packageManager.getLaunchIntentForPackage(context.packageName)
        if (launch != null) {
            builder.setContentIntent(
                PendingIntent.getActivity(
                    context,
                    0,
                    launch,
                    pendingFlags(),
                )
            )
        }

        try {
            NotificationManagerCompat.from(context).notify(id, builder.build())
        } catch (_: SecurityException) {
            // 权限在系统层被收回：静默失败，不影响记录。
        }
    }

    /**
     * 计时常驻通知：静默、不可滑走，结束/丢弃时由 Dart 侧 cancel。
     * 单段计时交给系统原生 chronometer 走秒，进程被杀也不停。
     */
    fun showTimer(context: Context, payload: Map<*, *>) {
        val id = (payload["id"] as? Number)?.toInt() ?: 20301
        val title = payload["title"] as? String ?: "芽芽记"
        val body = payload["body"] as? String ?: ""
        val chronometer = payload["chronometer"] as? Boolean ?: false
        val switchSideTimerId = payload["switchSideTimerId"] as? String ?: ""
        val startedAt =
            (payload["startedAt"] as? Number)?.toLong() ?: System.currentTimeMillis()
        val channelName =
            (payload["channelName"] as? String).orEmpty().ifBlank { "计时" }
        val actionText =
            (payload["actionText"] as? String).orEmpty().ifBlank { "换侧" }
        val channelDesc =
            (payload["channelDesc"] as? String).orEmpty().ifBlank {
                "睡眠、亲喂等正在进行中的静默计时"
            }
        ensureTimerChannel(context, channelName, channelDesc)

        val builder = NotificationCompat.Builder(context, TIMER_CHANNEL_ID)
            .setSmallIcon(R.drawable.ic_notify)
            .setContentTitle(title)
            .setContentText(body)
            .setStyle(NotificationCompat.BigTextStyle().bigText(body))
            .setOngoing(true)
            .setOnlyAlertOnce(true)
            .setAutoCancel(false)
            .setSilent(true)
            .setCategory(NotificationCompat.CATEGORY_STOPWATCH)
            .setPriority(NotificationCompat.PRIORITY_LOW)
            .setVisibility(NotificationCompat.VISIBILITY_PUBLIC)

        if (chronometer) {
            builder.setUsesChronometer(true)
                .setShowWhen(true)
                .setWhen(startedAt)
        } else {
            builder.setShowWhen(false)
        }

        val launch = context.packageManager.getLaunchIntentForPackage(context.packageName)
        if (launch != null) {
            builder.setContentIntent(
                PendingIntent.getActivity(
                    context,
                    0,
                    launch,
                    pendingFlags(),
                )
            )
        }

        // 单段亲喂才带换侧按钮：点按回到 App，由 Dart 累计本侧并切到另一侧。
        if (switchSideTimerId.isNotEmpty()) {
            val intent = Intent(context, MainActivity::class.java).apply {
                action = ACTION_SWITCH_SIDE
                putExtra(EXTRA_TIMER_ID, switchSideTimerId)
                addFlags(Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP)
            }
            builder.addAction(
                R.drawable.ic_notify,
                actionText,
                PendingIntent.getActivity(
                    context,
                    switchSideTimerId.hashCode(),
                    intent,
                    pendingFlags(),
                ),
            )
        }

        try {
            NotificationManagerCompat.from(context).notify(id, builder.build())
        } catch (_: SecurityException) {
            // 权限在系统层被收回：静默失败，应用内计时照常。
        }
    }

    fun cancel(context: Context, id: Int) {
        try {
            NotificationManagerCompat.from(context).cancel(id)
        } catch (_: Exception) {
            // 忽略：通知本来就不存在。
        }
    }

    private fun pendingFlags(): Int =
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        } else {
            PendingIntent.FLAG_UPDATE_CURRENT
        }

    private fun ensureChannel(context: Context, name: String, desc: String) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        val manager = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        val channel = NotificationChannel(
            ALERT_CHANNEL_ID,
            name,
            NotificationManager.IMPORTANCE_DEFAULT,
        ).apply {
            description = desc
        }
        manager.createNotificationChannel(channel)
    }

    private fun ensureTimerChannel(context: Context, name: String, desc: String) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        val manager = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        val channel = NotificationChannel(
            TIMER_CHANNEL_ID,
            name,
            NotificationManager.IMPORTANCE_LOW,
        ).apply {
            description = desc
            setSound(null, null)
            enableVibration(false)
            setShowBadge(false)
        }
        manager.createNotificationChannel(channel)
    }
}
