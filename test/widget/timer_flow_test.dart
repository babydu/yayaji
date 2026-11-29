import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yayangji/app.dart';
import 'package:yayangji/services/notification_service.dart';
import 'package:yayangji/state/reminder_controller.dart';

import '../helpers/test_env.dart';

class _FakeNotif implements NotificationService {
  String permission = 'denied';
  int requestCalls = 0;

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
  }) async {}

  @override
  Future<void> cancel({required int id}) async {}

  @override
  void dispose() {}
}

void main() {
  late TestEnv env;
  late DateTime now;

  setUp(() async {
    now = kTestNow;
    env = await createTestEnv(now: kTestNow, clock: () => now);
  });

  tearDown(() async {
    await Future<void>.delayed(const Duration(milliseconds: 120));
    await env.dispose();
  });

  Future<void> bootWith(
    WidgetTester tester,
    ReminderController? reminders,
  ) async {
    tester.view.physicalSize = const Size(390, 1600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(YayaApp(state: env.state, reminders: reminders));
    await tester.pumpAndSettle();
  }

  Future<void> boot(WidgetTester tester) => bootWith(tester, null);

  Future<void> openPicker(WidgetTester tester) async {
    await tester.tap(find.bySemanticsLabel('新建记录'));
    await tester.pumpAndSettle();
  }

  Future<void> openForm(WidgetTester tester, String key) async {
    await openPicker(tester);
    await tester.tap(find.byKey(ValueKey('cat-tile-$key')));
    await tester.pumpAndSettle();
  }

  /// 点击会触发 sqflite 写库，必须在真实异步里推进。
  Future<void> tapDb(WidgetTester tester, Finder finder) async {
    await tester.runAsync(() async {
      await tester.tap(finder);
      await Future<void>.delayed(const Duration(milliseconds: 900));
    });
    await tester.pumpAndSettle();
  }

  Future<void> closeToasts(WidgetTester tester) async {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(seconds: 5)),
    );
    await tester.pumpAndSettle();
    // 计时条里有 1 秒周期 Timer，卸载整棵树才会被取消。
    await tester.pumpWidget(const SizedBox.shrink());
  }

  testWidgets('计时入口在时段表单里，面板只保留类别网格与排序', (tester) async {
    await boot(tester);
    await openPicker(tester);
    expect(find.text('全部类别'), findsOneWidget);
    expect(find.text('排序'), findsOneWidget);
    expect(find.byKey(const ValueKey('cat-tile-tooth')), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('cat-tile-sleep')));
    await tester.pumpAndSettle();
    expect(find.text('现在开始计时'), findsOneWidget);
    expect(find.textContaining('也可以直接手动填写'), findsOneWidget);
  });

  testWidgets('时段记录：先开始计时，结束后自动得到起止与时长', (tester) async {
    final before = env.state.todayEntries
        .where((e) => e.category == 'sleep')
        .length;
    await boot(tester);

    await openForm(tester, 'sleep');
    await tester.runAsync(() async {
      await tester.tap(find.byKey(const ValueKey('span-start-timer')));
      await Future<void>.delayed(const Duration(milliseconds: 600));
    });
    await tester.pumpAndSettle();

    // 表单已关闭，首页顶部出现计时条。
    expect(find.text('现在开始计时'), findsNothing);
    final bar = find.byKey(const ValueKey('running-timers-bar'));
    expect(bar, findsOneWidget);
    expect(env.state.runningTimers, hasLength(1));
    final timer = env.state.runningTimers.single;
    expect(timer.category, 'sleep');
    expect(
      find.descendant(of: bar, matching: find.textContaining(timer.type)),
      findsOneWidget,
    );

    // 过 25 分钟后点「结束」：计时条把起止带进表单。
    now = now.add(const Duration(minutes: 25));
    await tester.pump(const Duration(seconds: 1));
    expect(
      find.descendant(of: bar, matching: find.textContaining('0:25:')),
      findsOneWidget,
    );

    await tester.tap(find.byKey(ValueKey('timer-end-${timer.id}')));
    await tester.pumpAndSettle();
    expect(find.textContaining('计时中 · 从'), findsOneWidget);
    expect(find.textContaining('共 25 分'), findsOneWidget);

    await tapDb(tester, find.text('保存记录'));

    expect(env.state.runningTimers, isEmpty);
    expect(find.byKey(const ValueKey('running-timers-bar')), findsNothing);
    final sleep = env.state.todayEntries
        .where((e) => e.category == 'sleep')
        .toList();
    expect(sleep.length, before + 1);
    final saved = sleep.firstWhere((e) => e.durationMin == 25);
    expect(saved.startTs, kTestNow.millisecondsSinceEpoch);
    expect(
      saved.endTs,
      kTestNow.add(const Duration(minutes: 25)).millisecondsSinceEpoch,
    );
    await closeToasts(tester);
  });

  testWidgets('计时不足一分钟按一分钟记，结束后计时条消失', (tester) async {
    await boot(tester);
    await openForm(tester, 'sun');
    await tester.runAsync(() async {
      await tester.tap(find.byKey(const ValueKey('span-start-timer')));
      await Future<void>.delayed(const Duration(milliseconds: 500));
    });
    await tester.pumpAndSettle();

    final timer = env.state.runningTimers.single;
    await tester.tap(find.byKey(ValueKey('timer-end-${timer.id}')));
    await tester.pumpAndSettle();
    expect(find.textContaining('共 1 分'), findsOneWidget);

    await tapDb(tester, find.text('保存记录'));
    expect(env.state.runningTimers, isEmpty);
    final saved = env.state.todayEntries.firstWhere(
      (e) => e.category == 'sun' && e.durationMin == 1,
    );
    expect(saved.endTs! - saved.startTs!, const Duration(minutes: 1).inMilliseconds);
    await closeToasts(tester);
  });

  testWidgets('丢弃计时不会生成记录', (tester) async {
    final before = env.state.todayEntries.length;
    await boot(tester);
    await openForm(tester, 'sleep');
    await tester.runAsync(() async {
      await tester.tap(find.byKey(const ValueKey('span-start-timer')));
      await Future<void>.delayed(const Duration(milliseconds: 500));
    });
    await tester.pumpAndSettle();

    final timer = env.state.runningTimers.single;
    await tester.tap(find.byKey(ValueKey('timer-discard-${timer.id}')));
    await tester.pumpAndSettle();
    expect(find.text('丢弃这段计时？'), findsOneWidget);

    await tester.runAsync(() async {
      await tester.tap(find.text('丢弃'));
      await Future<void>.delayed(const Duration(milliseconds: 200));
    });
    await tester.pumpAndSettle();
    // 对话框关闭动画跑完后 _discard 才会继续删库，再给一段真实异步。
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 500)),
    );
    await tester.pumpAndSettle();

    expect(env.state.runningTimers, isEmpty);
    expect(find.byKey(const ValueKey('running-timers-bar')), findsNothing);
    expect(env.state.todayEntries.length, before);
    await closeToasts(tester);
  });

  testWidgets('不点计时也能手动补录时段', (tester) async {
    await boot(tester);
    await openForm(tester, 'sleep');
    expect(env.state.runningTimers, isEmpty);

    await tapDb(tester, find.text('保存记录'));

    expect(env.state.runningTimers, isEmpty);
    final saved = env.state.todayEntries.firstWhere(
      (e) => e.category == 'sleep' && e.startTs != null && e.endTs == e.ts,
    );
    expect(saved.durationMin, greaterThan(0));
    expect(
      saved.endTs! - saved.startTs!,
      saved.durationMin! * const Duration(minutes: 1).inMilliseconds,
    );
    await closeToasts(tester);
  });

  testWidgets('通知权限只在首次开始计时时申请，被拒后只提示一次', (tester) async {
    final fake = _FakeNotif();
    final reminders = ReminderController(env.state, service: fake);
    await bootWith(tester, reminders);

    await openForm(tester, 'sleep');
    await tester.runAsync(() async {
      await tester.tap(find.byKey(const ValueKey('span-start-timer')));
      await Future<void>.delayed(const Duration(milliseconds: 900));
    });
    await tester.pumpAndSettle();
    expect(fake.requestCalls, 1);
    expect(env.state.timerNotifAsked, isTrue);
    expect(env.state.timerNotifWarned, isTrue);

    // 第二段计时不再申请、不再提示。
    await openForm(tester, 'sun');
    await tester.runAsync(() async {
      await tester.tap(find.byKey(const ValueKey('span-start-timer')));
      await Future<void>.delayed(const Duration(milliseconds: 900));
    });
    await tester.pumpAndSettle();
    expect(fake.requestCalls, 1);
    expect(env.state.runningTimers, hasLength(2));
    await closeToasts(tester);
  });

  testWidgets('启动与切页时已有计时恢复，绝不申请通知权限', (tester) async {
    await tester.runAsync(
      () => env.state.startTimer(category: 'sleep', type: '自然入睡'),
    );
    final fake = _FakeNotif();
    final reminders = ReminderController(env.state, service: fake);
    await bootWith(tester, reminders);
    await tester.pumpAndSettle();

    expect(fake.requestCalls, 0);
    expect(find.byKey(const ValueKey('running-timers-bar')), findsOneWidget);

    await tester.tap(find.text('趋势'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('健康'));
    await tester.pumpAndSettle();
    expect(fake.requestCalls, 0);
    await closeToasts(tester);
  });

  testWidgets('排序态可拖动并持久化，恢复自动后回到最近使用顺序', (tester) async {
    await boot(tester);
    await openPicker(tester);

    await tester.tap(find.text('排序'));
    await tester.pumpAndSettle();
    expect(find.text('调整顺序'), findsOneWidget);
    expect(find.text('完成'), findsOneWidget);
    expect(find.text('恢复自动'), findsOneWidget);
    expect(env.state.hasManualPickerOrder, isFalse);

    final handle = find.descendant(
      of: find.byKey(const ValueKey('sort-milk')),
      matching: find.byIcon(Icons.drag_handle),
    );
    expect(handle, findsOneWidget);
    await tester.drag(handle, const Offset(0, 120));
    await tester.pumpAndSettle();

    expect(env.state.hasManualPickerOrder, isTrue);
    final manual = env.state.pickerKeys;
    expect(manual.first, isNot('milk'));

    await tester.tap(find.text('恢复自动'));
    await tester.pumpAndSettle();
    expect(env.state.hasManualPickerOrder, isFalse);

    await tester.tap(find.text('完成'));
    await tester.pumpAndSettle();
    expect(find.text('全部类别'), findsOneWidget);

    // 等「已恢复自动排序」的提示计时器走完，避免卸载后遗留 Timer。
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(seconds: 5)),
    );
    await tester.pumpAndSettle();
  });
}
