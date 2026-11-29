import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yayangji/core/share/day_share_options.dart';
import 'package:yayangji/core/theme/tokens.dart';
import 'package:yayangji/core/theme/yaya_theme.dart';
import 'package:yayangji/data/models/baby.dart';
import 'package:yayangji/data/models/entry.dart';
import 'package:yayangji/features/share/day_share_card.dart';

const _baby = Baby(
  id: 'baby',
  name: '小满',
  gender: '女宝',
  birth: '2026-01-20',
  color: '#b05630',
);

Entry _milk(int index, int hour) {
  final at = DateTime(2026, 3, 18, hour);
  final ms = at.millisecondsSinceEpoch;
  return Entry(
    id: 'e_$index',
    babyId: 'baby',
    category: 'milk',
    type: '瓶喂',
    typeKind: 'bottle',
    amount: 100,
    unit: 'ml',
    ts: ms,
    dayKey: '2026-03-18',
    createdAt: ms,
    updatedAt: ms,
  );
}

Future<void> _pumpCard(
  WidgetTester tester,
  List<Entry> entries, {
  bool isToday = true,
  bool imperial = false,
  DayShareOptions? options,
}) async {
  tester.view.physicalSize = const Size(800, 2600);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      theme: buildYayaTheme(AppTokens.sand),
      home: Scaffold(
        body: SingleChildScrollView(
          child: DayShareCard(
            baby: _baby,
            dayKey: '2026-03-18',
            entries: entries,
            isToday: isToday,
            imperial: imperial,
            options: options,
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  final context = tester.element(find.byType(DayShareCard));
  await tester.runAsync(
    () => precacheImage(const AssetImage('assets/images/app_icon.png'), context),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('分享卡：宝宝、日期、关键数字与明细都在', (tester) async {
    await _pumpCard(tester, [
      _milk(1, 8),
      _milk(2, 12),
      _milk(3, 16),
      _milk(4, 20),
    ]);

    expect(find.text('小满'), findsOneWidget);
    expect(find.textContaining('2026 年 3 月 18 日'), findsOneWidget);
    expect(find.text('瓶喂 ml'), findsOneWidget);
    expect(find.text('喂奶次'), findsOneWidget);
    expect(find.text('睡眠 h'), findsOneWidget);
    expect(find.text('尿裤次'), findsOneWidget);
    expect(find.textContaining('400'), findsWidgets);
    expect(find.text('分类统计'), findsOneWidget);
    expect(find.text('今日记录'), findsOneWidget);
    expect(find.text('另有 2 条，见应用内'), findsNothing);
    expect(find.textContaining('芽芽记 · 数据只保存在本机'), findsOneWidget);
    expect(find.byKey(kShareLogoSlotKey), findsOneWidget);
    expect(find.textContaining('由芽芽记 App 生成'), findsOneWidget);
    expect(find.textContaining('微信搜索'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('分享卡：明细不截断，长图完整展开全部记录', (tester) async {
    await _pumpCard(tester, [
      for (var i = 0; i < 14; i++) _milk(i, 7 + i),
    ]);

    expect(find.text('14 条 · 完整'), findsOneWidget);
    expect(find.text('20:00'), findsOneWidget);
    expect(find.textContaining('另有'), findsNothing);
    expect(find.textContaining('见应用内'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('分享卡：只勾数字概览时不出现统计与明细', (tester) async {
    await _pumpCard(
      tester,
      [_milk(1, 8)],
      options: const DayShareOptions(
        blocks: {ShareBlock.overview},
        categories: {},
      ),
    );

    expect(find.text('瓶喂 ml'), findsOneWidget);
    expect(find.text('分类统计'), findsNothing);
    expect(find.text('今日记录'), findsNothing);
    expect(find.byKey(kShareLogoSlotKey), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('分享卡：只勾睡眠与喂养时，其他类别不出现', (tester) async {
    final sleep = Entry(
      id: 'e_sleep',
      babyId: 'baby',
      category: 'sleep',
      type: '入睡',
      typeKind: 'asleep',
      amount: 60,
      unit: '分',
      durationMin: 60,
      ts: DateTime(2026, 3, 18, 13).millisecondsSinceEpoch,
      dayKey: '2026-03-18',
      createdAt: 0,
      updatedAt: 0,
    );
    final water = Entry(
      id: 'e_water',
      babyId: 'baby',
      category: 'water',
      type: '白开水',
      amount: 30,
      unit: 'ml',
      ts: DateTime(2026, 3, 18, 10).millisecondsSinceEpoch,
      dayKey: '2026-03-18',
      createdAt: 0,
      updatedAt: 0,
    );
    await _pumpCard(
      tester,
      [_milk(1, 8), sleep, water],
      options: const DayShareOptions(
        blocks: {ShareBlock.charts},
        categories: {'milk', 'sleep'},
      ),
    );

    expect(find.text('分类统计'), findsOneWidget);
    expect(find.text('喂奶'), findsOneWidget);
    expect(find.text('睡眠'), findsOneWidget);
    expect(find.text('喝水'), findsNothing);
    expect(find.text('睡眠条带'), findsOneWidget);
    expect(find.text('今日记录'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('分享卡：关掉图表后只留分类数字', (tester) async {
    final sleep = Entry(
      id: 'e_sleep',
      babyId: 'baby',
      category: 'sleep',
      type: '入睡',
      typeKind: 'asleep',
      amount: 60,
      unit: '分',
      durationMin: 60,
      ts: DateTime(2026, 3, 18, 13).millisecondsSinceEpoch,
      dayKey: '2026-03-18',
      createdAt: 0,
      updatedAt: 0,
    );
    await _pumpCard(
      tester,
      [_milk(1, 8), sleep],
      options: const DayShareOptions(
        blocks: {ShareBlock.charts},
        categories: {'milk', 'sleep'},
        graph: false,
      ),
    );

    expect(find.text('分类统计'), findsOneWidget);
    expect(find.text('睡眠'), findsOneWidget);
    expect(find.text('睡眠条带'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('分享卡：空日给出空态，历史日改用「当日」', (tester) async {
    await _pumpCard(tester, const [], isToday: false);

    expect(find.text('当日小结'), findsNothing);
    expect(find.text('当日记录'), findsOneWidget);
    expect(find.text('这一天还没有记录。'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('分享卡：英制单位显示 fl oz', (tester) async {
    await _pumpCard(tester, [_milk(1, 8)], imperial: true);

    expect(find.text('瓶喂 fl oz'), findsOneWidget);
  });
}
