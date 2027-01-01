import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yayaji/app.dart';
import 'package:yayaji/core/app_info.dart';
import 'package:yayaji/services/widget_bridge.dart';

import '../helpers/test_env.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('yayaji/widget');
  Map<String, Object?>? pending;
  late TestEnv env;

  setUp(() async {
    env = await createTestEnv();
    pending = {'action': 'quick_record', 'category': 'milk'};
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          switch (call.method) {
            case 'takePendingWidgetAction':
              final p = pending;
              pending = null;
              return p;
            default:
              return true;
          }
        });
  });

  tearDown(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
    await Future<void>.delayed(const Duration(milliseconds: 80));
    await env.dispose();
  });

  testWidgets('冷启动暂存的小部件动作在 Dart 就绪后弹出对应记录表单且只弹一次', (tester) async {
    final bridge = WidgetBridge(
      env.state,
      channel: channel,
      consentReader: () async => kLegalVersion,
      clock: () => env.state.now,
    );
    try {
      await tester.pumpWidget(YayaApp(state: env.state, widgets: bridge));
      await tester.pump(const Duration(seconds: 1));
      await tester.pump(const Duration(seconds: 1));

      expect(find.byType(BottomSheet), findsOneWidget);
      expect(pending, isNull);

      // 再触发一次 resumed 拉取，不会重复弹出第二个表单。
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pump(const Duration(seconds: 1));
      expect(find.byType(BottomSheet), findsOneWidget);
    } finally {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 300));
    }
  });
}
