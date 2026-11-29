import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:yayangji/core/theme/tokens.dart';
import 'package:yayangji/core/theme/yaya_theme.dart';
import 'package:yayangji/features/me/avatar_editor_sheet.dart';

Uint8List _source() {
  final image = img.Image(width: 120, height: 80);
  img.fill(image, color: img.ColorRgb8(90, 140, 160));
  return Uint8List.fromList(img.encodeJpg(image));
}

Widget _host(void Function(BuildContext) onOpen) => MaterialApp(
  theme: buildYayaTheme(AppTokens.sand),
  home: Scaffold(
    body: Builder(
      builder: (context) => Center(
        child: TextButton(
          onPressed: () => onOpen(context),
          child: const Text('打开编辑器'),
        ),
      ),
    ),
  ),
);

Future<void> _open(WidgetTester tester, void Function(BuildContext) onOpen) async {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(_host(onOpen));
  await tester.tap(find.text('打开编辑器'));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('左右转 90° 后预览方向跟着变，重置回到初始', (tester) async {
    await _open(
      tester,
      (context) => showAvatarEditor(
        context,
        source: _source(),
        imageWidth: 120,
        imageHeight: 80,
      ),
    );

    expect(find.text('编辑头像'), findsOneWidget);
    RotatedBox box() =>
        tester.widget<RotatedBox>(find.byType(RotatedBox).first);
    expect(box().quarterTurns, 0);

    await tester.tap(find.text('向右转'));
    await tester.pump();
    expect(box().quarterTurns, 1);

    await tester.tap(find.text('向左转'));
    await tester.pump();
    await tester.tap(find.text('向左转'));
    await tester.pump();
    expect(box().quarterTurns, 3);

    await tester.tap(find.byTooltip('重置'));
    await tester.pump();
    expect(box().quarterTurns, 0);
  });

  testWidgets('取消直接返回 null，不产生任何结果', (tester) async {
    Uint8List? result;
    var closed = false;
    await _open(tester, (context) async {
      result = await showAvatarEditor(
        context,
        source: _source(),
        imageWidth: 120,
        imageHeight: 80,
      );
      closed = true;
    });
    await tester.tap(find.text('取消'));
    await tester.pumpAndSettle();
    expect(closed, isTrue);
    expect(result, isNull);
  });

  testWidgets('窄屏 320 下取景框与按钮不溢出', (tester) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      _host(
        (context) => showAvatarEditor(
          context,
          source: _source(),
          imageWidth: 120,
          imageHeight: 80,
        ),
      ),
    );
    await tester.tap(find.text('打开编辑器'));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.byKey(const ValueKey('avatar-save')), findsOneWidget);
    expect(find.text('向右转'), findsOneWidget);
  });
}
