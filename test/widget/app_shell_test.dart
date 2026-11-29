import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yayangji/app.dart';

import '../helpers/test_env.dart';

void main() {
  late TestEnv env;

  setUp(() async {
    env = await createTestEnv();
  });

  tearDown(() async {
    // 让点击触发的后台落盘完成，再释放状态与数据库连接。
    await Future<void>.delayed(const Duration(milliseconds: 80));
    await env.dispose();
  });

  testWidgets('启动落在今日页，概览数字来自真实种子记录', (tester) async {
    await tester.pumpWidget(YayaApp(state: env.state));
    await tester.pumpAndSettle();

    expect(find.text('今日概览'), findsOneWidget);
    expect(find.text('220'), findsOneWidget);
    expect(find.text('4'), findsWidgets);
    expect(find.text('今日记录'), findsOneWidget);
    expect(find.text('16 条'), findsOneWidget);
    expect(find.text('第 42 天'), findsWidgets);
    expect(find.text('芽芽'), findsWidgets);
  });

  testWidgets('点 logo 从其它页回今日，长按看成长一瞥', (tester) async {
    await tester.pumpWidget(YayaApp(state: env.state));
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.bar_chart));
    await tester.pumpAndSettle();
    expect(find.text('近 7 天瓶喂量'), findsOneWidget);

    // 通用顶栏左右等宽，logo 在 800 宽屏上应正对 400。
    expect(
      tester.getCenter(find.byKey(const ValueKey('topbar-logo'))).dx,
      closeTo(400, 0.5),
    );

    await tester.tap(find.byKey(const ValueKey('topbar-logo')));
    await tester.pumpAndSettle();
    expect(find.text('今日概览'), findsOneWidget);
    expect(
      tester.getCenter(find.byKey(const ValueKey('header-logo'))).dx,
      closeTo(400, 0.5),
    );

    await tester.longPress(find.byKey(const ValueKey('header-logo')));
    // 长按会去查照片（真实 I/O），让它在 runAsync 里跑完再断言弹窗。
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 80)),
    );
    await tester.pumpAndSettle();
    expect(find.text('成长一瞥'), findsOneWidget);
    expect(find.textContaining('还没有照片'), findsWidgets);
  });

  testWidgets('五个页面都能进入，且不会抛布局异常', (tester) async {
    await tester.pumpWidget(YayaApp(state: env.state));
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.bar_chart));
    await tester.pumpAndSettle();
    expect(find.text('近 7 天瓶喂量'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.schedule));
    await tester.pumpAndSettle();
    expect(find.text('健康信号'), findsOneWidget);
    expect(find.text('疫苗计划'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.trending_up));
    await tester.pumpAndSettle();
    expect(find.text('最新测量'), findsOneWidget);
    expect(find.text('里程碑'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('topbar-profile')));
    await tester.pumpAndSettle();
    expect(find.text('宝宝档案'), findsOneWidget);
    expect(find.text('显示'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.home_outlined));
    await tester.pumpAndSettle();
    expect(find.text('今日概览'), findsOneWidget);
  });

  testWidgets('主题切到夜览后立即变深色，并写入 settings', (tester) async {
    await tester.pumpWidget(YayaApp(state: env.state));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('header-profile')));
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('夜览'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('夜览'));
    await tester.pumpAndSettle();

    final context = tester.element(find.text('宝宝档案'));
    expect(Theme.of(context).brightness, Brightness.dark);
    expect(env.state.themeChoice, 'night');
  });

  testWidgets('单位切到 fl oz 后今日概览跟着换算', (tester) async {
    await tester.pumpWidget(YayaApp(state: env.state));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('header-profile')));
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('fl oz · 英制'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('fl oz · 英制'));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.home_outlined));
    await tester.pumpAndSettle();

    expect(find.text('瓶喂 fl oz'), findsOneWidget);
    expect(find.text('7.4'), findsOneWidget);
    expect(env.state.units, 'imperial');
  });

  testWidgets('跟随系统：系统深色时自动落到夜览', (tester) async {
    env.state.setTheme('auto');
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);

    await tester.pumpWidget(YayaApp(state: env.state));
    await tester.pumpAndSettle();

    final context = tester.element(find.text('今日概览'));
    expect(Theme.of(context).brightness, Brightness.dark);
    expect(env.state.themeChoice, 'auto');
  });

  testWidgets('今日时间线分页：先显示 12 条，可展开剩余', (tester) async {
    await tester.pumpWidget(YayaApp(state: env.state));
    await tester.pumpAndSettle();

    expect(find.text('16 条'), findsOneWidget);
    expect(find.text('显示更多（还有 4 条）'), findsOneWidget);

    await tester.ensureVisible(find.text('显示更多（还有 4 条）'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('显示更多（还有 4 条）'));
    await tester.pumpAndSettle();

    expect(find.text('显示更多（还有 4 条）'), findsNothing);
  });
}
