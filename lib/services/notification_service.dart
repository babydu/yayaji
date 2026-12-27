import 'package:flutter/services.dart';

import '../l10n/tr.dart';

/// 大类提醒的固定 id，按类别区分，避免互相覆盖。
const int kFeedNotificationId = 20201;
const int kVaxNotificationId = 20202;
const int kMedNotificationId = 20203;

/// 计时常驻通知固定用同一个 id：重启后覆盖同一条，不会叠出重复通知。
const int kTimerNotificationId = 20301;

/// 自定义提醒按规则 id 的稳定哈希映射，避免启停/重排规则后通知 ID 串位。
const int kCustomReminderIdBase = 20500;
const int kCustomReminderIdSpan = 10000;

int customReminderNotificationId(String ruleId) {
  var hash = 0;
  for (final codeUnit in ruleId.codeUnits) {
    hash = ((hash * 31 + codeUnit) & 0x7fffffff);
  }
  return kCustomReminderIdBase + (hash % kCustomReminderIdSpan);
}

/// 通知能力的抽象，方便在没有系统通知的测试环境里替换。
abstract class NotificationService {
  Future<String> checkPermission();

  /// 只允许由用户主动点击触发；任何自动路径都不能调用。
  Future<String> requestPermission();

  Future<void> showAlert({
    required int id,
    required String title,
    required String body,
  });

  /// 计时中的常驻静默通知。
  ///
  /// [chronometer] 为 true 时交给系统按 [startedAt] 原生走秒，
  /// 进程被杀也不会停；多段并行时传 false，由调用方定期刷新文本。
  ///
  /// [switchSideTimerId] 非空时在通知上加一个「换侧」按钮；点按只会拉起
  /// App 并把动作交给 Dart（不申请权限、不开后台服务）。
  Future<void> showTimer({
    required int id,
    required String title,
    required String body,
    required int startedAt,
    required bool chronometer,
    String switchSideTimerId = '',
  });

  Future<void> cancel({required int id});

  void dispose();
}

/// Android 原生通知通道（android/.../NotifyPlugin.kt）。
///
/// 设计约束（对应旧版事故）：
/// - 只有 `request` 会拉起系统权限弹窗，且只在设置页按钮点击时调用；
/// - 没有 AlarmManager / 精确闹钟 / 跳系统设置的任何调用；
/// - 权限未授予时所有发送方法直接静默返回，不影响记录。
class PlatformNotificationService implements NotificationService {
  static const MethodChannel _methods = MethodChannel('yayaji/notify');

  bool _disposed = false;

  Future<dynamic> _call(String method, [Object? arguments]) async {
    if (_disposed) return null;
    try {
      return await _methods.invokeMethod<dynamic>(method, arguments);
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    }
  }

  @override
  Future<String> checkPermission() async {
    final value = await _call('check');
    return value is String ? value : 'unsupported';
  }

  @override
  Future<String> requestPermission() async {
    final value = await _call('request');
    return value is String ? value : 'unsupported';
  }

  @override
  Future<void> showAlert({
    required int id,
    required String title,
    required String body,
  }) async {
    await _call('show', {
      'id': id,
      'title': title,
      'body': body,
      'channelName': tr('提醒'),
      'channelDesc': tr('喂养、疫苗与用药提醒'),
    });
  }

  @override
  Future<void> showTimer({
    required int id,
    required String title,
    required String body,
    required int startedAt,
    required bool chronometer,
    String switchSideTimerId = '',
  }) async {
    await _call('showTimer', {
      'id': id,
      'title': title,
      'body': body,
      'startedAt': startedAt,
      'chronometer': chronometer,
      'switchSideTimerId': switchSideTimerId,
      'channelName': tr('计时'),
      'channelDesc': tr('睡眠、亲喂等正在进行的静默计时'),
      'actionText': tr('换侧'),
    });
  }

  @override
  Future<void> cancel({required int id}) async {
    await _call('cancel', {'id': id});
  }

  @override
  void dispose() {
    _disposed = true;
  }
}
