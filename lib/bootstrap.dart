import 'package:flutter/material.dart';

import 'app.dart';
import 'core/app_info.dart';
import 'core/consent_store.dart';
import 'core/theme/tokens.dart';
import 'core/theme/yaya_theme.dart';
import 'data/db/app_database.dart';
import 'features/consent/consent_page.dart';
import 'l10n/tr.dart';
import 'state/app_state.dart';
import 'state/reminder_controller.dart';
import 'state/timer_notification_controller.dart';
import 'services/widget_bridge.dart';

/// 启动入口：先确认隐私同意，再初始化数据库与全局状态。
///
/// 顺序是有意为之——未同意前不打开数据库、不创建任何插件控制器，
/// 因此也不会读取相册或申请通知权限。
class BootstrapApp extends StatefulWidget {
  const BootstrapApp({super.key, this.consent});

  /// 测试可注入临时目录；正式运行时写到应用私有目录。
  final ConsentStore? consent;

  @override
  State<BootstrapApp> createState() => _BootstrapAppState();
}

enum _Phase { checking, consent, loading, ready, failed }

class _BootstrapAppState extends State<BootstrapApp> {
  late final ConsentStore _consent = widget.consent ?? ConsentStore();

  _Phase _phase = _Phase.checking;
  AppState? _state;
  ReminderController? _reminders;
  TimerNotificationController? _timers;
  WidgetBridge? _widgets;
  Object? _error;

  @override
  void initState() {
    super.initState();
    _checkConsent();
  }

  Future<void> _checkConsent() async {
    final accepted = await _consent.readAcceptedVersion();
    if (!mounted) return;
    if (accepted == kLegalVersion) {
      await _boot();
    } else {
      setState(() => _phase = _Phase.consent);
    }
  }

  Future<void> _acceptConsent() async {
    await _consent.accept(kLegalVersion);
    if (!mounted) return;
    setState(() => _phase = _Phase.loading);
    await _boot();
  }

  Future<void> _boot() async {
    try {
      final database = await AppDatabase.open();
      final state = AppState(database);
      await state.load();
      if (!mounted) return;
      setState(() {
        _state = state;
        _reminders = ReminderController(state);
        _timers = TimerNotificationController(state);
        _widgets = WidgetBridge(state);
        _phase = _Phase.ready;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e;
        _phase = _Phase.failed;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    switch (_phase) {
      case _Phase.ready:
        return YayaApp(
          state: _state!,
          reminders: _reminders,
          timers: _timers,
          widgets: _widgets,
        );
      case _Phase.consent:
        return _shell(ConsentPage(onAccept: _acceptConsent, onExit: exitApp));
      case _Phase.failed:
        return _shell(Scaffold(body: _failed()));
      case _Phase.checking:
      case _Phase.loading:
        return _shell(
          const Scaffold(body: Center(child: CircularProgressIndicator())),
        );
    }
  }

  Widget _shell(Widget home) {
    return MaterialApp(
      title: kAppName,
      debugShowCheckedModeBanner: false,
      theme: buildYayaTheme(AppTokens.sand),
      home: home,
    );
  }

  Widget _failed() {
    final t = AppTokens.sand;
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            tr('本地数据库打开失败'),
            textAlign: TextAlign.center,
            style: YayaText.display(t, 17),
          ),
          const SizedBox(height: 8),
          Text(
            '$_error',
            textAlign: TextAlign.center,
            style: YayaText.body(t, 11.5, color: t.muted, height: 1.5),
          ),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: () {
              setState(() => _phase = _Phase.loading);
              _boot();
            },
            child: Text(tr('重试')),
          ),
        ],
      ),
    );
  }
}
