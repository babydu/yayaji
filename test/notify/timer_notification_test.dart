import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yayangji/services/notification_service.dart';
import 'package:yayangji/state/timer_notification_controller.dart';

import '../helpers/test_env.dart';

class FakeTimerService implements NotificationService {
  FakeTimerService({this.permission = 'granted'});

  String permission;
  int requestCalls = 0;
  final List<Map<String, Object?>> shown = [];
  final List<int> canceled = [];

  @override
  Future<String> checkPermission() async => permission;

  @override
  Future<String> requestPermission() async {
    requestCalls++;
    return permission;
  }

  @override
  Future<void> showAlert({
    required int id,
    required String title,
    required String body,
  }) async {}

  @override
  Future<void> showTimer({
    required int id,
    required String title,
    required String body,
    required int startedAt,
    required bool chronometer,
    String switchSideTimerId = '',
  }) async {
    shown.add({
      'id': id,
      'title': title,
      'body': body,
      'startedAt': startedAt,
      'chronometer': chronometer,
      'switchSideTimerId': switchSideTimerId,
    });
  }

  @override
  Future<void> cancel({required int id}) async {
    canceled.add(id);
  }

  @override
  void dispose() {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  late TestEnv env;
  late DateTime now;
  late FakeTimerService fake;
  late TimerNotificationController controller;

  setUp(() async {
    now = kTestNow;
    env = await createTestEnv(now: kTestNow, clock: () => now);
    fake = FakeTimerService();
    controller = TimerNotificationController(
      env.state,
      service: fake,
      clock: () => now,
    );
    addTearDown(controller.dispose);
    addTearDown(env.dispose);
  });

  test('没有进行中的计时就不发通知', () async {
    await controller.start();
    expect(fake.shown, isEmpty);
    expect(fake.canceled, isEmpty);
  });

  test('恢复已有的单段计时：一条常驻通知，交给系统原生走秒', () async {
    await env.state.startTimer(category: 'sleep', type: '自然入睡');
    await controller.start();
    await pumpEventQueue();

    expect(fake.shown, hasLength(1));
    final n = fake.shown.single;
    expect(n['id'], kTimerNotificationId);
    expect(n['title'], contains('睡眠'));
    expect(n['body'], contains('自然入睡'));
    expect(n['body'], contains('从 20:30 开始'));
    expect(n['chronometer'], isTrue);
    expect(n['startedAt'], kTestNow.millisecondsSinceEpoch);
    expect(n['switchSideTimerId'], '', reason: '非亲喂不该出现换侧按钮');
    // 单段靠原生走秒，30 秒节拍不会重复推同一条通知。
    await controller.sync();
    expect(fake.shown, hasLength(1));
  });

  test('单段亲喂通知带换侧按钮，收到动作后累计本侧并切到另一侧', () async {
    final timer = await env.state.startTimer(category: 'milk', type: '母乳左');
    await controller.start();
    await pumpEventQueue();
    expect(fake.shown.single['switchSideTimerId'], timer!.id);

    // 喂了 5 分钟后从通知栏点「换侧」：左 5 分、转到右侧。
    now = now.add(const Duration(minutes: 5));
    await messenger.handlePlatformMessage(
      'yayangji/timer_action',
      const StandardMethodCodec().encodeMethodCall(
        MethodCall('switchSide', {'action': 'switchSide', 'id': timer.id}),
      ),
      (_) {},
    );
    await pumpEventQueue();

    final t = env.state.runningTimers.single;
    expect(t.side, '右');
    expect(t.leftSec, 300);
    expect(t.rightSec, 0);
    // 通知标题随类型刷新，仍只有一条。
    expect(fake.shown, hasLength(2));
    expect(fake.shown.last['body'], contains('母乳右'));
    expect(fake.shown.last['switchSideTimerId'], timer.id);
  });

  test('通知动作只切单段亲喂，非亲喂计时不响应', () async {
    final timer = await env.state.startTimer(category: 'sleep', type: '自然入睡');
    await controller.start();
    await pumpEventQueue();
    final before = fake.shown.length;

    await messenger.handlePlatformMessage(
      'yayangji/timer_action',
      const StandardMethodCodec().encodeMethodCall(
        MethodCall('switchSide', {'action': 'switchSide', 'id': timer!.id}),
      ),
      (_) {},
    );
    await pumpEventQueue();

    expect(env.state.runningTimers.single.side, isEmpty);
    expect(fake.shown, hasLength(before));
  });

  test('多段并行：同一条通知按行列出类别与已走时长', () async {
    await env.state.startTimer(category: 'sleep', type: '自然入睡');
    now = now.add(const Duration(minutes: 25));
    await env.state.startTimer(category: 'sun', type: '户外');
    await controller.start();
    await pumpEventQueue();

    expect(fake.shown, hasLength(1));
    var n = fake.shown.single;
    expect(n['title'], contains('2 段计时中'));
    expect(n['body'], contains('睡眠 25 分'));
    expect(n['body'], contains('晒太阳 刚起步'));
    expect(n['chronometer'], isFalse);

    // 过 40 分钟后刷新，文本跟着重算。
    now = now.add(const Duration(minutes: 40));
    await controller.sync();
    n = fake.shown.last;
    expect(n['body'], contains('睡眠 1 小时 5 分'));
    expect(n['body'], contains('晒太阳 40 分'));
  });

  test('结束或丢弃最后一段计时后撤掉通知', () async {
    final timer = await env.state.startTimer(category: 'sleep', type: '自然入睡');
    await controller.start();
    await pumpEventQueue();
    expect(fake.canceled, isEmpty);

    await env.state.discardTimer(timer!.id);
    await pumpEventQueue();
    expect(fake.canceled, [kTimerNotificationId]);

    // 已经撤掉后不再重复 cancel。
    await controller.sync();
    expect(fake.canceled, hasLength(1));
  });

  test('权限被拒时照常尝试展示，但控制器从不申请权限', () async {
    fake.permission = 'denied';
    await env.state.startTimer(category: 'sleep', type: '自然入睡');

    await controller.start();
    await pumpEventQueue();
    await controller.sync();

    expect(fake.requestCalls, 0, reason: '启动与恢复计时都不能弹权限窗');
    expect(fake.shown, hasLength(1), reason: '应用内计时照常，通知交给系统静默失败');
  });

  test('权限授予后强制补发，不因计时未变化而被去重跳过', () async {
    fake.permission = 'denied';
    final source = ChangeNotifier();
    addTearDown(source.dispose);
    await env.state.startTimer(category: 'sleep', type: '自然入睡');
    await controller.start(permissionSource: source);
    await pumpEventQueue();
    expect(fake.shown, hasLength(1));

    fake.permission = 'granted';
    source.notifyListeners();
    await pumpEventQueue();
    expect(fake.shown, hasLength(2));
    expect(fake.shown.last['id'], kTimerNotificationId);
  });
}
