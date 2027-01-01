import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../core/app_info.dart';
import '../core/consent_store.dart';
import '../core/time/day_window.dart';
import '../core/widget/widget_milestones.dart';
import '../data/models/baby_photo.dart';
import '../l10n/formats.dart';
import '../l10n/names.dart';
import '../l10n/tr.dart';
import '../state/app_state.dart';

/// 桌面小部件桥（P0 底座）。
///
/// 职责边界：
/// - Dart 只读业务库与本地设置，把「当前宝宝 + 今日统计 + 年龄/倒计时文案
///   + 相册封面路径」算成只读快照写给原生 `WidgetSnapshotStore`；
/// - 原生小部件只读 SharedPreferences 渲染，从不跨进程连 sqflite；
/// - 点击动作通过统一 `widgetAction` / `takePendingWidgetAction` 回到 Dart，
///   冷启动未就绪时由原生暂存，Dart `widgetReady` 后补发；
/// - 未同意隐私政策时下发空快照（`consentAccepted: false`），原生清空已缓存的
///   昵称、统计与封面路径，桌面只显示「打开芽芽记完成初始化」。
class WidgetBridge {
  WidgetBridge(
    this._state, {
    MethodChannel? channel,
    Future<String?> Function()? consentReader,
    DateTime Function()? clock,
    this.navigatorKey,
  }) : _channel = channel ?? const MethodChannel('yayaji/widget'),
       _consentReader = consentReader ?? ConsentStore().readAcceptedVersion,
       _clock = clock ?? (() => _state.now);

  /// 原生 Provider 类型，与 Android 端常量一一对应。
  static const String typeQuick = 'quick';
  static const String typeAge = 'age';
  static const String typeAlbum = 'album';

  /// 相册封面在用户设置里的 key（值为附件 id）。
  static const String coverSettingKey = 'widgetAlbumCoverId';

  final AppState _state;
  final MethodChannel _channel;
  final Future<String?> Function() _consentReader;
  final DateTime Function() _clock;
  GlobalKey<NavigatorState>? navigatorKey;

  /// 请求回到「今日」页的计数信号（HomeShell 监听）。
  final ValueNotifier<int> homeTabSignal = ValueNotifier<int>(0);

  Timer? _debounce;
  bool _disposed = false;
  bool _started = false;
  bool _syncing = false;
  bool _dirtyAgain = false;
  String _lastPayloadKey = '';

  Future<void> start() async {
    if (_disposed || _started) return;
    _started = true;
    _state.addListener(_onStateChange);
    _channel.setMethodCallHandler(_onMethodCall);
    try {
      await _channel.invokeMethod<void>('widgetReady');
    } on MissingPluginException {
      // 测试 / 非 Android 环境无原生实现。
    } on PlatformException {
      // 原生桥异常不影响主应用。
    }
    await pullPendingAction();
    await sync(force: true);
  }

