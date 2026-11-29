import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yayangji/app.dart';
import 'package:yayangji/core/time/day_window.dart';
import 'package:yayangji/data/dao/entry_dao.dart';
import 'package:yayangji/data/models/baby.dart';
import 'package:yayangji/data/models/entry.dart';

import '../helpers/test_env.dart';

void main() {
  late TestEnv env;

  setUp(() async {
    env = await createTestEnv();
  });

  tearDown(() async {
    await Future<void>.delayed(const Duration(milliseconds: 80));
    await env.dispose();
  });

  testWidgets('健康信号能点进对应记录', (tester) async {
    await tester.pumpWidget(YayaApp(state: env.state));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.schedule));
    await tester.pumpAndSettle();

    expect(find.text('尿量可能偏少'), findsOneWidget);
    await tester.ensureVisible(find.text('尿量可能偏少'));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.text('尿量可能偏少'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    expect(find.text('编辑换尿裤'), findsOneWidget);
    expect(find.text('保存修改'), findsOneWidget);
  });

  testWidgets('疫苗计划点按会预选疫苗并带出剂次', (tester) async {
    await tester.pumpWidget(YayaApp(state: env.state));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.schedule));
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(find.text('乙肝疫苗 第 2 剂'), 200);
    await tester.pumpAndSettle();
    await tester.tap(find.text('乙肝疫苗 第 2 剂'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    expect(find.text('记录疫苗'), findsOneWidget);

    // 表单是懒加载列表，接种部位与疫苗名称都在下方，先滚上去再检查预填。
    await tester.scrollUntilVisible(
      find.text('乙肝疫苗'),
      120,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('乙肝疫苗'), findsWidgets);
    expect(
      tester
          .widgetList<TextField>(find.byType(TextField))
          .any((e) => e.controller?.text == '2'),
      isTrue,
      reason: '剂次应预填为第 2 剂',
    );
  });

  testWidgets('未填出生日期：健康页给中性提示，不按婴儿档判断', (tester) async {
    await tester.runAsync(() async {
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

    await tester.pumpWidget(YayaApp(state: env.state));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.schedule));
    await tester.pumpAndSettle();

    expect(find.text('还没填出生日期'), findsOneWidget);
    expect(find.text('尿量可能偏少'), findsNothing);
    expect(find.text('今天没有触发提醒'), findsNothing);
  });

  testWidgets('健康事项按类别罗列且可筛到用药', (tester) async {
    tester.view.physicalSize = const Size(390, 1800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    // 样本数据里没有出牙记录，补一条 60 天前的：它落在区间外，
    // 但仍应出现在「健康事项」里。数据库是真实 I/O，必须在 runAsync 里等。
    await tester.runAsync(() async {
      final babyId = env.state.baby!.id;
      final at = kTestNow.subtract(const Duration(days: 60));
      final ts = at.millisecondsSinceEpoch;
      await EntryDao(env.db.db).insert(
        Entry(
          id: 'tooth-old',
          babyId: babyId,
          category: 'tooth',
          type: '乳牙',
          typeKind: 'tooth',
          amount: 1,
          unit: '颗',
          ts: ts,
          dayKey: parentingDayKey(at),
          attrs: const {'下颌左中切牙': '下颌左中切牙'},
          createdAt: ts,
          updatedAt: ts,
        ),
      );
      await env.state.load();
    });

    await tester.pumpWidget(YayaApp(state: env.state));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.schedule));
    await tester.pumpAndSettle();

    expect(find.text('健康事项'), findsOneWidget);
    expect(find.textContaining('不受统计区间限制'), findsOneWidget);
    expect(find.text('出牙 · 下颌左中切牙'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('health-filter-med')));
    await tester.pumpAndSettle();

    expect(find.textContaining('出牙 ·'), findsNothing);
    expect(find.textContaining('用药'), findsWidgets);
  });
}
