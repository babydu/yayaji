import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:path/path.dart' as p;
import 'package:yayangji/core/media/avatar_image.dart';
import 'package:yayangji/data/attachment/attachment_store.dart';

import '../helpers/test_env.dart';

void main() {
  late Directory root;
  late AttachmentStore store;
  late TestEnv env;

  setUp(() async {
    root = await Directory.systemTemp.createTemp('yayangji_avatar_');
    store = AttachmentStore(baseDirectory: () async => root);
    env = await createTestEnv(attachmentStore: store);
  });

  tearDown(() async {
    await env.dispose();
    if (await root.exists()) await root.delete(recursive: true);
  });

  test('头像居中裁成正方形并压缩为 256×256 JPEG', () {
    final source = img.Image(width: 400, height: 200);
    img.fill(source, color: img.ColorRgb8(120, 80, 60));
    final bytes = encodeAvatar(
      Uint8List.fromList(img.encodePng(source)),
    );
    expect(bytes, isNotNull);
    final out = img.decodeJpg(bytes!)!;
    expect(out.width, 256);
    expect(out.height, 256);
    expect(bytes[0], 0xFF);
    expect(bytes[1], 0xD8);
  });

  test('头像写入私有目录，移除后文件一起清掉', () async {
    final baby = env.state.baby!;
    final bytes = encodeAvatar(
      Uint8List.fromList(
        img.encodePng(img.Image(width: 50, height: 50)),
      ),
    )!;

    expect(await env.state.saveBabyAvatar(baby, bytes), isNull);
    final saved = env.state.baby!;
    expect(saved.avatarPath, startsWith('avatars/'));
    expect(
      await File(await store.absolutePath(saved.avatarPath)).exists(),
      isTrue,
    );

    await env.state.removeBabyAvatar(saved);
    expect(env.state.baby!.avatarPath, isEmpty);
    expect(
      await File(await store.absolutePath(saved.avatarPath)).exists(),
      isFalse,
    );
  });

  test('删除宝宝会整目录清掉该宝宝的照片与视频', () async {
    final state = env.state;
    await state.addBaby(name: '二宝', birth: '');
    final second = state.baby!.id;

    final rel = 'attachments/$second/e1/photo.jpg';
    final file = File(await store.absolutePath(rel));
    await file.parent.create(recursive: true);
    await file.writeAsBytes([1, 2, 3]);
    expect(await file.exists(), isTrue);

    expect(await state.deleteBaby(second), isNull);
    expect(await file.exists(), isFalse);
    expect(
      await Directory(p.join(root.path, 'attachments', second)).exists(),
      isFalse,
    );
  });

  test('顺时针转 90° 与预览方向一致：左红右蓝 → 上红下蓝', () {
    final source = img.Image(width: 2, height: 1);
    source.setPixelRgb(0, 0, 255, 0, 0);
    source.setPixelRgb(1, 0, 0, 0, 255);

    final rotated = rotateAvatarQuarters(source, 1);
    expect(rotated.width, 1);
    expect(rotated.height, 2);
    final top = rotated.getPixel(0, 0);
    final bottom = rotated.getPixel(0, 1);
    expect(top.r, greaterThan(top.b));
    expect(bottom.b, greaterThan(bottom.r));
  });

  test('取景框换算：居中裁短边，放大后裁中心', () {
    const crop = AvatarCrop();
    final centered = avatarSourceSquare(
      imageWidth: 400,
      imageHeight: 200,
      crop: crop,
    );
    expect(centered.side, 200);
    expect(centered.x, 100);
    expect(centered.y, 0);

    final zoomed = avatarSourceSquare(
      imageWidth: 400,
      imageHeight: 200,
      crop: const AvatarCrop(zoom: 2),
    );
    expect(zoomed.side, 100);
    expect(zoomed.x, 150);
    expect(zoomed.y, 50);
  });

  test('预览排版与裁切共用一套换算，平移会被夹紧不露白', () {
    final base = avatarPreviewLayout(
      imageWidth: 400,
      imageHeight: 200,
      viewport: 200,
      crop: const AvatarCrop(),
    );
    expect(base.width, 400);
    expect(base.height, 200);
    expect(base.left, -100);
    expect(base.top, 0);

    // 横向最多只能移 (400-200)/2 = 100，取景框左缘正好贴住图片左缘。
    final shifted = avatarPreviewLayout(
      imageWidth: 400,
      imageHeight: 200,
      viewport: 200,
      crop: const AvatarCrop(offsetX: 99),
    );
    expect(shifted.left, closeTo(0, 0.01));

    // 同样的平移量换到导出：裁切框贴住图片左边，不会越界。
    final square = avatarSourceSquare(
      imageWidth: 400,
      imageHeight: 200,
      crop: const AvatarCrop(offsetX: 99),
    );
    expect(square.x, 0);
    expect(square.side, 200);
  });

  test('导出按 zoom 只取画面中心那一块', () {
    final source = img.Image(width: 4, height: 4);
    for (var y = 0; y < 4; y++) {
      for (var x = 0; x < 4; x++) {
        final top = y < 2;
        final left = x < 2;
        source.setPixelRgb(
          x,
          y,
          left && top ? 220 : 20,
          !left && top ? 220 : 20,
          left && !top ? 220 : 20,
        );
      }
    }
    final bytes = encodeAvatar(
      Uint8List.fromList(img.encodePng(source)),
      crop: const AvatarCrop(zoom: 2),
    );
    expect(bytes, isNotNull);
    final out = img.decodeJpg(bytes!)!;
    expect(out.width, 256);
    expect(out.height, 256);
    // 源图中心 2×2：左上偏红、右上偏绿、左下偏蓝、右下三色都低。
    final tl = out.getPixel(64, 64);
    final tr = out.getPixel(192, 64);
    final bl = out.getPixel(64, 192);
    final br = out.getPixel(192, 192);
    expect(tl.r, greaterThan(tl.g));
    expect(tr.g, greaterThan(tr.r));
    expect(bl.b, greaterThan(bl.g));
    expect(br.r, lessThan(100));
    expect(br.g, lessThan(100));
    expect(br.b, lessThan(100));
  });
}
