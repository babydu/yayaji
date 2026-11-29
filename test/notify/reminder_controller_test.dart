import 'package:flutter_test/flutter_test.dart';
import 'package:yayangji/core/time/day_window.dart';
import 'package:yayangji/data/categories.dart';
import 'package:yayangji/services/notification_service.dart';
import 'package:yayangji/state/reminder_controller.dart';

import '../helpers/test_env.dart';

class FakeNotificationService implements NotificationService {
  FakeNotificationService({this.permission = 'denied'});

  String permission;
  int requestCalls = 0;
  final List<int> alerts = [];
  final List<String> alertBodies = [];

  @override
  Future<String> checkPermission() async => permission;

  @override
  Future<String> requestPermission() async {
    requestCalls++;
    permission = 'granted';
    return permission;
  }

  @override
  Future<void> showAlert({
    required int id,
    required String title,
    required String body,
  }) async {
    alerts.add(id);
    alertBodies.add(body);
  }

  @override
  Future<void> showTimer({
    required int id,
    required String title,
    required String body,
    required int startedAt,
    required bool chronometer,
    String switchSideTimerId = '',
  }) async {}

  @override
  Future<void> cancel({required int id}) async {}

  @override
  void dispose() {}
}

void main() {
  test('自动路径只读检查权限，绝不主动拉起授权弹窗', () async {
    final env = await createTestEnv();
    addTearDown(env.dispose);
    final fake = FakeNotificationService();
    final controller = ReminderController(env.state, service: fake);
    addTearDown(controller.dispose);

    await controller.start();
    await controller.tick();
    await controller.onResume();
    await controller.refreshPermission();
    await pumpEventQueue();
    expect(fake.requestCalls, 0, reason: '启动 / 回前台 / 定时刷新都不能申请权限');
    expect(controller.permissionGranted, isFalse);

    // 只有设置页按钮点击才允许申请。
    await controller.requestPermission();
    expect(fake.requestCalls, 1);
    expect(controller.permissionGranted, isTrue);
  });

  test('用户拒绝通知权限：不发通知，但记录照常', () async {
    final env = await createTestEnv();
    addTearDown(env.dispose);
    final state = env.state;
    await state.setSetting('vaxNotify', '0');
    final fake = FakeNotificationService();
    final controller = ReminderController(state, service: fake);
    addTearDown(controller.dispose);

    final before = state.totalEntries;
    await controller.start();
    await controller.tick();
    await pumpEventQueue();

    expect(fake.alerts, isEmpty);

    final entry = await state.quickAdd(kCategories['milk']!);
    expect(entry.category, 'milk');
    expect(state.totalEntries, before + 1, reason: '记录不受通知权限影响');
  });

  test('夜间静默只拦提醒，关掉静默后同一时间点会推', () async {
    final env = await createTestEnv();
    addTearDown(env.dispose);
    final state = env.state;
    await state.setSetting('vaxNotify', '0');

    // 让最近一顿奶正好到时间：22:55 该喂，23:00 检查。
    final at = DateTime(2026, 3, 18, 20, 25);
    await env.db.db.insert('entries', {
      'id': 'feed-due-1',
      'baby_id': state.baby!.id,
      'category': 'milk',
      'type': '配方奶',
      'type_kind': 'bottle',
      'amount': 110.0,
      'unit': 'ml',
      'ts': at.millisecondsSinceEpoch,
      'day_key': parentingDayKey(at),
      'created_at': at.millisecondsSinceEpoch,
      'updated_at': at.millisecondsSinceEpoch,
    });
    await state.load();

    final night = DateTime(2026, 3, 18, 23, 0);
    final fake = FakeNotificationService(permission: 'granted');
    final controller = ReminderController(
      state,
      service: fake,
      clock: () => night,
    );
    addTearDown(controller.dispose);

    await controller.start();
    await controller.tick();
    expect(fake.alerts, isEmpty, reason: '22:00–06:00 之间不推提醒');

    // 关掉静默后同样的时间点会推。
    await state.setSetting('quietOn', '0');
    await controller.tick();
    expect(fake.alerts, contains(kFeedNotificationId));
  });
}