  void _onStateChange() {
    if (_disposed) return;
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 400), () {
      unawaited(sync());
    });
  }

  Future<dynamic> _onMethodCall(MethodCall call) async {
    if (call.method == 'widgetAction') {
      unawaited(handleAction(call.arguments));
    }
    return null;
  }

  /// 应用回到前台 / 跨天 / 手动同步时调用；签名未变时跳过原生刷新。
  Future<void> sync({bool force = false}) async {
    if (_disposed) return;
    if (_syncing) {
      _dirtyAgain = true;
      return;
    }
    _syncing = true;
    try {
      do {
        _dirtyAgain = false;
        final payload = await buildSnapshot();
        final signature = payload.entries
            .map((e) => '${e.key}=${e.value}')
            .join('|');
        if (!force && signature == _lastPayloadKey) break;
        _lastPayloadKey = signature;
        try {
          await _channel.invokeMethod<void>('syncSnapshot', payload);
        } on MissingPluginException {
          // 测试 / 非 Android 环境。
        } on PlatformException {
          // 快照失败不阻断业务。
        }
      } while (_dirtyAgain && !_disposed);
    } finally {
      _syncing = false;
    }
  }

  /// 生成只读快照。公开给单元测试校验统计口径、隐私门禁与纪念文案。
  Future<Map<String, Object>> buildSnapshot() async {
    final accepted = await _consentReader() == kLegalVersion;
    if (!accepted || !_state.loaded) {
      return const {'consentAccepted': false};
    }

    final now = _clock();
    final baby = _state.baby;
    final totals = _state.todayTotals;
    final lang = kAppLang.code;
    final payload = <String, Object>{
      'consentAccepted': true,
      'langCode': lang,
      'dayKey': _state.todayKey,
      'dayStartMin': _state.dayStartMinutes,
      'babyId': baby?.id ?? '',
      'babyName': baby?.name ?? '',
      'birth': baby?.birth ?? '',
      'dueDate': baby?.dueDate ?? '',
      'feedLabel': displayCategoryLabel('milk'),
      'feedValue': fmtCount(totals.feedCount),
      'sleepLabel': displayCategoryLabel('sleep'),
      'sleepValue': fmtDuration(totals.sleepMin),
      'diaperLabel': displayCategoryLabel('diaper'),
      'diaperValue': fmtCount(totals.diaperCount),
      'openLabel': tr('打开'),
      'moreLabel': tr('更多'),
    };

    // 年龄 / 纪念日 / 预产期倒计时。
    final birth = baby?.birth ?? '';
    final dueDate = baby?.dueDate ?? '';
    final b = parseDayKey(birth);
    final today = DateTime(now.year, now.month, now.day);
    var ageTitle = '';
    var milestoneLabel = '';
    var milestoneDays = 0;
    var milestoneDaysText = '';
    if (b != null && !today.isBefore(b)) {
      final days = today.difference(b).inDays;
      ageTitle = _ageText(b, today, days);
      final ms = nextWidgetMilestone(birth, now);
      if (ms != null) {
        milestoneLabel = tr(ms.labelKey, ms.labelArgs);
        milestoneDays = ms.daysLeft;
        milestoneDaysText = _daysLeftText(ms.daysLeft);
      }
    } else {
      final due = parseDayKey(dueDate);
      if (due != null && !today.isAfter(due)) {
        ageTitle = tr('未出生');
        milestoneLabel = tr('预产期');
        milestoneDays = due.difference(today).inDays;
        milestoneDaysText = _daysLeftText(milestoneDays);
      }
    }
    payload['ageTitle'] = ageTitle;
    payload['milestoneLabel'] = milestoneLabel;
    payload['milestoneDays'] = milestoneDays;
    payload['milestoneDaysText'] = milestoneDaysText;

    // 相册封面卡片：默认最新一张，可在全屏看照片时自选封面。
    String coverPath = '';
    var photoCount = 0;
    try {
      final photos = await _state.babyPhotos();
      photoCount = photos.length;
      coverPath = _pickCover(
        photos,
        baby == null ? '' : _state.settings[WidgetBridge.coverSettingKey] ?? '',
      );
    } on Exception {
      // 附件读取失败时显示无照片占位。
    }
    payload['photoCount'] = photoCount;
    payload['albumCoverPath'] = coverPath;
    payload['albumCountText'] = photoCount == 0
        ? tr('暂无照片')
        : trn(photoCount, '共 1 张照片', '共 {n} 张照片');
    return payload;
  }

  String _pickCover(List<BabyPhoto> photos, String preferredId) {
    if (photos.isEmpty) return '';
    var chosen = photos.first;
    if (preferredId.isNotEmpty) {
      for (final p in photos) {
        if (p.attachment.id == preferredId) {
          chosen = p;
          break;
        }
      }
    }
    final store = _state.attachmentStore;
    final rel = chosen.attachment.thumbPath.isNotEmpty
        ? chosen.attachment.thumbPath
        : chosen.attachment.path;
    return store.absolutePathSync(rel);
  }

  String _ageText(DateTime birth, DateTime today, int days) {
    var years = today.year - birth.year;
    var months = today.month - birth.month;
    var remDays = today.day - birth.day;
    if (remDays < 0) {
      months -= 1;
      final prevMonthLast = DateTime(today.year, today.month, 0).day;
      remDays += prevMonthLast;
    }
    if (months < 0) {
      years -= 1;
      months += 12;
    }
    if (years > 0) {
      return remDays > 0 || months == 0
          ? tr('{y} 岁 {m} 个月 {d} 天', {'y': years, 'm': months, 'd': remDays})
          : tr('{y} 岁 {m} 个月', {'y': years, 'm': months});
    }
    return tr('出生 {n} 天', {'n': days});
  }

  String _daysLeftText(int days) =>
      days <= 0 ? tr('就在今天') : tr('还有 {n} 天', {'n': days});

  /// 拉取原生在 Dart 未就绪时暂存的点击动作。
  Future<void> pullPendingAction() async {
    if (_disposed) return;
    try {
      while (!_disposed) {
        final pending = await _channel.invokeMethod<dynamic>(
          'takePendingWidgetAction',
        );
        if (pending == null) break;
        unawaited(handleAction(pending));
      }
    } on MissingPluginException {
      // 非 Android。
    } on PlatformException {
      // 忽略。
    }
  }

  Future<void> _actionChain = Future<void>.value();

  /// 执行小部件动作：串行排队避免冷启动连点同时弹多个表单；内部兜底异常，
  /// 避免 MethodChannel 回调 error 导致原生反复重放坏动作。
  Future<void> handleAction(Object? args) {
    final next = _actionChain.then((_) => _handleActionSafely(args));
    _actionChain = next.catchError((_) {});
    return next;
  }

  Future<void> _handleActionSafely(Object? args) async {
    try {
      await _handleAction(args);
    } on Object catch (e, st) {
      debugPrint('Widget action failed: $e\n$st');
    }
  }

  Future<void> _handleAction(Object? args) async {
    if (_disposed || args is! Map) return;
    final action = '${args['action'] ?? ''}';
    if (action.isEmpty) return;

    final category = '${args['category'] ?? ''}';
    final widgetBabyId = '${args['babyId'] ?? ''}';
    if (widgetBabyId.isNotEmpty &&
        widgetBabyId != _state.baby?.id &&
        _state.babies.any((b) => b.id == widgetBabyId)) {
      await _state.switchBaby(widgetBabyId);
    }

    final nav = navigatorKey?.currentState;
    switch (action) {
      case 'quick_record':
        if (category.isEmpty || _state.baby == null) return;
        await openWidgetRecordCategory(category);
        return;
      case 'open_today':
      case 'open_age':
      case 'open_app':
      case 'open_album':
        homeTabSignal.value++;
        nav?.popUntil((route) => route.isFirst);
        if (action == 'open_album') {
          await openWidgetAlbum();
        }
        return;
      case 'set_album_cover':
        final attachmentId = '${args['attachmentId'] ?? ''}';
        if (attachmentId.isNotEmpty) {
          await _state.setSetting(WidgetBridge.coverSettingKey, attachmentId);
          await sync(force: true);
        }
        return;
    }
  }

  /// 由 YayaApp 注入页面内回调，避免 service 反向 import 页面造成环。
  Future<void> Function(String category)? onOpenRecordCategory;
  Future<void> Function()? onOpenAlbum;

  Future<void> openWidgetRecordCategory(String category) async {
    if (onOpenRecordCategory != null) {
      await onOpenRecordCategory!(category);
    }
  }

  Future<void> openWidgetAlbum() async {
    if (onOpenAlbum != null) await onOpenAlbum!();
  }

  /// App 内引导添加到桌面（Android 8+ requestPinAppWidget）。
  Future<bool> requestPinWidget(String type) async {
    try {
      return await _channel.invokeMethod<bool>('requestPinWidget', {
            'type': type,
          }) ??
          false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  void dispose() {
    _disposed = true;
    _debounce?.cancel();
    _state.removeListener(_onStateChange);
    _channel.setMethodCallHandler(null);
    homeTabSignal.dispose();
  }
}
