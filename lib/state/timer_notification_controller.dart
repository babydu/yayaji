import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../core/time/day_window.dart';
import '../data/models/running_timer.dart';
import '../l10n/names.dart';
import '../l10n/tr.dart';
import '../services/notification_service.dart';
import 'app_state.dart';

/// 把进行中的计时同步到通知栏。
///
/// 权限策略（硬要求）：
/// - 这里永远不调用 requestPermission，启动 / 切页 / 恢复计时都不会弹窗；
/// - 权限被拒时照常尝试 show，原生层会静默失败，不影响应用内计时。
///
/// 呈现取舍：
/// - 只有一段计时时，用一条通知 + 系统原生 chronometer（按开始时刻走秒），
///   进程被杀也不停；
/// - 多段并行时仍是一条通知，正文按行列出「类别 已走时长」，
///   应用存活时每 30 秒刷新，重启后立即校正；避免堆放多条通知。
class TimerNotificationController {
  TimerNotificationController(
    this._state, {
    NotificationService? service,
    DateTime Function()? clock,
    MethodChannel? actionChannel,
  }) : _service = service ?? PlatformNotificationService(),
       _clock = clock ?? (() => _state.now),
       _actionChannel =
           actionChannel ?? const MethodChannel('yayangji/timer_action');

  static const Duration refreshInterval = Duration(seconds: 30);

  final AppState _state;
  final NotificationService _service;
  final DateTime Function() _clock;

  /// 通知动作回传通道：原生只把「换侧」转发过来，其余什么都不做。
  final MethodChannel _actionChannel;
  bool _actionsBound = false;

  Timer? _ticker;
  Listenable? _permissionSource;
  String _signature = '';
  bool _shown = false;
  bool _disposed = false;

  /// [permissionSource] 通常是 ReminderController：权限状态变化时补发通知。
  Future<void> start({Listenable? permissionSource}) async {
    if (_disposed) return;
    _permissionSource?.removeListener(_onPermissionChanged);
    _permissionSource = permissionSource;
    permissionSource?.addListener(_onPermissionChanged);
    _state.addListener(_onChange);
    _ticker ??= Timer.periodic(refreshInterval, (_) => unawaited(sync()));
    _bindActions();
    // 应用是被通知动作拉起来的：先报到让原生补发暂存动作，再兜底取一次。
    await _signalActionReady();
    await pullPendingAction();
    await sync();
  }

  void _bindActions() {
    if (_actionsBound) return;
    _actionsBound = true;
    _actionChannel.setMethodCallHandler((call) async {
      if (call.method == 'switchSide') {
        await _applyAction(call.arguments);
      }
      return null;
    });
  }

  /// 告诉原生处理器已就绪，冷启动时暂存的动作会立刻补发过来。
  Future<void> _signalActionReady() async {
    try {
      await _actionChannel.invokeMethod<void>('actionReady');
    } on MissingPluginException {
      // 测试 / 桌面环境没有原生实现。
    } on PlatformException {
      // 原生侧异常不影响应用内计时。
    }
  }

  /// 取回原生在 Dart 就绪前暂存的通知动作；没有原生实现时静默跳过。
  Future<void> pullPendingAction() async {
    if (_disposed) return;
    try {
      final pending = await _actionChannel.invokeMethod<dynamic>(
        'takePendingTimerAction',
      );
      if (pending != null) await _applyAction(pending);
    } on MissingPluginException {
      // 测试 / 桌面环境没有原生实现。
    } on PlatformException {
      // 原生侧异常不影响力应用内计时。
    }
  }

  Future<void> _applyAction(Object? arguments) async {
    if (arguments is! Map) return;
    final id = '${arguments['id'] ?? ''}';
    if (id.isEmpty) return;
    // 换侧会 notifyListeners，通知由 _onChange 按新签名自动刷新。
    await _state.switchTimerSide(id);
  }

  void _onChange() => unawaited(sync());

  /// 权限刚被授予时要强制重发：之前那次 show 很可能被系统丢掉，
  /// 但计时本身没变化，不强制就会被去重跳过。
  void _onPermissionChanged() => unawaited(sync(force: true));

  Future<void> sync({bool force = false}) async {
    if (_disposed) return;
    final timers = _state.runningTimers;
    if (timers.isEmpty) {
      if (_shown) {
        _shown = false;
        _signature = '';
        await _service.cancel(id: kTimerNotificationId);
      }
      return;
    }

    final now = _clock();
    final single = timers.length == 1;
    // 单段靠原生走秒，不用重发；多段的文本要随分钟变化重新生成。
    final signature = [
      // 换侧会改变类型与两侧累计，写入签名让通知标题立刻跟着刷新。
      for (final t in timers)
        '${t.id}@${t.startedAt}@${t.side}@${t.leftSec}@${t.rightSec}',
      if (!single) 'm${now.millisecondsSinceEpoch ~/ 60000}',
    ].join('|');
    if (_shown && !force && signature == _signature) return;
    _signature = signature;
    _shown = true;

    final title = single
        ? '芽芽记 · ${tr('{name}计时中', {'name': _labelOf(timers.single.category)})}'
        : '芽芽记 · ${tr('{n} 段计时中', {'n': timers.length})}';
    final body = single
        ? _singleBody(timers.single)
        : timers
              .map(
                (t) =>
                    '${_labelOf(t.category)} ${_elapsedText(now.difference(t.start))}',
              )
              .join('\n');

    await _service.showTimer(
      id: kTimerNotificationId,
      title: title,
      body: body,
      startedAt: timers.first.startedAt,
      chronometer: single,
      // 只有单段亲喂才给换侧按钮；多段并行时无法确定换哪一段。
      switchSideTimerId: single && timers.single.side.isNotEmpty
          ? timers.single.id
          : '',
    );
  }

  String _singleBody(RunningTimer t) {
    final type = t.type.trim();
    final start = t.start;
    final hh = start.hour.toString().padLeft(2, '0');
    final mm = start.minute.toString().padLeft(2, '0');
    final label = type.isEmpty
        ? _labelOf(t.category)
        : displayType(type, builtin: t.category != 'custom');
    return tr('{label} · 从 {time} 开始', {'label': label, 'time': '$hh:$mm'});
  }

  String _labelOf(String category) =>
      tr(_state.categoryDef(category)?.label ?? '计时');

  String _elapsedText(Duration d) =>
      d.inMinutes < 1 ? tr('刚起步') : durationText(d.inMinutes);

  void dispose() {
    _disposed = true;
    _ticker?.cancel();
    _ticker = null;
    _state.removeListener(_onChange);
    _permissionSource?.removeListener(_onPermissionChanged);
    _permissionSource = null;
    _actionChannel.setMethodCallHandler(null);
    _service.dispose();
  }
}
