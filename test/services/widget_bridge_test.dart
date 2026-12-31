import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yayaji/core/app_info.dart';
import 'package:yayaji/l10n/tr.dart';
import 'package:yayaji/services/widget_bridge.dart';

import '../helpers/test_env.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('yayaji/widget');
  final log = <MethodCall>[];
  String? consent = kLegalVersion;

  setUp(() {
    log.clear();
    consent = kLegalVersion;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          log.add(call);
          return true;
        });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  test('快照复用 AppState 今日统计口径，未同意隐私政策时只发空门禁', () async {
    final env = await createTestEnv();
    try {
      final bridge = WidgetBridge(
        env.state,
        channel: channel,
        consentReader: () async => consent,
        clock: () => env.state.now,
      );
      final snap = await bridge.buildSnapshot();
      final totals = env.state.todayTotals;
      expect(snap['consentAccepted'], true);
      expect(snap['feedValue'], isNotEmpty);
      expect(totals.feedCount, greaterThan(0));
      expect(snap['milestoneLabel'], isNotEmpty);

      consent = null;
      final denied = await bridge.buildSnapshot();
      expect(denied, {'consentAccepted': false});
    } finally {
      await env.dispose();
    }
  });

  test('小部件动作可切换宝宝并触发表单回调，设置封面写库', () async {
    final env = await createTestEnv();
    String? openedCategory;
    try {
      final other = env.state.babies.firstWhere(
        (b) => b.id != env.state.baby?.id,
        orElse: () => env.state.baby!,
      );
      final bridge = WidgetBridge(
        env.state,
        channel: channel,
        consentReader: () async => kLegalVersion,
        clock: () => env.state.now,
      )..onOpenRecordCategory = (c) async => openedCategory = c;

      await bridge.handleAction({
        'action': 'quick_record',
        'category': 'sleep',
        'babyId': other.id,
      });
      expect(openedCategory, 'sleep');
      if (other.id != env.state.babies.first.id) {
        expect(env.state.baby?.id, other.id);
      }

      await bridge.handleAction({
        'action': 'set_album_cover',
        'attachmentId': 'att-cover-1',
      });
      expect(env.state.settings[WidgetBridge.coverSettingKey], 'att-cover-1');
      expect(log.any((c) => c.method == 'syncSnapshot'), isTrue);
      bridge.dispose();
      expect(tr('满月'), isNotEmpty);
    } finally {
      await env.dispose();
    }
  });
}
