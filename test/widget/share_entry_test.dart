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

  Future<void> settleDayLoad(WidgetTester tester) async {
    await tester.pumpAndSettle();
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 150)),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('今日页分享收进概览卡长按，历史日同样可用', (tester) async {
    await boot(tester);

    expect(find.byKey(const ValueKey('overview-share')), findsOneWidget);

    await tester.drag(find.byType(PageView), const Offset(360, 0));
    await settleDayLoad(tester);

    expect(find.text('当日概览'), findsOneWidget);
    expect(find.byKey(const ValueKey('overview-share')), findsOneWidget);

    // 顶栏箭头已去掉，回今天用反向滑动。
    await tester.drag(find.byType(PageView), const Offset(-360, 0));
    await settleDayLoad(tester);
    expect(find.text('今日概览'), findsOneWidget);
    expect(find.byKey(const ValueKey('overview-share')), findsOneWidget);
  });

  testWidgets('分享入口不再常驻图标，长按概览才打开勾选面板', (tester) async {
    await boot(tester);

    expect(find.byIcon(Icons.ios_share), findsNothing);
    expect(find.text('今日概览'), findsOneWidget);

    await tester.longPress(find.byKey(const ValueKey('overview-share')));
    await tester.pumpAndSettle();
    expect(find.byType(BottomSheet), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('分享前弹出勾选面板，全部取消后禁用生成', (tester) async {
    await boot(tester);
    await tester.longPress(find.byKey(const ValueKey('overview-share')));
    await tester.pumpAndSettle();

    final sheet = find.byType(BottomSheet);
    expect(sheet, findsOneWidget);
    for (final title in ['数字概览', '分类数据', '今日小结', '记录明细']) {
      expect(
        find.descendant(of: sheet, matching: find.text(title)),
        findsOneWidget,
      );
    }
    expect(
      find.descendant(of: sheet, matching: find.text('生成分享图')),
      findsOneWidget,
    );

    for (final title in ['数字概览', '分类数据', '今日小结', '记录明细']) {
      await tester.tap(
        find.descendant(of: sheet, matching: find.text(title)),
      );
      await tester.pumpAndSettle();
    }

    final button = tester.widget<FilledButton>(
      find.widgetWithText(FilledButton, '生成分享图'),
    );
    expect(button.onPressed, isNull);
    expect(find.text('至少勾选一项内容才能分享'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
