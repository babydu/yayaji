import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:yayangji/core/media/attachment_limits.dart';
import 'package:yayangji/data/attachment/attachment_store.dart';

void main() {
  late Directory root;
  late AttachmentStore store;

  setUp(() async {
    root = await Directory.systemTemp.createTemp('yayangji_att_');
    store = AttachmentStore(baseDirectory: () async => root);
  });

  tearDown(() async {
    if (await root.exists()) await root.delete(recursive: true);
  });

  Future<List<String>> files() async {
    final list = <String>[];
    await for (final entity in root.list(recursive: true)) {
      if (entity is File) {
        list.add(entity.path.substring(root.path.length + 1));
      }
    }
    list.sort();
    return list;
  }

  test('照片与缩略图原子写入：没有 .tmp 残留', () async {
    final bytes = Uint8List.fromList(List.filled(64, 7));
    final thumb = Uint8List.fromList(List.filled(16, 3));
    final ref = await store.putPhoto(
      bytes: bytes,
      thumbBytes: thumb,
      babyId: 'b1',
      entryId: 'e1',
      width: 1600,
      height: 1200,
    );

    expect(ref.path, startsWith('attachments/b1/e1/'));
    expect(ref.path, endsWith('.jpg'));
    expect(ref.mime, 'image/jpeg');
    expect(ref.bytes, 64);
    expect(ref.thumbPath, thumbPathOf(ref.path));

    final list = await files();
    expect(list, contains(ref.path));
    expect(list, contains(ref.thumbPath));
    expect(list.where((p) => p.endsWith('.tmp')), isEmpty);
    expect(
      await File(await store.absolutePath(ref.path)).readAsBytes(),
      bytes,
    );
  });

  test('草稿改名到记录名下：旧路径消失，内容与缩略图一起搬走', () async {
    final ref = await store.putPhoto(
      bytes: Uint8List.fromList(List.filled(32, 1)),
      thumbBytes: Uint8List.fromList(List.filled(8, 2)),
      babyId: 'b1',
      entryId: 'draft_9',
    );

    final moved = await store.move(ref, babyId: 'b1', entryId: 'e9');
    expect(moved.path, contains('/e9/'));
    expect(moved.entryId, 'e9');
    expect(await store.exists(ref.path), isFalse);
    expect(await store.exists(moved.path), isTrue);
    expect(await store.exists(moved.thumbPath), isTrue);
    expect(moved.thumbPath, thumbPathOf(moved.path));

    final list = await files();
    expect(list.where((p) => p.contains('draft_9')), isEmpty);
  });

  test('删除附件同时清掉缩略图', () async {
    final ref = await store.putPhoto(
      bytes: Uint8List.fromList(List.filled(32, 1)),
      thumbBytes: Uint8List.fromList(List.filled(8, 2)),
      babyId: 'b1',
      entryId: 'e1',
    );
    await store.deleteRef(ref);
    expect(await store.exists(ref.path), isFalse);
    expect(await files(), isEmpty);
  });

  test('取消新建：整目录删除，压缩中途的临时文件也不留', () async {
    final ref = await store.putPhoto(
      bytes: Uint8List.fromList(List.filled(32, 1)),
      thumbBytes: Uint8List.fromList(List.filled(8, 2)),
      babyId: 'b1',
      entryId: 'draft_1',
    );
    final tmp = File(
      await store.absolutePath('attachments/b1/draft_1/half.jpg.tmp'),
    );
    await tmp.parent.create(recursive: true);
    await tmp.writeAsBytes([1, 2, 3]);

    await store.deleteEntryDir('b1', 'draft_1');
    expect(await store.exists(ref.path), isFalse);
    expect(await tmp.exists(), isFalse);
  });

  test('视频原样复制，不转码；超过 50 MB 直接拒绝', () async {
    final source = File('${root.path}/source.mp4');
    final payload = Uint8List.fromList(List.generate(2048, (i) => i % 256));
    await source.writeAsBytes(payload);

    final ref = await store.putVideo(
      sourcePath: source.path,
      size: payload.length,
      mime: 'video/mp4',
      babyId: 'b1',
      entryId: 'e1',
    );
    expect(ref.isVideo, isTrue);
    expect(ref.path, endsWith('.mp4'));
    expect(
      await File(await store.absolutePath(ref.path)).readAsBytes(),
      payload,
    );
    expect(await files(), contains(ref.path));

    await expectLater(
      store.putVideo(
        sourcePath: source.path,
        size: VideoLimits.maxBytes + 1,
        mime: 'video/mp4',
        babyId: 'b1',
        entryId: 'e1',
      ),
      throwsA(
        isA<AttachmentException>().having(
          (e) => e.code,
          'code',
          'video_too_large',
        ),
      ),
    );
  });
}
