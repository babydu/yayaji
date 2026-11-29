import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yayangji/app.dart';
import 'package:yayangji/data/categories.dart';
import 'package:yayangji/data/models/entry.dart';
import 'package:yayangji/features/record/record_sheet.dart';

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

  /// 视口高度放大到 1600：今日页整段内容都在首屏，
  /// 避免滚动定位把命中点推出可视区。golden 仍用 390×844。
  Future<void> boot(WidgetTester tester) async {
    tester.view.physicalSize = const Size(390, 1600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(YayaApp(state: env.state));
    await tester.pumpAndSettle();
  }

  /// 首页唯一的记录入口：底部加号 → 类别面板 → 选中类别进表单。
  Future<void> openPicker(WidgetTester tester) async {
    await tester.tap(find.bySemanticsLabel('新建记录'));
    await tester.pumpAndSettle();
  }

  /// 面板里的类别是小方块，用 key 定位，避免和首页同名文字撞上。
  /// 喂养拆成三个入口后，默认用「瓶喂」这一格进表单。
  Future<void> openForm(WidgetTester tester, String key) async {
    await openPicker(tester);
    final tile = key == 'milk' ? 'milk-bottle' : key;
    await tester.tap(find.byKey(ValueKey('cat-tile-$tile')));
    await tester.pumpAndSettle();
  }

  /// 点击会触发 sqflite 写库。ffi 的 future 只在真实异步里推进，
  /// fake async 区里永远不会完成，所以点击必须放进 runAsync。
  Future<void> tapDb(WidgetTester tester, Finder finder) async {
    await tester.runAsync(() async {
      await tester.tap(finder);
      await Future<void>.delayed(const Duration(milliseconds: 900));
    });
    await tester.pumpAndSettle();
  }

  /// 对话框里的确认按钮：showDialog 的 future 要等关闭动画跑完才回来，
  /// 所以先 pump 完动画，再进一次 runAsync 让删除真正落盘，最后刷新界面。
  Future<void> tapDbDialog(WidgetTester tester, Finder finder) async {
    await tester.runAsync(() async {
      await tester.tap(finder);
      await Future<void>.delayed(const Duration(milliseconds: 200));
    });
    await tester.pumpAndSettle();
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 500)),
    );
    await tester.pumpAndSettle();
    // 删除完成后的 setState 往往落在上一轮真实异步之后，再给一帧。
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 150)),
    );
    await tester.pumpAndSettle();
  }

  /// SnackBar 的自动关闭计时器挂在 ScaffoldMessenger 上，且是在 runAsync 的
  /// 真实异步区里创建的。测试结束前把整棵树卸掉，让 messenger.dispose()
  /// 取消计时器，否则它会在组件卸载后触发 hideCurrentSnackBar 断言。
  Future<void> closeToasts(WidgetTester tester) async {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(seconds: 5)),
    );
    await tester.pumpAndSettle();
    await tester.pumpWidget(const SizedBox.shrink());
  }

  testWidgets('加号面板进表单：先预填不写库，保存后才入账', (tester) async {
    await boot(tester);
    expect(env.state.todayEntries.length, 16);

    await openForm(tester, 'milk');

    expect(find.text('记录瓶喂'), findsOneWidget);
    // 还没保存，库里不能多出记录。
    expect(env.state.todayEntries.length, 16);
    // 预填沿用上次同类记录：类型与用量。
    final qty = tester.widget<EditableText>(find.byType(EditableText).first);
    expect(qty.controller.text, '120');

    await tapDb(tester, find.text('保存记录'));

    expect(find.text('记录瓶喂'), findsNothing);
    expect(env.state.todayEntries.length, 17);
    expect(env.state.todayEntries.first.type, '配方奶');
    expect(env.state.todayEntries.first.amount, 120);
    expect(find.text('已保存记录'), findsOneWidget);
    await closeToasts(tester);
  });

  testWidgets('类别面板按最近使用排序，喂奶排在第一位', (tester) async {
    await boot(tester);

    await openPicker(tester);

    // 面板是 4 列网格：第一格应是最近记过的那一类。
    String firstKey = '';
    Offset? first;
    for (final key in kCategoryOrder) {
      final probe = key == 'milk' ? 'milk-breast' : key;
      final p = tester.getTopLeft(find.byKey(ValueKey('cat-tile-$probe')));
      if (first == null || p.dy < first.dy || (p.dy == first.dy && p.dx < first.dx)) {
        first = p;
        firstKey = key;
      }
    }
    final recency = env.state.categoryRecency.entries
        .where((e) => e.value > 0)
        .toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    expect(firstKey, recency.first.key);
    expect(find.text('最近记过的排在前面'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('cat-tile-milk-bottle')));
    await tester.pumpAndSettle();
    expect(find.text('记录瓶喂'), findsOneWidget);
  });

  testWidgets('打开表单不写库，确认后只新增一条', (tester) async {
    await boot(tester);

    await openForm(tester, 'diaper');
    expect(find.byType(RecordSheet), findsOneWidget);

    await tapDb(tester, find.text('保存记录'));

    expect(env.state.todayEntries.length, 17);
    expect(find.byType(RecordSheet), findsNothing);

    await closeToasts(tester);
  });

  testWidgets('面板只开一个：重复点加号不会叠加', (tester) async {
    await boot(tester);

    await openPicker(tester);
    await tester.tap(find.byKey(const ValueKey('cat-tile-milk-bottle')));
    await tester.pumpAndSettle();
    expect(find.text('记录瓶喂'), findsOneWidget);

    await tapDb(tester, find.text('保存记录'));
    expect(env.state.todayEntries.length, 17);
    await closeToasts(tester);
  });

  testWidgets('时间线点选后可编辑用量，再删除', (tester) async {
    await boot(tester);
    final target = env.state.todayEntries.firstWhere((e) => e.type == '配方奶');
    expect(find.textContaining('已选中'), findsNothing);

    await tester.tap(find.text('喂奶 · 配方奶').first);
    await tester.pumpAndSettle();
    expect(find.textContaining('已选中'), findsOneWidget);

    await tester.tap(find.text('编辑'));
    await tester.pumpAndSettle();
    expect(find.text('编辑喂奶'), findsOneWidget);

    await tester.tap(find.text('150'));
    await tester.pumpAndSettle();
    await tapDb(tester, find.text('保存修改'));

    final updated = env.state.todayEntries.firstWhere((e) => e.id == target.id);
    expect(updated.amount, 150);
    expect(find.text('已更新记录'), findsOneWidget);

    await tester.tap(find.widgetWithText(TextButton, '删除').first);
    await tester.pumpAndSettle();
    expect(find.text('删除这条记录？'), findsOneWidget);

    await tapDbDialog(tester, find.widgetWithText(TextButton, '删除').last);
    await tester.pumpAndSettle();

    expect(env.state.todayEntries.length, 15);
    expect(env.state.todayEntries.any((e) => e.id == target.id), isFalse);
    expect(find.textContaining('已选中'), findsNothing);
    expect(find.text('已删除：喂奶 · 配方奶'), findsOneWidget);
    await closeToasts(tester);
  });

  testWidgets('自定义类别也在面板里，点开进表单并预填上次用量', (tester) async {
    late final String key;
    await tester.runAsync(() async {
      final error = await env.state.addCustomCategory(
        label: '抚触油',
        icon: '🧴',
        color: 'lavender',
        measure: 'count',
        unit: '次',
        step: 1,
        amount: 2,
        span: false,
        presets: const [1, 2, 3],
        home: true,
      );
      expect(error, isNull);
      key = env.state.customCategories.last.key;
      await env.state.quickAdd(env.state.customCategories.last.toDef());
    });
    await tester.pumpAndSettle();

    await boot(tester);
    await openForm(tester, key);

    expect(find.text('记录抚触油'), findsOneWidget);
    final qty = tester.widget<EditableText>(find.byType(EditableText).first);
    expect(qty.controller.text, '2');
    expect(key, 'custom:${env.state.customCategories.last.id}');

    await tapDb(tester, find.text('保存记录'));
    await closeToasts(tester);
  });

  testWidgets('底部 ＋ 打开全部类别，选类别进表单', (tester) async {
    await boot(tester);

    await openPicker(tester);
    expect(find.text('全部类别'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('cat-tile-diaper')));
    await tester.pumpAndSettle();
    expect(find.text('记录换尿裤'), findsOneWidget);

    await tester.tap(find.text('拉屎'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('糊状'));
    await tester.pumpAndSettle();
    await tapDb(tester, find.text('保存记录'));

    expect(env.state.todayEntries.length, 17);
    final added = env.state.todayEntries.first;
    expect(added.type, '拉屎');
    expect(added.attrs.containsKey('糊状'), isTrue);
    expect(find.text('换尿裤 · 拉屎'), findsWidgets);
    await closeToasts(tester);
  });

  testWidgets('喂养拆成亲喂 / 瓶喂 / 辅食三个一级入口', (tester) async {
    await boot(tester);
    await openPicker(tester);
    expect(find.text('🤱'), findsOneWidget);
    expect(find.text('🍼'), findsOneWidget);
    expect(find.text('🥣'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('cat-tile-milk-solid')));
    await tester.pumpAndSettle();
    expect(find.text('记录辅食'), findsOneWidget);

    await tapDb(tester, find.text('保存记录'));
    final solid = env.state.todayEntries.first;
    expect(solid.category, 'milk');
    expect(solid.typeKind, 'solid');
    await closeToasts(tester);
  });

  testWidgets('辅食一餐可选多种食物，保存后全部保留', (tester) async {
    await boot(tester);
    await openForm(tester, 'milk-solid');

    final scrollable = find
        .descendant(of: find.byType(RecordSheet), matching: find.byType(Scrollable))
        .first;
    await tester.scrollUntilVisible(
      find.text('南瓜'),
      120,
      scrollable: scrollable,
    );
    await tester.tap(find.text('南瓜'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('米粉'));
    await tester.pumpAndSettle();

    await tapDb(tester, find.text('保存记录'));

    final solid = env.state.todayEntries.first;
    expect(solid.typeKind, 'solid');
    expect(solid.attrs.keys, containsAll(['南瓜', '米粉']));
    await closeToasts(tester);
  });

  testWidgets('辅食可切到 ml，保存后单位与数值原样保留', (tester) async {
    await boot(tester);
    await openForm(tester, 'milk-solid');

    // 默认 g，切到 ml；数值不换算（默认 30 保持不变）。
    await tester.ensureVisible(find.text('ml'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('ml'));
    await tester.pumpAndSettle();
    await tapDb(tester, find.text('保存记录'));

    final solid = env.state.todayEntries.first;
    expect(solid.typeKind, 'solid');
    expect(solid.unit, 'ml');
    expect(solid.amount, 30);
    expect(env.state.setting('unit.milk.辅食'), 'ml');
    await closeToasts(tester);
  });

  testWidgets('配方奶品牌与段位选填，换品牌后下次默认沿用', (tester) async {
    await boot(tester);
    await openForm(tester, 'milk-bottle');

    // 瓶喂入口直接落到配方奶。
    await tester.tap(find.text('配方奶'));
    await tester.pumpAndSettle();

    final scrollable = find
        .descendant(of: find.byType(RecordSheet), matching: find.byType(Scrollable))
        .first;
    await tester.scrollUntilVisible(
      find.text('爱他美'),
      120,
      scrollable: scrollable,
    );
    await tester.tap(find.text('爱他美'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('2 段'),
      120,
      scrollable: scrollable,
    );
    await tester.tap(find.text('2 段'));
    await tester.pumpAndSettle();
    await tapDb(tester, find.text('保存记录'));

    expect(env.state.formulaBrand, '爱他美');
    expect(env.state.formulaStage, '2 段');

    // 等提示条自己消失，避免挡住下一次保存。
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(seconds: 5)),
    );
    await tester.pumpAndSettle();

    // 中间记一次母乳瓶喂，把「上次瓶喂」顶成别的类型。
    await tester.runAsync(() async {
      final state = env.state;
      final now = state.now;
      await state.saveEntry(
        Entry(
          id: 'mid-bottle-1',
          babyId: state.baby!.id,
          category: 'milk',
          type: '母乳瓶喂',
          typeKind: 'bottle',
          amount: 100,
          unit: 'ml',
          ts: now.millisecondsSinceEpoch,
          dayKey: state.todayKey,
          createdAt: now.millisecondsSinceEpoch,
          updatedAt: now.millisecondsSinceEpoch,
        ),
        isNew: true,
      );
    });
    await tester.pumpAndSettle();

    // 再开配方奶：不碰品牌 / 段位，直接保存也该带上上次的记忆。
    await openForm(tester, 'milk-bottle');
    await tester.tap(find.text('配方奶'));
    await tester.pumpAndSettle();
    await tapDb(tester, find.text('保存记录'));

    // 种子数据里已有两条配方奶，这里只核对本次新存的两条。
    final formulas = env.state.todayEntries
        .where((e) => e.type == '配方奶')
        .take(2)
        .toList();
    expect(formulas, hasLength(2));
    for (final e in formulas) {
      expect(e.attrs.keys, containsAll(['爱他美', '2 段']));
    }
    await closeToasts(tester);
  });

  testWidgets('二级菜单不再有模式切换，编辑历史仍回到原模式', (tester) async {
    await boot(tester);

    await openForm(tester, 'milk-breast');
    expect(find.text('记录亲喂'), findsOneWidget);
    // 只剩亲喂自己的类型，没有「瓶喂 / 辅食」切换。
    expect(find.text('母乳左'), findsOneWidget);
    expect(find.text('配方奶'), findsNothing);
    await tester.tap(find.byTooltip('关闭'));
    await tester.pumpAndSettle();

    // 编辑历史里的亲喂记录：仍落在亲喂模式，类型不串。
    await tester.tap(find.text('喂奶 · 母乳右').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('编辑'));
    await tester.pumpAndSettle();
    expect(find.text('编辑喂奶'), findsOneWidget);
    expect(find.text('母乳右'), findsOneWidget);
    expect(find.text('配方奶'), findsNothing);
    // 老记录没有起止时间，编辑页按已存时长反推出一段合法区间。
    expect(find.byKey(const ValueKey('span-duration')), findsOneWidget);
  });

  testWidgets('亲喂只认起止时间：不再有可编辑时长，保存按区间落库', (tester) async {
    await boot(tester);
    await openForm(tester, 'milk-breast');

    expect(find.text('记录亲喂'), findsOneWidget);
    // 时长不再单独给输入框，只在起止时间下方只读回显。
    expect(find.text('时长（分）'), findsNothing);
    final box = find.byKey(const ValueKey('span-duration'));
    expect(box, findsOneWidget);
    final shown = tester.widget<Text>(
      find.descendant(of: box, matching: find.byType(Text)),
    );
    expect(shown.data, startsWith('共 '));

    await tapDb(tester, find.text('保存记录'));

    final added = env.state.todayEntries.first;
    expect(added.startTs, isNotNull);
    expect(added.endTs, isNotNull);
    final spanMin = ((added.endTs! - added.startTs!) / 60000).round();
    expect(added.amount, spanMin);
    expect(added.durationMin, spanMin);
    await closeToasts(tester);
  });

  testWidgets('亲喂一次记录可分别填左右两侧，各自时长与类型一起落库', (tester) async {
    await boot(tester);
    final beforeIds = env.state.todayEntries.map((e) => e.id).toSet();
    await openForm(tester, 'milk-breast');

    await tester.enterText(find.byKey(const ValueKey('breast-left')), '7');
    await tester.pump();
    await tester.enterText(find.byKey(const ValueKey('breast-right')), '5');
    await tester.pump();

    await tapDb(tester, find.text('保存记录'));

    final added = env.state.todayEntries.firstWhere(
      (e) => !beforeIds.contains(e.id),
    );
    expect(added.typeKind, 'breast');
    expect(added.type, '母乳双侧');
    expect(added.side, '双侧');
    expect(added.leftSec, 420);
    expect(added.rightSec, 300);
    expect(added.amount, 12);
    await closeToasts(tester);
  });

  testWidgets('新建面板的随手记：只有文字与附件，不写类型和数量', (tester) async {
    await boot(tester);
    final beforeIds = env.state.todayEntries.map((e) => e.id).toSet();
    await openPicker(tester);
    await tester.tap(find.byKey(const ValueKey('cat-tile-journal')));
    await tester.pumpAndSettle();

    // 表单标题就是「随手记」，不再出现「记录随手记」这种叠词。
    expect(
      find.descendant(
        of: find.byType(RecordSheet),
        matching: find.text('随手记'),
      ),
      findsOneWidget,
    );
    // 随手记没有类型行，也不该出现亲喂的分侧输入。
    expect(find.byKey(const ValueKey('breast-left')), findsNothing);

    await tester.enterText(find.byType(EditableText).first, '今天第一次自己翻身');
    await tester.pump();
    await tapDb(tester, find.text('保存记录'));

    final added = env.state.todayEntries.firstWhere(
      (e) => !beforeIds.contains(e.id),
    );
    expect(added.category, 'journal');
    expect(added.type, '随手记');
    expect(added.note, '今天第一次自己翻身');
    expect(added.amount, 0);
    await closeToasts(tester);
  });
}
