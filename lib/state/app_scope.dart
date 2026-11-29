import 'package:flutter/material.dart';

import 'app_state.dart';
import 'reminder_controller.dart';

/// 全局状态注入。页面统一用 AppScope.of(context) 读取，写入走 AppState 方法。
class AppScope extends InheritedNotifier<AppState> {
  const AppScope({
    super.key,
    required AppState state,
    this.reminders,
    required super.child,
  }) : super(notifier: state);

  /// 通知调度器；测试里未注入时为 null，页面只显示开关不做系统调用。
  final ReminderController? reminders;

  static AppState of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<AppScope>();
    assert(scope != null, 'AppScope 未挂载');
    return scope!.notifier!;
  }

  static AppState? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AppScope>()?.notifier;

  static ReminderController? remindersOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AppScope>()?.reminders;

  @override
  bool updateShouldNotify(covariant AppScope oldWidget) =>
      super.updateShouldNotify(oldWidget) || reminders != oldWidget.reminders;
}
