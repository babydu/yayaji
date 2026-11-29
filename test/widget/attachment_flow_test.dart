import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yayangji/app.dart';
import 'package:yayangji/data/attachment/attachment_store.dart';
import 'package:yayangji/data/models/attachment.dart';
import 'package:yayangji/data/models/entry.dart';

import '../helpers/test_env.dart';

void main() {
  late Directory root;
  late AttachmentStore store;
  late TestEnv env;

  setUp(() async {
    root = await Directory.systemTemp.createTemp('yayangji_att_widget_');
    store = AttachmentStore(baseDirectory: () async => root);
    env = await createTestEnv(attachmentStore: store);
  });

  tearDown(() async {
    await Future<void>.delayed(const Duration(milliseconds: 120));
    await env.dispose();
    if (await root.exists()) await root.delete(recursive: true);
  });

  Future<void> boot(WidgetTester tester) async {
    tester.view.physicalSize = const Size(390, 1600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(YayaApp(state: env.state));
    await tester.pumpAndSettle();
  }

  /// 记录入口只剩底部加号：打开面板再选类别。喂养默认走「瓶喂」入口。
  Future<void> openQuickForm(WidgetTester tester, String key) async {
    await tester.tap(find.bySemanticsLabel('新建记录'));
    await tester.pumpAndSettle();
    final tile = key == 'milk' ? 'milk-bottle' : key;
    await tester.tap(find.byKey(ValueKey('cat-tile-$tile')));
    await tester.pumpAndSettle();
  }

  Future<void> closeToasts(WidgetTester tester) async {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(seconds: 5)),
    );
    await tester.pumpAndSettle();
    await tester.pumpWidget(const SizedBox.shrink());
  }

  testWidgets('记录表单里有附件区：拍照、相册、视频与 6 个上限', (tester) async {
    await boot(tester);
    await openQuickForm(tester, 'milk');

    expect(find.text('记录瓶喂'), findsOneWidget);
    expect(find.text('照片 / 视频'), findsOneWidget);
    expect(find.text('0 / 6'), findsOneWidget);
    expect(find.text('拍照'), findsOneWidget);
    expect(find.text('相册'), findsOneWidget);
    expect(find.text('视频'), findsOneWidget);
    expect(find.textContaining('不保存就不会留下文件'), findsOneWidget);
    expect(find.textContaining('卸载会清空'), findsOneWidget);
  });

  testWidgets('已有 6 个附件时显示 6 / 6，再加会被拦下', (tester) async {
    final now = kTestNow.millisecondsSinceEpoch;
    final entry = Entry(
      id: 'e_six',
      babyId: env.state.baby!.id,
      category: 'milk',
      type: '配方奶',
      typeKind: 'formula',
      amount: 120,
      unit: 'ml',
      ts: now,
      dayKey: '2026-03-18',
      note: '',
      operator: '',
      createdAt: now,
      updatedAt: now,
    );
    await tester.runAsync(() async {
      final refs = <Attachment>[];
      for (var i = 0; i < 6; i++) {
        refs.add(
          await store.putPhoto(
            bytes: Uint8List.fromList(List.filled(16, i + 1)),
            babyId: entry.babyId,
            entryId: entry.id,
          ),
        );
      }
      await env.state.saveEntry(entry, isNew: true, addAttachments: refs);
    });

    await boot(tester);
    await tester.tap(find.text('喂奶 · 配方奶').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('编辑'));
    await tester.pumpAndSettle();
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 200)),
    );
    await tester.pumpAndSettle();

    expect(find.text('6 / 6'), findsOneWidget);
    await tester.tap(find.text('相册'));
    await tester.pumpAndSettle();
    expect(find.text('每条记录最多 6 个附件'), findsOneWidget);
    await closeToasts(tester);
  });
}
