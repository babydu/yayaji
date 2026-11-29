import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yayangji/app.dart';
import 'package:yayangji/widgets/tooth_chart.dart';

import '../helpers/test_env.dart';

/// 出牙与发育里程碑：放在成长页，写的是现有里程碑表。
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
    await tester.tap(find.byIcon(Icons.trending_up));
    await tester.pumpAndSettle();
  }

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
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
  }

  testWidgets('参考项点一下就记下达成，写进现有里程碑表', (tester) async {
    await boot(tester);
    expect(find.text('里程碑'), findsOneWidget);
    expect(find.text('可以照着记'), findsOneWidget);

    await tester.scrollUntilVisible(find.text('翻身'), 240);
    await tester.pumpAndSettle();
    await tapDb(tester, find.text('翻身'));

    final saved = env.state.milestones.where((m) => m.name == '翻身').toList();
    expect(saved, hasLength(1));
    expect(saved.single.done, isTrue);
    expect(saved.single.date, isNotEmpty);
    // 记过之后不再出现在「可以照着记」里。
    expect(find.textContaining('已记下：翻身'), findsOneWidget);

    await closeToasts(tester);
  });

  testWidgets('出牙卡：点牙位图多选记录，并保留萌出顺序参考', (tester) async {
    await boot(tester);

    final growthTooth = find.byKey(const ValueKey('growth:上颌右中切牙'));
    await tester.scrollUntilVisible(growthTooth, 240);
    await tester.pumpAndSettle();
    expect(find.text('下中切牙'), findsOneWidget);
    expect(find.text('第二乳磨牙'), findsOneWidget);
    expect(find.textContaining('面对孩子看'), findsOneWidget);

    // 点图上的一颗牙直接进入记录表单，且这颗牙已预选。
    await tapDb(tester, growthTooth);
    expect(find.text('记录出牙'), findsOneWidget);
    expect(find.textContaining('已选 1 颗'), findsOneWidget);

    // 表单里再点一颗，两颗一起保存。
    final sheetTooth = find.byKey(const ValueKey('sheet:下颌左中切牙'));
    await tester.ensureVisible(sheetTooth);
    await tester.pumpAndSettle();
    await tapDb(tester, sheetTooth);
    expect(find.textContaining('已选 2 颗'), findsOneWidget);

    await tapDb(tester, find.text('保存记录'));

    expect(env.state.toothEntries, hasLength(1));
    final attrs = env.state.toothEntries.single.attrs.keys;
    expect(attrs, contains('上颌右中切牙'));
    expect(attrs, contains('下颌左中切牙'));
    expect(find.textContaining('已出 2 颗'), findsOneWidget);
    // 已记录的牙位在图上会被标记出来。
    expect(
      find.bySemanticsLabel(RegExp('上颌右中切牙，已记录')),
      findsOneWidget,
    );
    // 出牙记录不再写里程碑，原有的「第一颗乳牙」参考项仍保留在列表里。
    expect(
      env.state.milestones.any((m) => m.name == '第一颗乳牙'),
      isFalse,
    );
    expect(find.text('第一颗乳牙'), findsOneWidget);

    await closeToasts(tester);
  });

  testWidgets('牙位图热区足够大，同一排不重叠、上下排不串', (tester) async {
    await boot(tester);
    final anchor = find.byKey(const ValueKey('growth:上颌右中切牙'));
    await tester.scrollUntilVisible(anchor, 240);
    await tester.pumpAndSettle();

    Rect rectOf(String name) =>
        tester.getRect(find.byKey(ValueKey('growth:$name')));

    for (final p in kToothChartPositions) {
      final r = rectOf(p.name);
      expect(r.height, greaterThanOrEqualTo(40), reason: '${p.name} 高度');
      expect(r.width, greaterThanOrEqualTo(24), reason: '${p.name} 宽度');
    }

    final upper = [for (final p in kToothChartPositions.where((p) => p.upper)) rectOf(p.name)]
      ..sort((a, b) => a.left.compareTo(b.left));
    final lower = [for (final p in kToothChartPositions.where((p) => !p.upper)) rectOf(p.name)]
      ..sort((a, b) => a.left.compareTo(b.left));
    for (var i = 1; i < upper.length; i++) {
      expect(upper[i].left, greaterThanOrEqualTo(upper[i - 1].right - 0.5),
          reason: '上颌第 ${i + 1} 个热区压住了前一个');
    }
    for (var i = 1; i < lower.length; i++) {
      expect(lower[i].left, greaterThanOrEqualTo(lower[i - 1].right - 0.5),
          reason: '下颌第 ${i + 1} 个热区压住了前一个');
    }
    for (final a in upper) {
      for (final b in lower) {
        expect(a.overlaps(b), isFalse, reason: '上下排热区重叠：$a / $b');
      }
    }

    // 面对孩子看：孩子的右侧在屏幕左侧，上排在下排之上。
    expect(
      rectOf('上颌右中切牙').center.dx,
      lessThan(rectOf('上颌左中切牙').center.dx),
      reason: '上颌右中切牙应画在中线左侧',
    );
    expect(
      rectOf('下颌右第二乳磨牙').center.dx,
      lessThan(rectOf('下颌左第二乳磨牙').center.dx),
      reason: '下颌右侧牙位应整体在屏幕左半边',
    );
    expect(
      rectOf('上颌右中切牙').center.dy,
      lessThan(rectOf('下颌右中切牙').center.dy),
      reason: '上颌应排在下颌上方',
    );
  });
}
