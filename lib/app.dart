import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'core/theme/tokens.dart';
import 'core/theme/yaya_theme.dart';
import 'features/shell/home_shell.dart';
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
  });

  final AppState state;

  /// 通知调度器。测试环境不注入，界面仍可改开关但不做系统调用。
  final ReminderController? reminders;

  /// 计时中的常驻通知；与 [reminders] 共用通知权限，但从不主动申请。
  final TimerNotificationController? timers;

  @override
  State<YayaApp> createState() => _YayaAppState();
}

class _YayaAppState extends State<YayaApp> with WidgetsBindingObserver {
  Timer? _dayTicker;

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
      (_) => unawaited(widget.state.reloadIfDayChanged()),
    );
  }

  @override
  void dispose() {
    _dayTicker?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    widget.timers?.dispose();
    widget.reminders?.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      // 后台过夜再回来时，昨天的记录不能继续当今天显示。
      unawaited(widget.state.reloadIfDayChanged());
      unawaited(widget.reminders?.onResume());
      // 从通知动作回到前台时，补取一次原生暂存的「换侧」。
      unawaited(widget.timers?.pullPendingAction());
      unawaited(widget.timers?.sync(force: true));
    }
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
        final resolved =
            AppTokens.resolve(widget.state.themeChoice, brightness);
        // 每次构建先把语言写进全局，纯函数（统计、分享、通知）随之生效。
        final lang = widget.state.lang;
        setAppLang(lang);
        final followsSystem =
            widget.state.langSetting == AppLangSetting.system;
        return AnnotatedRegion<SystemUiOverlayStyle>(
          value: overlayStyle.copyWith(
            statusBarColor: Colors.transparent,
            statusBarIconBrightness:
                resolved.isDark ? Brightness.light : Brightness.dark,
            statusBarBrightness:
                resolved.isDark ? Brightness.dark : Brightness.light,
            systemNavigationBarColor: resolved.surface,
            systemNavigationBarIconBrightness:
                resolved.isDark ? Brightness.light : Brightness.dark,
          ),
          child: MaterialApp(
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
              child: const HomeShell(),
            ),
          ),
        );
      },
    );
  }
}
