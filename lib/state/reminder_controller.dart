import 'dart:async';

import 'package:flutter/foundation.dart';

import '../core/health/health_rules.dart';
import '../core/notify/custom_reminder.dart';
import '../core/notify/reminder_rules.dart';
import '../core/time/day_window.dart';
import '../data/dao/entry_dao.dart';
import '../l10n/names.dart';
import '../l10n/tr.dart';
import '../services/notification_service.dart';
import 'app_state.dart';

/// 大类提醒的调度器（喂奶 / 疫苗 / 常规补剂）。
///
/// 权限策略（对应旧版事故）：
/// - 启动、回前台、切换开关都只做 `check`（只读），绝不拉起系统弹窗；
/// - 只有设置页「允许系统通知」按钮才调用 `requestPermission`；
/// - 代码里不存在跳系统设置页或精确闹钟的路径。
class ReminderController extends ChangeNotifier {
  ReminderController(
    this._state, {
    NotificationService? service,
    DateTime Function()? clock,
  }) : _service = service ?? PlatformNotificationService(),
       _clock = clock ?? (() => _state.now);

  static const String permissionUnknown = 'unknown';
  static const String stateGranted = 'granted';
  static const String stateDenied = 'denied';
  static const String stateUnsupported = 'unsupported';

  /// 提醒检查的节拍。
  static const Duration tickInterval = Duration(seconds: 30);

  final AppState _state;
  final NotificationService _service;
  final DateTime Function() _clock;

  Timer? _timer;
  String _permission = permissionUnknown;
  int? _lastFeedDue;
  bool _disposed = false;

  String get permission => _permission;
  bool get permissionGranted => _permission == stateGranted;
  bool get permissionSupported => _permission != stateUnsupported;

  DateTime get _now => _clock();

  Future<void> start() async {
    if (_disposed) return;
    await refreshPermission();
    _timer ??= Timer.periodic(tickInterval, (_) => tick());
    await tick();
  }

  /// 只读检查，任何自动路径都走这里。
  Future<void> refreshPermission() async {
    final value = await _service.checkPermission();
    if (_disposed) return;
    if (value != _permission) {
      _permission = value;
      notifyListeners();
    }
  }

  /// 仅由设置页按钮调用：用户主动点击才申请权限。
  Future<String> requestPermission() async {
    final value = await _service.requestPermission();
    if (_disposed) return value;
    _permission = value;
    notifyListeners();
    if (permissionGranted) await checkReminders();
    return value;
  }

  Future<void> onResume() async {
    await refreshPermission();
    await tick();
  }

  Future<void> tick() async {
    if (_disposed) return;
    await checkReminders();
  }

  Future<void> checkReminders() async {
    if (_disposed || !permissionGranted) return;
    final now = _now;
    if (_state.quietOn &&
        inQuietHours(
          now,
          startHour: _state.quietStartHour,
          endHour: _state.quietEndHour,
        )) {
      return;
    }
    await _checkFeed(now);
    await _checkVax(now);
    await _checkMed(now);
    await _checkCustom(now);
  }

  Future<void> _checkFeed(DateTime now) async {
    if (!_state.feedRemindOn) return;
    final last = await _state.latestMilkFeedEntry();
    if (last == null || _disposed) return;
    final reminder = feedReminderFor(lastMilk: last, now: now);
    if (reminder == null) return;
    if (_lastFeedDue == reminder.dueTs) return;
    _lastFeedDue = reminder.dueTs;
    await _service.showAlert(
      id: kFeedNotificationId,
      title: '芽芽记 · ${reminder.title}',
      body: reminder.body,
    );
  }

  Future<void> _checkVax(DateTime now) async {
    if (!_state.vaxNotifyOn) return;
    final baby = _state.baby;
    if (baby == null || baby.birth.isEmpty) return;
    final plan = buildVaxPlan(
      birth: baby.birth,
      vaxEntries: _state.vaxEntries,
      now: now,
      leadDays: _state.vaxLeadDays,
    );
    if (!vaxReminderDue(
      plan: plan,
      leadDays: _state.vaxLeadDays,
      now: now,
    )) {
      return;
    }
    final item = plan.next!;
    final dayKey = calendarKey(now);
    final key = 'notifySent:vax:${baby.id}';
    if (_state.setting(key) == dayKey) return;
    await _state.setSetting(key, dayKey);
    if (_disposed) return;
    await _service.showAlert(
      id: kVaxNotificationId,
      title: '芽芽记 · ${tr('疫苗提醒')}',
      body: vaxReminderBody(babyName: baby.name, item: item),
    );
  }

