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
    await Future<void>.delayed(const Duration(milliseconds: 80));
    await env.dispose();
  });

  testWidgets('设置页按分组展示，折叠卡默认收起', (tester) async {
    await tester.pumpWidget(YayaApp(state: env.state));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('header-profile')));
    await tester.pumpAndSettle();

    expect(find.text('宝宝档案'), findsWidgets);
    expect(find.text('提醒与通知'), findsWidgets);
    expect(find.text('显示与单位'), findsWidgets);
    expect(find.text('数据'), findsWidgets);
    expect(find.text('关于'), findsWidgets);

    // 折叠状态下家庭成员列表不渲染。
    expect(find.text('妈妈'), findsNothing);
    await tester.tap(find.text('家庭成员').last);
    await tester.pumpAndSettle();
    expect(find.text('妈妈'), findsOneWidget);
  });

  testWidgets('页面说明可就地关闭，关于里仍保留全文并可恢复', (tester) async {
    await tester.pumpWidget(YayaApp(state: env.state));
    await tester.pumpAndSettle();
    expect(find.textContaining('不设任何隐藏基数'), findsOneWidget);

    // 就地关闭「今日概览」这条，两档选项都在。
    await tester.tap(find.byKey(const ValueKey('hint-close-today.overview')));
    await tester.pumpAndSettle();
    expect(find.text('先关掉'), findsOneWidget);
    expect(find.text('永久不再提示'), findsOneWidget);
    await tester.runAsync(() async {
      await tester.tap(find.text('先关掉'));
      await Future<void>.delayed(const Duration(milliseconds: 200));
    });
    await tester.pumpAndSettle();
    expect(find.textContaining('不设任何隐藏基数'), findsNothing);

    // 进「我的」：关于里仍保留全文，并且可以按条恢复。
    await tester.tap(find.byKey(const ValueKey('header-profile')));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('口径与说明'), 300);
    expect(find.textContaining('不设任何隐藏基数'), findsOneWidget);
    expect(find.text('恢复显示'), findsOneWidget);
    await tester.runAsync(() async {
      await tester.tap(find.text('恢复显示'));
      await Future<void>.delayed(const Duration(milliseconds: 200));
    });
    await tester.pumpAndSettle();
    expect(env.state.hintVisible('today.overview'), isTrue);
  });

  testWidgets('永久不再提示后，仍可在关于里恢复', (tester) async {
    await tester.pumpWidget(YayaApp(state: env.state));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('hint-close-today.overview')));
    await tester.pumpAndSettle();
    await tester.runAsync(() async {
      await tester.tap(find.text('永久不再提示'));
      await Future<void>.delayed(const Duration(milliseconds: 200));
    });
    await tester.pumpAndSettle();
    expect(env.state.hintVisible('today.overview'), isFalse);
    expect(env.state.hintPermanentlyOff('today.overview'), isTrue);

    await tester.tap(find.byKey(const ValueKey('header-profile')));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('口径与说明'), 300);
    expect(find.text('恢复显示'), findsOneWidget);
    await tester.runAsync(() async {
      await tester.tap(find.text('恢复显示'));
      await Future<void>.delayed(const Duration(milliseconds: 200));
    });
    await tester.pumpAndSettle();
    expect(env.state.hintVisible('today.overview'), isTrue);
    expect(env.state.hintPermanentlyOff('today.overview'), isFalse);
  });

  testWidgets('新建自定义类别后出现在加号面板里', (tester) async {
    // 表单内容较长，用高一点的画布，避免测试里反复滚动。
    tester.view.physicalSize = const Size(500, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(YayaApp(state: env.state));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('header-profile')));
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(find.text('自定义类别'), 280);
    await tester.tap(find.text('自定义类别'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('新建类别'));
    await tester.pumpAndSettle();
    expect(find.text('新建自定义类别'), findsOneWidget);

    await tester.enterText(find.byType(TextField).first, '拍嗝');
    await tester.pump();

    await tester.ensureVisible(find.text('创建类别'));
    await tester.pumpAndSettle();
    await tester.runAsync(() async {
      await tester.tap(find.widgetWithText(FilledButton, '创建类别'));
      await Future<void>.delayed(const Duration(milliseconds: 320));
    });
    await tester.pumpAndSettle();

    expect(env.state.customCategories, hasLength(1));
    expect(env.state.customCategories.single.label, '拍嗝');
    expect(env.state.customCategories.single.home, isTrue);

    await tester.tap(find.bySemanticsLabel('新建记录'));
    await tester.pumpAndSettle();
    // 自定义类别在网格里以图标 + 名称出现；设置页里也有一条同名记录，限定在网格内找。
    expect(
      find.descendant(of: find.byType(GridView), matching: find.text('拍嗝')),
      findsOneWidget,
    );

    // 让 SnackBar 计时器在卸载前走完，避免测试结束时还有挂起的计时器。
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(seconds: 5)),
    );
    await tester.pumpAndSettle();
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('重名类别在表单内被拦下，不关闭表单', (tester) async {
    tester.view.physicalSize = const Size(500, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.runAsync(() async {
      await env.state.addCustomCategory(
        label: '拍嗝',
        icon: '🍼',
        color: 'milk',
        measure: 'count',
        unit: '次',
        step: 1,
        amount: 1,
        span: false,
        presets: const [1],
        home: false,
      );
    });

    await tester.pumpWidget(YayaApp(state: env.state));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('header-profile')));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('自定义类别'), 280);
    await tester.tap(find.text('自定义类别'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('新建类别'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField).first, '拍嗝');
    await tester.ensureVisible(find.text('创建类别'));
    await tester.pumpAndSettle();
    await tester.runAsync(() async {
      await tester.tap(find.widgetWithText(FilledButton, '创建类别'));
      await Future<void>.delayed(const Duration(milliseconds: 200));
    });
    await tester.pumpAndSettle();

    expect(find.text('已经有同名的类别了'), findsOneWidget);
    expect(find.text('新建自定义类别'), findsOneWidget);
    expect(env.state.customCategories, hasLength(1));
  });
}
