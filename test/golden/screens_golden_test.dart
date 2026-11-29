import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yayangji/app.dart';
import 'package:yayangji/features/shell/home_shell.dart';

import '../helpers/test_env.dart';

/// golden 截图统一 390×844（iPhone 14 逻辑尺寸，也是原型校验尺寸）。
void main() {
  late TestEnv env;

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await loadTestFonts();
  });

  setUp(() async {
    env = await createTestEnv();
  });

  tearDown(() async {
    await Future<void>.delayed(const Duration(milliseconds: 60));
    await env.dispose();
  });

  Future<void> pumpApp(WidgetTester tester, {String theme = 'light'}) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    if (theme != 'light') {
      // setTheme 会写库，必须在真实异步环境里跑，否则会被 fake async 卡住。
      await tester.runAsync(() => env.state.setTheme(theme));
    }
    await tester.pumpWidget(YayaApp(state: env.state));
    await tester.pumpAndSettle();
  }

  Future<void> expectScreen(WidgetTester tester, String name) async {
    await expectLater(
      find.byType(HomeShell),
      matchesGoldenFile('goldens/$name.png'),
    );
  }

  testWidgets('今日 · 暖砂', (tester) async {
    await pumpApp(tester);
    await expectScreen(tester, 'today_light');
  });

  testWidgets('今日 · 青岚', (tester) async {
    await pumpApp(tester, theme: 'cool');
    await expectScreen(tester, 'today_cool');
  });

  testWidgets('今日 · 夜览', (tester) async {
    await pumpApp(tester, theme: 'night');
    await expectScreen(tester, 'today_night');
  });

  testWidgets('今日 · 松影', (tester) async {
    await pumpApp(tester, theme: 'forest');
    await expectScreen(tester, 'today_forest');
  });

  testWidgets('趋势 · 暖砂', (tester) async {
    await pumpApp(tester);
    await tester.tap(find.byIcon(Icons.bar_chart));
    await tester.pumpAndSettle();
    await expectScreen(tester, 'trend_light');
  });

  testWidgets('健康 · 暖砂', (tester) async {
    await pumpApp(tester);
    await tester.tap(find.byIcon(Icons.schedule));
    await tester.pumpAndSettle();
    await expectScreen(tester, 'health_light');
  });

  testWidgets('成长 · 暖砂', (tester) async {
    await pumpApp(tester);
    await tester.tap(find.byIcon(Icons.trending_up));
    await tester.pumpAndSettle();
    await expectScreen(tester, 'growth_light');
  });

  testWidgets('我的 · 暖砂', (tester) async {
    await pumpApp(tester);
    // 顶栏改成单行后只剩名字与天数，点名字进个人中心。
    await tester.tap(find.text('芽芽').first);
    await tester.pumpAndSettle();
    await expectScreen(tester, 'me_light');
  });

  Future<void> openSheetFromPicker(WidgetTester tester, String key) async {
    await tester.tap(find.bySemanticsLabel('新建记录'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(ValueKey('cat-tile-$key')));
    await tester.pumpAndSettle();
  }

  testWidgets('记录表单 · 喂奶 · 暖砂', (tester) async {
    await pumpApp(tester);
    await openSheetFromPicker(tester, 'milk-bottle');
    expect(find.text('记录瓶喂'), findsOneWidget);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/record_milk_light.png'),
    );
  });

  testWidgets('记录表单 · 体温 · 夜览', (tester) async {
    await pumpApp(tester, theme: 'night');
    await openSheetFromPicker(tester, 'temp');
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/record_temp_night.png'),
    );
  });

  testWidgets('记录面板 · 类别网格 · 暖砂', (tester) async {
    await pumpApp(tester);
    await tester.tap(find.bySemanticsLabel('新建记录'));
    await tester.pumpAndSettle();
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/picker_light.png'),
    );
  });

  testWidgets('今日 · 状态栏 + 手势条安全区', (tester) async {
    await pumpApp(tester);
    // 模拟刘海屏状态栏 24、手势条 34：顶栏只让出一次状态栏，
    // 内容到导航条之间也不会多出重复留白。
    tester.view.padding = const FakeViewPadding(top: 24, bottom: 34);
    addTearDown(tester.view.resetPadding);
    await tester.pumpAndSettle();
    await expectScreen(tester, 'today_inset_light');
  });
}
