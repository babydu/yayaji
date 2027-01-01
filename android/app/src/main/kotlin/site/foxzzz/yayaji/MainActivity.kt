package site.foxzzz.yayaji

import android.Manifest
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import androidx.core.app.NotificationManagerCompat
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import site.foxzzz.yayaji.widget.WidgetDeepLink
import site.foxzzz.yayaji.widget.WidgetSnapshotStore
import site.foxzzz.yayaji.widget.WidgetUpdateDispatcher

class MainActivity : FlutterActivity() {
    companion object {
        private const val PERMISSION_REQUEST = 4311
    }

    private var permissionResult: MethodChannel.Result? = null

    /** 通知动作通道：只转发「换侧」。 */
    private var actionChannel: MethodChannel? = null

    /** Dart 还没注册处理器时暂存，等它启动后主动来取。 */
    private var pendingTimerAction: Map<String, String>? = null

    /** 桌面小部件桥（P0 底座）：快照写入与冷启动动作暂存。 */
    private var widgetChannel: MethodChannel? = null
    private val pendingWidgetActions = ArrayDeque<Map<String, String>>()
    private var dartWidgetReady = false

    private val maxPendingWidgetActions = 8

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        actionChannel = MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "yayaji/timer_action",
        ).apply {
            setMethodCallHandler { call, result ->
                when (call.method) {
                    // Dart 注册好处理器后会主动报到，这时再补发暂存的动作。
                    "actionReady" -> {
                        deliverPendingAction()
                        result.success(true)
                    }
                    "takePendingTimerAction" -> {
                        val pending = pendingTimerAction
                        pendingTimerAction = null
                        result.success(pending)
                    }
                    else -> result.notImplemented()
                }
            }
        }
        setupWidgetChannel(flutterEngine)
        handleTimerAction(intent)
        handleWidgetAction(intent)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, NotifyPlugin.CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "check" -> result.success(
                        if (notificationsEnabled()) "granted" else "denied"
                    )
                    "request" -> requestNotificationPermission(result)
                    "show" -> {
                        val payload = call.arguments as? Map<*, *> ?: emptyMap<String, Any?>()
                        NotifyPlugin.show(applicationContext, payload)
                        result.success(true)
                    }
                    "showTimer" -> {
                        val payload = call.arguments as? Map<*, *> ?: emptyMap<String, Any?>()
                        NotifyPlugin.showTimer(applicationContext, payload)
                        result.success(true)
                    }
                    "cancel" -> {
                        val id = (call.argument<Int>("id")) ?: 0
                        NotifyPlugin.cancel(applicationContext, id)
                        result.success(true)
                    }
                    else -> result.notImplemented()
                }
            }
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        handleTimerAction(intent)
        handleWidgetAction(intent)
    }

    private fun setupWidgetChannel(flutterEngine: FlutterEngine) {
        widgetChannel = MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "yayaji/widget",
        ).apply {
            setMethodCallHandler { call, result ->
                when (call.method) {
                    "widgetReady" -> {
                        // 冷启动暂存动作由 Dart 随后 takePendingWidgetAction 循环拉走，
                        // 这里不主动 push，避免与拉取路径重复投递同一动作。
                        dartWidgetReady = true
                        result.success(true)
                    }
                    "takePendingWidgetAction" -> {
                        val pending = pendingWidgetActions.removeFirstOrNull()
                        result.success(pending)
                    }
                    "syncSnapshot" -> {
                        val payload = call.arguments as? Map<*, *> ?: emptyMap<String, Any?>()
                        // 隐私门禁：未同意时清空旧快照，桌面不残留昵称、统计或封面路径。
                        if (payload["consentAccepted"] == true) {
                            WidgetSnapshotStore.save(applicationContext, payload)
                        } else {
                            WidgetSnapshotStore.clear(applicationContext)
                        }
                        WidgetUpdateDispatcher.updateAll(applicationContext)
                        result.success(true)
                    }
                    "requestPinWidget" -> {
                        val type = call.argument<String>("type") ?: WidgetUpdateDispatcher.TYPE_QUICK
                        result.success(
                            WidgetUpdateDispatcher.requestPin(applicationContext, type)
                        )
                    }
                    else -> result.notImplemented()
                }
            }
        }
    }

    private fun handleWidgetAction(intent: Intent?) {
        val payload = WidgetDeepLink.fromIntent(intent) ?: return
        if (pendingWidgetActions.size >= maxPendingWidgetActions) {
            pendingWidgetActions.removeFirst()
        }
        pendingWidgetActions.addLast(payload)
        deliverPendingWidgetAction()
    }

    private fun deliverPendingWidgetAction() {
        val channel = widgetChannel
        if (channel == null || !dartWidgetReady) return
        // 先出队再投递：与 Dart takePendingWidgetAction 互斥消费同一队列，绝不重复投递；
        // 失败/未实现也不重新入队（Dart 侧已捕获异常并串行执行），避免坏动作回流重放。
        while (pendingWidgetActions.isNotEmpty()) {
            val pending = pendingWidgetActions.removeFirst()
            channel.invokeMethod("widgetAction", pending, object : MethodChannel.Result {
                override fun success(result: Any?) = Unit
                override fun error(code: String, message: String?, details: Any?) = Unit
                override fun notImplemented() = Unit
            })
        }
    }

    /**
     * 只处理计时通知的「换侧」：交给 Dart 执行，原生不改数据、不开后台任务。
     * Dart 尚未注册处理器时先暂存，等它启动后调用 takePendingTimerAction 取回。
     */
    private fun handleTimerAction(intent: Intent?) {
        if (intent?.action != NotifyPlugin.ACTION_SWITCH_SIDE) return
        val timerId = intent.getStringExtra(NotifyPlugin.EXTRA_TIMER_ID) ?: return
        // 清掉动作，避免配置变更重建 Activity 时重复执行。
        intent.action = null
        pushAction(mapOf("action" to "switchSide", "id" to timerId))
    }

    private fun pushAction(payload: Map<String, String>) {
        val channel = actionChannel
        if (channel == null) {
            pendingTimerAction = payload
            return
        }
        channel.invokeMethod("switchSide", payload, object : MethodChannel.Result {
            override fun success(result: Any?) = Unit
            override fun error(code: String, message: String?, details: Any?) {
                pendingTimerAction = payload
            }
            override fun notImplemented() {
                pendingTimerAction = payload
            }
        })
    }

    private fun deliverPendingAction() {
        val pending = pendingTimerAction ?: return
        pendingTimerAction = null
        pushAction(pending)
    }

    private fun notificationsEnabled(): Boolean =
        NotificationManagerCompat.from(applicationContext).areNotificationsEnabled()

    /**
     * 只由设置页按钮主动触发。这里不会跳系统设置页，也不会重复弹窗。
     */
    private fun requestNotificationPermission(result: MethodChannel.Result) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU) {
            result.success(if (notificationsEnabled()) "granted" else "denied")
            return
        }
        if (checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) ==
            PackageManager.PERMISSION_GRANTED
        ) {
            result.success("granted")
            return
        }
        if (permissionResult != null) {
            // 已有弹窗在路上，不叠加第二个。
            result.success("denied")
            return
        }
        permissionResult = result
        requestPermissions(arrayOf(Manifest.permission.POST_NOTIFICATIONS), PERMISSION_REQUEST)
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray,
    ) {
        if (requestCode == PERMISSION_REQUEST) {
            val result = permissionResult
            permissionResult = null
            val granted = grantResults.isNotEmpty() &&
                grantResults[0] == PackageManager.PERMISSION_GRANTED
            result?.success(if (granted) "granted" else "denied")
            return
        }
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
    }
}