  Future<void> _checkMed(DateTime now) async {
    if (!_state.medRemindOn) return;
    final baby = _state.baby;
    if (baby == null) return;
    final meds = await _state.entriesOfCategory('med');
    if (_disposed) return;
    final hasRoutineHistory = meds.any((e) => e.routine);
    if (!hasRoutineHistory) return;
    final hasRoutineToday =
        _state.todayEntries.any((e) => e.category == 'med' && e.routine);
    if (!medReminderDue(
      now: now,
      hasRoutineHistory: hasRoutineHistory,
      hasRoutineToday: hasRoutineToday,
    )) {
      return;
    }
    final dayKey = calendarKey(now);
    final key = 'notifySent:med:${baby.id}';
    if (_state.setting(key) == dayKey) return;
    await _state.setSetting(key, dayKey);
    if (_disposed) return;
    await _service.showAlert(
      id: kMedNotificationId,
      title: '芽芽记 · ${tr('用药提醒')}',
      body: tr('今天的常规补剂还没记，方便时补一条吧。'),
    );
  }

  /// 自定义提醒：逐条规则取最近记录，命中后写去重标记，避免每 30 秒重复弹。
  Future<void> _checkCustom(DateTime now) async {
    final rules = _state.customReminders.where((r) => r.enabled).toList();
    for (final rule in rules) {
      if (_disposed) return;
      if (!rule.activeOn(now)) continue;
      final recent = await _state.searchEntries(
        EntrySearchFilter(
          categoryKeys: {rule.category},
          limit: 20,
        ),
      );
      if (_disposed) return;
      final matched = rule.type.isEmpty
          ? recent
          : recent.where((e) => e.type == rule.type).toList();
      final name = _ruleName(rule);
      final sentKey = 'notifySent:rule:${rule.id}';

      if (rule.trigger == ReminderTrigger.daily) {
        final dayKey = calendarKey(now);
        if (matched.any((e) => e.dayKey == dayKey)) continue;
        final minutes = now.hour * 60 + now.minute;
        if (minutes < rule.hour * 60 + rule.minute) continue;
        if (_state.setting(sentKey) == 'd:$dayKey') continue;
        await _state.setSetting(sentKey, 'd:$dayKey');
        if (_disposed) return;
        await _service.showAlert(
          id: customReminderNotificationId(rule.id),
          title: '芽芽记 · ${tr('{name}提醒', {'name': name})}',
          body: tr('今天的{name}还没记录，方便时补一条吧。', {'name': name}),
        );
        continue;
      }

      final last = matched.isEmpty ? null : matched.first;
      if (last == null) continue;
      final due = last.ts + rule.intervalMinutes * 60 * 1000;
      final delta = now.millisecondsSinceEpoch - due;
      // 提前 10 分钟到逾期 60 分钟内提醒一次；更早不预告，更晚不补弹。
      if (delta < -10 * 60 * 1000 || delta > 60 * 60 * 1000) continue;
      final token = 'i:$due';
      if (_state.setting(sentKey) == token) continue;
      await _state.setSetting(sentKey, token);
      if (_disposed) return;
      final gap = ((now.millisecondsSinceEpoch - last.ts) / 60000).round();
      await _service.showAlert(
        id: customReminderNotificationId(rule.id),
        title: '芽芽记 · ${tr('{name}提醒', {'name': name})}',
        body: tr('距离上次{name}已 {n} 分钟。', {'name': name, 'n': gap}),
      );
    }
  }

  String _ruleName(CustomReminder rule) {
    final base = rule.isCustomCategory
        ? (_state.customCategoryById(rule.customCategoryId)?.label ??
              tr('自定义记录'))
        : displayCategoryLabel(rule.category);
    return rule.type.isEmpty ? base : '$base · ${displayType(rule.type)}';
  }

  @override
  void dispose() {
    _disposed = true;
    _timer?.cancel();
    _timer = null;
    _service.dispose();
    super.dispose();
  }
}
