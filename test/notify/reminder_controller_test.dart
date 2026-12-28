import 'package:flutter_test/flutter_test.dart';
import 'package:yayaji/core/notify/custom_reminder.dart';
import 'package:yayaji/core/time/day_window.dart';
import 'package:yayaji/data/categories.dart';
import 'package:yayaji/services/notification_service.dart';
import 'package:yayaji/state/reminder_controller.dart';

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

  test('自定义间隔提醒：到点只推一次，记录后重新计时', () async {
    final env = await createTestEnv();
    addTearDown(env.dispose);
    final state = env.state;
    await state.setSetting('quietOn', '0');
    await state.setSetting('feedRemindOn', '0');
    await state.setSetting('medRemindOn', '0');
    await state.setSetting('vaxNotify', '0');

    final first = DateTime(2026, 3, 18, 10, 0);
    Future<void> addPump(DateTime at) async {
      await env.db.db.insert('entries', {
        'id': 'pump-${at.millisecondsSinceEpoch}',
        'baby_id': state.baby!.id,
        'category': 'pump',
        'type': '吸奶双侧',
        'type_kind': 'pump',
        'amount': 120.0,
        'unit': 'ml',
        'ts': at.millisecondsSinceEpoch,
        'day_key': parentingDayKey(at),
        'created_at': at.millisecondsSinceEpoch,
        'updated_at': at.millisecondsSinceEpoch,
      });
    }

    await addPump(first);
    await state.load();
    var now = DateTime(2026, 3, 18, 12, 35);
    final fake = FakeNotificationService(permission: 'granted');
    final controller = ReminderController(
      state,
      service: fake,
      clock: () => now,
    );
    addTearDown(controller.dispose);
    await state.saveCustomReminder(
      const CustomReminder(
        id: 'r-interval',
        category: 'pump',
        intervalMinutes: 150,
      ),
    );

    await controller.start();
    expect(fake.alerts.length, 1, reason: '10:00 + 150 分钟，12:35 应提醒');
    await controller.tick();
    expect(fake.alerts.length, 1, reason: '同一个 due 只提醒一次');

    await addPump(DateTime(2026, 3, 18, 12, 40));
    await state.load();
    now = DateTime(2026, 3, 18, 15, 10);
    await controller.tick();
    expect(fake.alerts.length, 2, reason: '新记录把 due 推到 15:10');
  });

  test('自定义每天提醒：按天去重，并尊重星期设置', () async {
    final env = await createTestEnv();
    addTearDown(env.dispose);
    final state = env.state;
    await state.setSetting('quietOn', '0');
    await state.setSetting('feedRemindOn', '0');
    await state.setSetting('medRemindOn', '0');
    await state.setSetting('vaxNotify', '0');

    var now = DateTime(2026, 3, 18, 20, 5); // 周三
    final fake = FakeNotificationService(permission: 'granted');
    final controller = ReminderController(
      state,
      service: fake,
      clock: () => now,
    );
    addTearDown(controller.dispose);
    await state.saveCustomReminder(
      const CustomReminder(
        id: 'r-daily',
        category: 'pump',
        trigger: ReminderTrigger.daily,
        hour: 20,
        weekdays: {3},
      ),
    );

    await controller.start();
    expect(fake.alerts.length, 1);
    await controller.tick();
    expect(fake.alerts.length, 1, reason: '同一天不漏推也不重推');

    now = DateTime(2026, 3, 19, 20, 5); // 周四不在重复日
    await controller.tick();
    expect(fake.alerts.length, 1);

    await state.saveCustomReminder(
      state.customReminders.first.copyWith(weekdays: const <int>{}),
    );
    await controller.tick();
    expect(fake.alerts.length, 2, reason: '改成每天后，周四应提醒');
  });

  test('自定义提醒通知 id 与规则 id 绑定，不受启停和排序影响', () {
    const a = 'r-daily';
    const b = 'r-interval';
    expect(customReminderNotificationId(a), customReminderNotificationId(a));
    expect(
      customReminderNotificationId(a),
      isNot(customReminderNotificationId(b)),
    );
    expect(
      customReminderNotificationId(a),
      greaterThanOrEqualTo(kCustomReminderIdBase),
    );
    expect(
      customReminderNotificationId(a),
      lessThan(kCustomReminderIdBase + kCustomReminderIdSpan),
    );
    expect(
      customReminderNotificationId('x'),
      isNot(customReminderNotificationId('y')),
    );
  });

  test('12 条真实格式的规则 id 通知 id 两两不碰撞', () {
    final ids = [
      for (var i = 0; i < 12; i++)
        'r${1760000000000 + i * 7919}${String.fromCharCodes([97 + i % 26, 97 + (i * 7) % 26])}',
    ];
    final notificationIds = ids.map(customReminderNotificationId).toSet();
    expect(notificationIds.length, ids.length);
  });
}
