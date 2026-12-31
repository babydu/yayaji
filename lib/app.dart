import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'core/theme/tokens.dart';
import 'core/theme/yaya_theme.dart';
import 'features/shell/home_shell.dart';
import 'features/record/record_sheet.dart';
import 'features/growth/growth_peek.dart';
import 'services/widget_bridge.dart';
import 'l10n/app_lang.dart';
import 'l10n/tr.dart';
import 'state/app_scope.dart';
import 'state/app_state.dart';
import 'state/reminder_controller.dart';
import 'state/timer_notification_controller.dart';

class YayaApp extends StatefulWidget {
  const YayaApp({
    super.key,
    required this.state,
    this.reminders,
    this.timers,
    this.widgets,
  });

  final AppState state;

  /// 通知调度器。测试环境不注入，界面仍可改开关但不做系统调用。
  final ReminderController? reminders;

  /// 计时中的常驻通知；与 [reminders] 共用通知权限，但从不主动申请。
  final TimerNotificationController? timers;

  /// 桌面小部件桥；为空时仅普通启动。
  final WidgetBridge? widgets;

  @override
  State<YayaApp> createState() => _YayaAppState();
}

class _YayaAppState extends State<YayaApp> with WidgetsBindingObserver {
  Timer? _dayTicker;
  final GlobalKey<NavigatorState> _navigatorKey = GlobalKey<NavigatorState>();
  final GlobalKey _shellKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    final reminders = widget.reminders;
    if (reminders != null) {
      unawaited(reminders.start());
    }
    unawaited(widget.timers?.start(permissionSource: reminders));
    // 应用长时间停在前台时也会跨过换日；每分钟看一眼，换天才整库重读。
    _dayTicker = Timer.periodic(
      const Duration(minutes: 1),
      (_) => unawaited(_onMinuteTick()),
    );
    final widgets = widget.widgets;
    if (widgets != null) {
      widgets.navigatorKey = _navigatorKey;
      widgets.onOpenRecordCategory = _openWidgetCategory;
      widgets.onOpenAlbum = _openWidgetAlbum;
      unawaited(widgets.start());
    }
  }

  @override
  void dispose() {
    _dayTicker?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    widget.widgets?.dispose();
    widget.timers?.dispose();
    widget.reminders?.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      // 后台过夜再回来时，昨天的记录不能继续当今天显示。
      unawaited(_onResumeSync());
      unawaited(widget.reminders?.onResume());
      // 从通知动作回到前台时，补取一次原生暂存的「换侧」。
      unawaited(widget.timers?.pullPendingAction());
      unawaited(widget.timers?.sync(force: true));
    }
  }

  Future<void> _onMinuteTick() async {
    await widget.state.reloadIfDayChanged();
    await widget.widgets?.sync();
  }

  Future<void> _onResumeSync() async {
    await widget.state.reloadIfDayChanged();
    await widget.widgets?.sync(force: true);
    await widget.widgets?.pullPendingAction();
  }

  Future<void> _openWidgetCategory(String category) async {
    // 等首帧与跨宝宝切换完成后再弹表单。
    await WidgetsBinding.instance.endOfFrame;
    if (!mounted) return;
    // AppScope 挂在 MaterialApp.home 下，必须取 HomeShell 内部的 context。
    final shellContext = _shellKey.currentContext;
    if (shellContext == null || !shellContext.mounted) return;
    await openRecordSheet(shellContext, category: category);
  }

  Future<void> _openWidgetAlbum() async {
    await WidgetsBinding.instance.endOfFrame;
    if (!mounted) return;
    final navContext = _shellKey.currentContext;
    if (navContext == null || !navContext.mounted) return;
    final photos = await widget.state.babyPhotos();
    if (!navContext.mounted) return;
    await showGrowthAlbum(
      navContext,
      photos: photos,
      store: widget.state.attachmentStore,
    );
  }

  @override
  void didChangePlatformBrightness() {
    if (widget.state.themeChoice == 'auto') {
      setState(() {});
    }
  }

  @override
  Widget build(BuildContext context) {
    final brightness =
        WidgetsBinding.instance.platformDispatcher.platformBrightness;
    final tokens = AppTokens.resolve(widget.state.themeChoice, brightness);
    final overlayStyle = tokens.isDark
        ? SystemUiOverlayStyle.light
        : SystemUiOverlayStyle.dark;

    return ListenableBuilder(
      listenable: widget.state,
      builder: (context, _) {
        final resolved = AppTokens.resolve(
          widget.state.themeChoice,
          brightness,
        );
        // 每次构建先把语言写进全局，纯函数（统计、分享、通知）随之生效。
        final lang = widget.state.lang;
        setAppLang(lang);
        final followsSystem = widget.state.langSetting == AppLangSetting.system;
        return AnnotatedRegion<SystemUiOverlayStyle>(
          value: overlayStyle.copyWith(
            statusBarColor: Colors.transparent,
            statusBarIconBrightness: resolved.isDark
                ? Brightness.light
                : Brightness.dark,
            statusBarBrightness: resolved.isDark
                ? Brightness.dark
                : Brightness.light,
            systemNavigationBarColor: resolved.surface,
            systemNavigationBarIconBrightness: resolved.isDark
                ? Brightness.light
                : Brightness.dark,
          ),
          child: MaterialApp(
            navigatorKey: _navigatorKey,
            title: '芽芽记',
            debugShowCheckedModeBanner: false,
            locale: followsSystem ? null : lang.locale,
            supportedLocales: AppLangSetting.supportedLocales,
            localizationsDelegates: const [
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            theme: buildYayaTheme(resolved),
            themeAnimationDuration: const Duration(milliseconds: 180),
            home: AppScope(
              state: widget.state,
              reminders: widget.reminders,
              widgets: widget.widgets,
              child: HomeShell(key: _shellKey),
            ),
          ),
        );
      },
    );
  }
}
