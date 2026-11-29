import 'package:flutter_test/flutter_test.dart';
import 'package:yayangji/state/app_state.dart';

import '../helpers/test_env.dart';

void main() {
  late TestEnv env;
  late DateTime now;

  setUp(() async {
    now = kTestNow;
    env = await createTestEnv(now: kTestNow, clock: () => now);
  });

  tearDown(() async {
    await env.dispose();
  });

  test('开始计时只落一条计时，不写记录；重建状态后仍在', () async {
    final before = env.state.todayEntries.length;

    final timer = await env.state.startTimer(
      category: 'sleep',
      type: '自然入睡',
    );
    expect(timer, isNotNull);
    expect(env.state.todayEntries.length, before);
    expect(env.state.runningTimers, hasLength(1));
    expect(env.state.runningTimers.single.start, kTestNow);
    expect(
      env.state.runningTimerOf('sleep')!.id,
      timer!.id,
    );

    // 模拟进程被杀后重开：同一份库上新建状态，计时还在。
    final reopened = AppState(env.db, clock: () => now);
    await reopened.load();
    expect(reopened.runningTimers, hasLength(1));
    expect(reopened.runningTimers.single.category, 'sleep');
    expect(reopened.runningTimers.single.type, '自然入睡');
    expect(reopened.runningTimers.single.start, kTestNow);
    reopened.dispose();
  });

  test('同类别重复开始沿用已有计时，不会叠加第二段', () async {
    final first = await env.state.startTimer(category: 'sleep', type: '自然入睡');
    now = now.add(const Duration(minutes: 5));
    final second = await env.state.startTimer(category: 'sleep', type: '奶睡');

    expect(second!.id, first!.id);
    expect(second.type, '自然入睡');
    expect(env.state.runningTimers, hasLength(1));
  });

  test('不同类别可以同时计时，按开始时刻升序', () async {
    await env.state.startTimer(category: 'sleep', type: '自然入睡');
    now = now.add(const Duration(minutes: 3));
    await env.state.startTimer(category: 'sun', type: '户外');
    now = now.add(const Duration(minutes: 2));
    await env.state.startTimer(category: 'care', type: '抚触');

    expect(
      env.state.runningTimers.map((t) => t.category).toList(),
      ['sleep', 'sun', 'care'],
    );
    expect(env.state.runningTimers.first.start, kTestNow);
    expect(
      env.state.runningTimers.last.start,
      kTestNow.add(const Duration(minutes: 5)),
    );
  });

  test('丢弃计时只删这一条，不动别的类别', () async {
    final sleep = await env.state.startTimer(
      category: 'sleep',
      type: '自然入睡',
    );
    await env.state.startTimer(category: 'sun', type: '户外');

    await env.state.discardTimer(sleep!.id);

    expect(env.state.runningTimers.single.category, 'sun');
    expect(env.state.runningTimerOf('sleep'), isNull);
  });

  test('保存同类别记录后只清掉该类别残留的计时', () async {
    await env.state.startTimer(category: 'sleep', type: '自然入睡');
    await env.state.startTimer(category: 'sun', type: '户外');

    await env.state.clearTimerOf('sleep');
    expect(env.state.runningTimers.single.category, 'sun');

    // 没有计时的类别调用是空操作。
    await env.state.clearTimerOf('milk');
    expect(env.state.runningTimers, hasLength(1));
  });

  test('删除自定义类别时连带清掉它的计时', () async {
    final error = await env.state.addCustomCategory(
      label: '抚触',
      icon: '🫶',
      color: 'care',
      measure: 'duration',
      unit: '分',
      step: 5,
      amount: 15,
      span: true,
      presets: const [10, 15, 20],
      home: false,
    );
    expect(error, isNull);
    final cat = env.state.customCategories.single;
    await env.state.startTimer(category: cat.key, type: '记录');
    expect(env.state.runningTimers, hasLength(1));

    await env.state.deleteCustomCategory(cat.id);
    expect(env.state.customCategories, isEmpty);
    expect(env.state.runningTimers, isEmpty);
  });

  test('亲喂换侧：各侧时长分别累计，类型跟着当前侧走', () async {
    final timer = await env.state.startTimer(category: 'milk', type: '母乳左');
    expect(timer!.side, '左');
    expect(timer.leftSec, 0);
    expect(timer.rightSec, 0);
    expect(timer.sideStartedAt, kTestNow.millisecondsSinceEpoch);

    now = kTestNow.add(const Duration(minutes: 5));
    final right = await env.state.switchTimerSide(timer.id);
    expect(right!.side, '右');
    expect(right.type, '母乳右');
    expect(right.leftSec, 300);
    expect(right.rightSec, 0);

    now = now.add(const Duration(minutes: 3));
    final back = await env.state.switchTimerSide(timer.id);
    expect(back!.side, '左');
    expect(back.type, '母乳左');
    expect(back.leftSec, 300);
    expect(back.rightSec, 180);
    expect(back.sideStartedAt, now.millisecondsSinceEpoch);

    // 重新加载后两侧累计仍在，不会只存当前侧。
    final reopened = AppState(env.db, clock: () => now);
    await reopened.load();
    final saved = reopened.runningTimers.single;
    expect(saved.leftSec, 300);
    expect(saved.rightSec, 180);
    reopened.dispose();
  });

  test('非亲喂计时没有侧别，换侧是空操作', () async {
    final timer = await env.state.startTimer(
      category: 'sleep',
      type: '自然入睡',
    );
    expect(timer!.side, isEmpty);
    now = now.add(const Duration(minutes: 10));
    final same = await env.state.switchTimerSide(timer.id);
    expect(same!.side, isEmpty);
    expect(same.leftSec, 0);
    expect(same.rightSec, 0);
    expect(same.type, '自然入睡');
  });
}
