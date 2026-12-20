import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yayangji/app.dart';
import 'package:yayangji/core/consent_store.dart';
import 'package:yayangji/core/theme/tokens.dart';
import 'package:yayangji/core/theme/yaya_theme.dart';
import 'package:yayangji/features/consent/consent_page.dart';

import '../helpers/test_env.dart';

void main() {
  TestEnv? env;

  setUp(() async {
    env = await createTestEnv();
  });

  tearDown(() async {
    await Future<void>.delayed(const Duration(milliseconds: 80));
    await env?.dispose();
    env = null;
  });
  testWidgets('未勾选时不能同意，勾选后才进入应用', (tester) async {
    var accepted = 0;
    var exited = 0;
    await tester.pumpWidget(
      MaterialApp(
        theme: buildYayaTheme(AppTokens.sand),
        home: ConsentPage(
          onAccept: () => accepted++,
          onExit: () => exited++,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('开始前请阅读'), findsOneWidget);
    final agree = find.widgetWithText(FilledButton, '同意并开始使用');
    expect(tester.widget<FilledButton>(agree).onPressed, isNull);

    await tester.tap(find.byType(Checkbox));
    await tester.pumpAndSettle();
    expect(tester.widget<FilledButton>(agree).onPressed, isNotNull);
    await tester.tap(agree);
    await tester.pumpAndSettle();
    expect(accepted, 1);
    expect(exited, 0);
  });

  testWidgets('不同意提供只读查看与退出两条出口', (tester) async {
    var accepted = 0;
    var exited = 0;
    await tester.pumpWidget(
      MaterialApp(
        theme: buildYayaTheme(AppTokens.sand),
        home: ConsentPage(
          onAccept: () => accepted++,
          onExit: () => exited++,
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('不同意'));
    await tester.pumpAndSettle();
    expect(find.text('需要同意后才能使用'), findsOneWidget);
    expect(find.text('查看隐私政策'), findsOneWidget);
    expect(find.text('退出应用'), findsOneWidget);

    await tester.tap(find.text('退出应用'));
    await tester.pumpAndSettle();
    expect(exited, 1);
    expect(accepted, 0);
  });

  testWidgets('隐私政策入口在四步内可达且能读到正文', (tester) async {
    await tester.pumpWidget(YayaApp(state: env!.state));
    await tester.pumpAndSettle();

    // 1. 我的；2. 关于芽芽记；3. 隐私政策。
    await tester.tap(find.byKey(const ValueKey('header-profile')));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('简介、隐私政策与用户协议'), 300);
    await tester.tap(find.text('简介、隐私政策与用户协议'));
    await tester.pumpAndSettle();
    expect(find.text('数据和隐私'), findsOneWidget);
    expect(find.text('yayaji@foxzzz.site'), findsOneWidget);

    await tester.tap(find.text('隐私政策'));
    await tester.pumpAndSettle();
    expect(find.textContaining('1.0.0'), findsWidgets);
  });

  test('同意状态按隐私政策版本持久化', () async {
    final dir = await Directory.systemTemp.createTemp('yaya_consent_');
    addTearDown(() => dir.delete(recursive: true));
    final store = ConsentStore(directory: () async => dir);

    expect(await store.readAcceptedVersion(), isNull);
    await store.accept('1.0');
    expect(await store.readAcceptedVersion(), '1.0');
  });
}
