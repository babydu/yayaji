import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yayangji/app.dart';
import 'package:yayangji/core/stats/day_summary.dart';
import 'package:yayangji/core/time/day_window.dart';
import 'package:yayangji/data/categories.dart';
import 'package:yayangji/data/models/baby.dart';
import 'package:yayangji/features/growth/growth_page.dart';
import 'package:yayangji/features/health/health_page.dart';
import 'package:yayangji/features/me/me_page.dart';
import 'package:yayangji/features/record/record_sheet.dart';
import 'package:yayangji/features/trend/trend_page.dart';
import 'package:yayangji/widgets/baby_avatar.dart';
import 'package:yayangji/widgets/m_card.dart';

import '../helpers/test_env.dart';

/// P8 逐屏走查：空态 / 单条 / 跨夜 / 多宝宝 / 大字体 / 320 窄屏 / 附件缺失。
/// 溢出、断言、图片解码异常都会让测试直接失败，这里再显式收一次异常。
void main() {
  late TestEnv env;

  setUp(() async {
    env = await createTestEnv();
  });

  tearDown(() async {
    await Future<void>.delayed(const Duration(milliseconds: 120));
    await env.dispose();
  });

  /// sqflite 的 future 只在真实异步里推进，fake async 区里永远不会完成，
  /// 所以在 testWidgets 里碰数据库必须走 runAsync，之后再泵一帧。
  Future<T?> db<T>(WidgetTester tester, Future<T> Function() action) async {
    final result = await tester.runAsync(action);
    await tester.pumpAndSettle();
    return result;
  }

  Future<void> boot(
    WidgetTester tester, {
    Size size = const Size(390, 844),
    double scale = 1.0,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1.0;
    tester.platformDispatcher.textScaleFactorTestValue = scale;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpWidget(YayaApp(state: env.state));
    await tester.pumpAndSettle();
  }

  Future<void> openTab(WidgetTester tester, IconData icon) async {
    await tester.tap(find.byIcon(icon));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  }

  Future<void> scrollPage(WidgetTester tester, Type page) async {
    final scrollable = find
        .descendant(
          of: find.byType(page),
          matching: find.byType(SingleChildScrollView),
        )
        .first;
    await tester.drag(scrollable, const Offset(0, -1600));
    await tester.pumpAndSettle();
    await tester.drag(scrollable, const Offset(0, 1600));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  }

  /// 五个页面逐个打开并在每个页面上滚到底，任何溢出/断言都会被抓到。
  Future<void> visitAllTabs(WidgetTester tester) async {
    for (final entry in const [
      (Icons.bar_chart, TrendPage),
      (Icons.schedule, HealthPage),
      (Icons.trending_up, GrowthPage),
    ]) {
      await openTab(tester, entry.$1);
      await scrollPage(tester, entry.$2);
    }
    await tester.tap(find.byType(BabyAvatar).first);
    await tester.pumpAndSettle();
    expect(find.byType(MePage), findsOneWidget);
    await scrollPage(tester, MePage);
    expect(tester.takeException(), isNull);
  }

  testWidgets('空数据：五个页面都有空态，不炸', (tester) async {
    await db(tester, () => env.state.clearSampleData());
    expect(env.state.totalEntries, 0);
    await boot(tester);

    expect(find.text('今天还没有记录'), findsOneWidget);
    expect(find.text('0 条'), findsOneWidget);
    await visitAllTabs(tester);
    expect(find.text('芽芽'), findsWidgets);
  });

  testWidgets('单条记录：概览、小结、趋势都不炸', (tester) async {
    await db(tester, () => env.state.clearSampleData());
    await db(tester, () => env.state.quickAdd(kCategories['water']!));
    expect(env.state.todayEntries.length, 1);
    await boot(tester);

    expect(env.state.todayTotals.waterMl, 30);
    await visitAllTabs(tester);
  });

  testWidgets('跨夜睡眠：昨天 22:00 到今早 06:30 只算一条睡眠', (tester) async {
    await db(tester, () => env.state.clearSampleData());
    await db(tester, () async {
      final now = env.state.now;
      final today = DateTime(now.year, now.month, now.day);
      final start = today.subtract(const Duration(hours: 2)); // 昨天 22:00
      final end = today.add(const Duration(hours: 6, minutes: 30));
      await env.db.db.insert('entries', {
        'id': 'cross-night-1',
        'baby_id': env.state.baby!.id,
        'category': 'sleep',
        'type': '自然入睡',
        'type_kind': 'asleep',
        'amount': 510.0,
        'unit': '分',
        'ts': end.millisecondsSinceEpoch,
        'day_key': parentingDayKey(end),
        'start_ts': start.millisecondsSinceEpoch,
        'end_ts': end.millisecondsSinceEpoch,
        'duration_min': 510,
        'created_at': end.millisecondsSinceEpoch,
        'updated_at': end.millisecondsSinceEpoch,
      });
      await env.state.load();
    });

    await boot(tester);
    expect(env.state.todayEntries.length, 1);
    expect(env.state.todayTotals.sleepMin, 510);
    final rows = daySummaryRows(env.state.todayEntries);
    expect(rows.single.text, '共 8 小时 30 分 · 1 次');
    expect(find.text('共 8 小时 30 分 · 1 次'), findsOneWidget);

    await visitAllTabs(tester);
  });

  testWidgets('多宝宝：切换后各页面跟着换，数据不串', (tester) async {
    await db(tester, () async {
      final err = await env.state.addBaby(name: '团团', birth: '2026-02-01');
      expect(err, isNull);
      await env.state.quickAdd(kCategories['milk']!);
    });
    final first = env.state.babies.first;
    await boot(tester);

    expect(find.text('团团'), findsWidgets);
    await visitAllTabs(tester);

    await db(tester, () => env.state.switchBaby(first.id));
    // 团团只应留在「宝宝档案」列表里，不再出现在顶栏与记录里。
    expect(env.state.baby!.id, first.id);
    expect(env.state.todayEntries.length, 16);
    expect(find.text('团团'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('未填出生日期：成长页提示先补生日，不给 0 天龄百分位', (tester) async {
    await db(tester, () async {
      final b = env.state.baby!;
      await env.state.updateBaby(Baby(
        id: b.id,
        name: b.name,
        gender: b.gender,
        birth: '',
        avatarPath: b.avatarPath,
        color: b.color,
        sortOrder: b.sortOrder,
      ));
    });

    await boot(tester);
    await openTab(tester, Icons.trending_up);

    expect(find.text('先补出生日期'), findsOneWidget);
    expect(find.textContaining('填好后才能按月龄对照'), findsOneWidget);
  });

  testWidgets('大字体 1.3x：五个页面滚到底都不溢出', (tester) async {
    await boot(tester, scale: 1.3);
    expect(tester.takeException(), isNull);
    await visitAllTabs(tester);
  });

  testWidgets('320 窄屏 + 1.3x：五个页面滚到底都不溢出', (tester) async {
    await boot(tester, size: const Size(320, 640), scale: 1.3);
    expect(tester.takeException(), isNull);
    await visitAllTabs(tester);
  });

  testWidgets('320 窄屏 + 1.3x：记录表单能完整打开', (tester) async {
    await boot(tester, size: const Size(320, 640), scale: 1.3);
    await tester.tap(find.bySemanticsLabel('新建记录'));
    await tester.pumpAndSettle();
    expect(find.text('全部类别'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('cat-tile-milk-bottle')));
    await tester.pumpAndSettle();
    expect(find.text('记录瓶喂'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('附件文件缺失：编辑记录时显示占位符，不抛异常', (tester) async {
    final entry = env.state.todayEntries.firstWhere((e) => e.type == '配方奶');
    await db(tester, () async {
      await env.db.db.insert('attachments', {
        'id': 'att-lost',
        'entry_id': entry.id,
        'path': 'attachments/lost/entry/missing.jpg',
        'thumb_path': 'attachments/lost/entry/missing_t.jpg',
        'mime': 'image/jpeg',
        'width': 800,
        'height': 600,
        'bytes': 1000,
        'created_at': entry.ts,
      });
      await env.state.load();
    });

    await boot(tester, size: const Size(390, 1600));
    await tester.tap(
      find.descendant(
        of: find.widgetWithText(MCard, '今日记录'),
        matching: find.textContaining('喂奶 · 配方奶'),
      ).first,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('编辑'));
    await tester.pumpAndSettle();
    // 表单里的附件是异步从库里读的，fake async 区里不会自己完成。
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 300)),
    );
    await tester.pumpAndSettle();

    expect(find.byType(RecordSheet), findsOneWidget);
    expect(find.text('1 / 6'), findsOneWidget);
    // 文件不存在时 Image.file 走 errorBuilder 显示占位符，不能让界面崩掉。
    expect(find.text('点开看大图'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
