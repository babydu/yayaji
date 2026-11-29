import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yayangji/app.dart';
import 'package:yayangji/core/time/day_window.dart';
import 'package:yayangji/data/models/entry.dart';

import '../helpers/test_env.dart';

void main() {
  late TestEnv env;

  setUp(() async {
    env = await createTestEnv();
  });

  tearDown(() async {
    await Future<void>.delayed(const Duration(milliseconds: 120));
    await env.dispose();
  });

  /// 趋势页会异步查上一周期，交给真实事件循环跑完再继续。
  Future<void> settleDb(WidgetTester tester) async {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 120)),
    );
    await tester.pumpAndSettle();
  }

  /// 视口拉高，趋势页整段内容都在首屏，避免点击被推出可视区。
  Future<void> boot(WidgetTester tester) async {
    tester.view.physicalSize = const Size(390, 1800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(YayaApp(state: env.state));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.bar_chart));
    await tester.pumpAndSettle();
    await settleDb(tester);
    expect(tester.takeException(), isNull);
  }

  testWidgets('趋势页：对比卡、睡眠条带、全类别图都在', (tester) async {
    await boot(tester);

    expect(find.text('今天 vs 对照'), findsOneWidget);
    expect(find.text('睡眠条带'), findsOneWidget);
    expect(find.text('日常统计'), findsOneWidget);
    expect(find.text('近 7 天瓶喂量'), findsOneWidget);
    expect(find.text('昨天'), findsWidgets);
    expect(find.textContaining('小时'), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('趋势页：切到近 30 天后图表标题跟着变', (tester) async {
    await boot(tester);

    await tester.tap(find.byKey(const ValueKey('trend-range-30')));
    await tester.pumpAndSettle();
    await settleDb(tester);

    expect(find.text('近 30 天瓶喂量'), findsOneWidget);
    expect(find.text('近 7 天瓶喂量'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('趋势页：本月 / 上月区间可切换', (tester) async {
    await boot(tester);

    await tester.tap(find.byKey(const ValueKey('trend-range-month')));
    await tester.pumpAndSettle();
    await settleDb(tester);
    expect(find.text('本月瓶喂量'), findsOneWidget);
    expect(find.textContaining('3/1 – 3/18'), findsWidgets);

    await tester.tap(find.byKey(const ValueKey('trend-range-last-month')));
    await tester.pumpAndSettle();
    await settleDb(tester);
    expect(find.textContaining('2/1 – 2/28 · 28 天'), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('趋势页：自定义区间走日历选择，默认近 7 天', (tester) async {
    await boot(tester);

    await tester.tap(find.byKey(const ValueKey('trend-range-custom')));
    await tester.pumpAndSettle();
    expect(find.text('选择统计区间'), findsOneWidget);

    await tester.tap(find.text('确定'));
    await tester.pumpAndSettle();
    await settleDb(tester);
    expect(find.text('自定义区间瓶喂量'), findsOneWidget);
    expect(find.textContaining('3/12 – 3/18 · 7 天'), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('趋势页：折线 / 柱状切换会记住', (tester) async {
    await boot(tester);

    await tester.tap(find.byKey(const ValueKey('trend-chart-bar')));
    await tester.pump();
    expect(env.state.setting('chartType.bottle', 'line'), 'bar');
    // 让落库的写操作在真实事件循环里跑完，别把 sqflite 的计时器留到测试结束。
    await settleDb(tester);

    // 切到别的指标再切回来，这个指标的选择仍然保留。
    final diaper = find.byKey(const ValueKey('trend-metric-diaper'));
    await tester.ensureVisible(diaper);
    await tester.pumpAndSettle();
    await tester.tap(diaper);
    await tester.pumpAndSettle();
    await settleDb(tester);
    expect(find.text('近 7 天换尿裤次数'), findsOneWidget);

    final bottle = find.byKey(const ValueKey('trend-metric-bottle'));
    await tester.ensureVisible(bottle);
    await tester.pumpAndSettle();
    await tester.tap(bottle);
    await tester.pumpAndSettle();
    await settleDb(tester);
    expect(env.state.setting('chartType.bottle', 'line'), 'bar');
    expect(tester.takeException(), isNull);
  });

  testWidgets('趋势页：近 7 天叠加上一周期并说明趋势', (tester) async {
    final at = DateTime(2026, 3, 10, 10);
    // 写入要在真实事件循环里完成，fake async 下等待数据库会一直挂住。
    await tester.runAsync(() async {
      await env.state.saveEntry(
        Entry(
          id: 'cmp-bottle',
          babyId: env.state.baby!.id,
          category: 'milk',
          type: '配方奶',
          typeKind: 'bottle',
          amount: 120,
          unit: 'ml',
          ts: at.millisecondsSinceEpoch,
          dayKey: parentingDayKey(at),
          createdAt: at.millisecondsSinceEpoch,
          updatedAt: at.millisecondsSinceEpoch,
        ),
      );
    });
    await boot(tester);

    expect(find.textContaining('浅色 = 对比 3/5–3/11'), findsOneWidget);
    expect(find.textContaining('方向提示，不是预测'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('趋势页：本月对上月按日期对齐，缺数据时明说', (tester) async {
    await boot(tester);

    await tester.tap(find.byKey(const ValueKey('trend-range-month')));
    await tester.pumpAndSettle();
    await settleDb(tester);
    expect(find.text('本月瓶喂量'), findsOneWidget);
    expect(find.textContaining('对比 2/1–2/18'), findsOneWidget);
    expect(find.textContaining('没有记录，暂时无从对比'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('趋势页：切换指标与对比基线', (tester) async {
    await boot(tester);

    final diaper = find.byKey(const ValueKey('trend-metric-diaper'));
    await tester.ensureVisible(diaper);
    await tester.pumpAndSettle();
    await tester.tap(diaper);
    await tester.pumpAndSettle();
    await settleDb(tester);
    expect(find.text('近 7 天换尿裤次数'), findsOneWidget);

    final weekAvg = find.byKey(const ValueKey('trend-base-weekAvg'));
    await tester.ensureVisible(weekAvg);
    await tester.pumpAndSettle();
    await tester.tap(weekAvg);
    await tester.pumpAndSettle();
    await settleDb(tester);
    expect(find.text('均值'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
