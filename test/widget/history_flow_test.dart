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

  Future<void> boot(WidgetTester tester) async {
    tester.view.physicalSize = const Size(390, 1600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(YayaApp(state: env.state));
    await tester.pumpAndSettle();
  }

  Future<void> seedYesterday(WidgetTester tester) async {
    final baby = env.state.baby!;
    final yesterday = shiftDayKey(env.state.todayKey, -1);
    final at = dayStartOf(yesterday).add(const Duration(hours: 3));
    await tester.runAsync(() async {
      await env.state.saveEntry(
        Entry(
          id: 'e_history_1',
          babyId: baby.id,
          category: 'milk',
          type: '瓶喂',
          typeKind: 'bottle',
          amount: 150,
          unit: 'ml',
          ts: at.millisecondsSinceEpoch,
          dayKey: yesterday,
          createdAt: at.millisecondsSinceEpoch,
          updatedAt: at.millisecondsSinceEpoch,
        ),
        isNew: true,
      );
    });
  }

  /// 滑动切换触发的按天查询是真实 sqflite 异步，pump 之外要放一小段真实时间。
  Future<void> settleDayLoad(WidgetTester tester) async {
    await tester.pumpAndSettle();
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 150)),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('右滑看昨天，能看到当天明细，再跳回今天', (tester) async {
    await seedYesterday(tester);
    await boot(tester);

    expect(find.text('今天'), findsOneWidget);
    expect(find.text('3/18'), findsOneWidget);

    await tester.drag(find.byType(PageView), const Offset(360, 0));
    await settleDayLoad(tester);

    expect(find.text('昨天'), findsOneWidget);
    expect(find.text('当日概览'), findsOneWidget);
    expect(find.textContaining('150'), findsWidgets);
    expect(find.text('这一天没有记录'), findsNothing);

    // 箭头已去掉，回今天改为反向滑动。
    await tester.drag(find.byType(PageView), const Offset(-360, 0));
    await settleDayLoad(tester);
    expect(find.text('今日概览'), findsOneWidget);
  });

  testWidgets('把日期滑动切回左滑后，向左滑进入前一天', (tester) async {
    await boot(tester);

    await tester.runAsync(() => env.state.setDateSwipe('left'));
    await tester.pumpAndSettle();

    await tester.drag(find.byType(PageView), const Offset(-360, 0));
    await settleDayLoad(tester);
    expect(find.text('昨天'), findsOneWidget);

    await tester.drag(find.byType(PageView), const Offset(360, 0));
    await settleDayLoad(tester);
    expect(find.text('今天'), findsOneWidget);
  });

  testWidgets('日期条可打开任意日期选择', (tester) async {
    await boot(tester);
    await tester.tap(find.byTooltip('选择日期'));
    await tester.pumpAndSettle();
    expect(find.text('选择要查看的日期'), findsOneWidget);
    await tester.tap(find.text('取消'));
    await tester.pumpAndSettle();
    expect(find.text('今日概览'), findsOneWidget);
  });

  testWidgets('顶栏 logo 精确落在屏幕中线', (tester) async {
    await boot(tester);

    // 390 宽屏，logo 槽位中心应在 195；左右内容宽窄不同也不该带偏。
    final logo = tester.getCenter(
      find.byKey(const ValueKey('header-logo')),
    );
    expect(logo.dx, closeTo(195, 0.5));
  });

  testWidgets('日期两侧已无前后箭头', (tester) async {
    await boot(tester);
    expect(find.byTooltip('前一天'), findsNothing);
    expect(find.byTooltip('后一天'), findsNothing);
  });
}
