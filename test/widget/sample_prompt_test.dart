import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:yayaji/app.dart';
import 'package:yayaji/data/attachment/attachment_store.dart';
import 'package:yayaji/data/db/app_database.dart';
import 'package:yayaji/state/app_state.dart';

import '../helpers/test_env.dart';

void main() {
  late Directory temp;
  late AppDatabase db;
  late AppState state;

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  setUp(() async {
    temp = await Directory.systemTemp.createTemp('yaya_prompt_');
    db = await AppDatabase.open(path: inMemoryDatabasePath, enableSeed: false);
    state = AppState(
      db,
      clock: () => kTestNow,
      attachmentStore: AttachmentStore(baseDirectory: () async => temp),
    );
    await state.load();
  });

  tearDown(() async {
    state.dispose();
    await db.close();
    if (temp.existsSync()) await temp.delete(recursive: true);
  });

  testWidgets('空库首次启动提供加载示例数据与从空白开始两个选择', (tester) async {
    await tester.pumpWidget(YayaApp(state: state));
    await tester.pumpAndSettle();

    expect(find.text('欢迎使用芽芽记'), findsOneWidget);
    expect(find.text('加载示例数据'), findsOneWidget);
    expect(find.text('从空白开始'), findsOneWidget);

    // 关掉弹窗路由，避免后续用例残留弹窗。
    await tester.tap(find.text('从空白开始'));
    await tester.pump(const Duration(milliseconds: 300));
  });

  testWidgets('已有宝宝就不再弹首启说明', (tester) async {
    await tester.runAsync(state.startBlankData);
    await tester.pumpWidget(YayaApp(state: state));
    await tester.pumpAndSettle();

    expect(find.text('欢迎使用芽芽记'), findsNothing);
    expect(find.text('今日概览'), findsOneWidget);
  });

  testWidgets('我的页面展示示例数据卡片与导入清除按钮', (tester) async {
    await tester.runAsync(state.startBlankData);
    await tester.pumpWidget(YayaApp(state: state));
    await tester.pumpAndSettle();
    await tester.tap(find.text('我的宝宝').first);
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.text('示例数据'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();

    expect(find.text('示例数据'), findsOneWidget);
    expect(find.text('导入示例数据'), findsOneWidget);
    expect(find.text('清除示例数据'), findsOneWidget);
  });
}
