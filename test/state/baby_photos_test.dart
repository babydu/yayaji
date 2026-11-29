import 'package:flutter_test/flutter_test.dart';
import 'package:yayangji/core/time/day_window.dart';
import 'package:yayangji/data/dao/attachment_dao.dart';
import 'package:yayangji/data/dao/entry_dao.dart';
import 'package:yayangji/data/models/attachment.dart';
import 'package:yayangji/data/models/entry.dart';

import '../helpers/test_env.dart';

void main() {
  test('成长相册只取照片，并带上记录时间与类别', () async {
    final env = await createTestEnv();
    addTearDown(env.dispose);

    final babyId = env.state.baby!.id;
    final at = kTestNow.subtract(const Duration(days: 120));
    final ts = at.millisecondsSinceEpoch;
    await EntryDao(env.db.db).insert(
      Entry(
        id: 'photo-entry',
        babyId: babyId,
        category: 'milk',
        type: '配方奶',
        typeKind: 'bottle',
        amount: 150,
        unit: 'ml',
        ts: ts,
        dayKey: parentingDayKey(at),
        createdAt: ts,
        updatedAt: ts,
      ),
    );
    await AttachmentDao(env.db.db).insertAll([
      Attachment(
        id: 'photo-1',
        entryId: 'photo-entry',
        path: 'attachments/x/photo-entry/photo-1.jpg',
        thumbPath: 'attachments/x/photo-entry/photo-1.thumb.jpg',
        mime: 'image/jpeg',
        createdAt: ts,
      ),
      Attachment(
        id: 'video-1',
        entryId: 'photo-entry',
        path: 'attachments/x/photo-entry/video-1.mp4',
        mime: 'video/mp4',
        createdAt: ts + 1,
      ),
    ]);

    final photos = await env.state.babyPhotos();
    expect(photos.map((p) => p.attachment.id), contains('photo-1'));
    expect(photos.map((p) => p.attachment.id), isNot(contains('video-1')));

    final photo = photos.firstWhere((p) => p.attachment.id == 'photo-1');
    expect(photo.category, 'milk');
    expect(photo.entryTs, ts);
    expect(photo.dateTime, at);
  });

  test('标记为不计入相册的照片不进成长相册，但仍属于这条记录', () async {
    final env = await createTestEnv();
    addTearDown(env.dispose);

    final babyId = env.state.baby!.id;
    final at = kTestNow;
    final ts = at.millisecondsSinceEpoch;
    await EntryDao(env.db.db).insert(
      Entry(
        id: 'diaper-entry',
        babyId: babyId,
        category: 'diaper',
        type: '拉屎',
        typeKind: 'poop',
        amount: 0,
        unit: '',
        ts: ts,
        dayKey: parentingDayKey(at),
        createdAt: ts,
        updatedAt: ts,
      ),
    );
    final dao = AttachmentDao(env.db.db);
    await dao.insertAll([
      Attachment(
        id: 'album-photo',
        entryId: 'diaper-entry',
        path: 'attachments/x/diaper-entry/album-photo.jpg',
        mime: 'image/jpeg',
        createdAt: ts,
      ),
      Attachment(
        id: 'private-photo',
        entryId: 'diaper-entry',
        path: 'attachments/x/diaper-entry/private-photo.jpg',
        mime: 'image/jpeg',
        createdAt: ts + 1,
        inAlbum: false,
      ),
    ]);

    // 老数据没有 in_album 字段时按计入相册处理。
    expect(
      Attachment.fromMap({
        'id': 'legacy',
        'entry_id': 'diaper-entry',
        'path': 'a.jpg',
        'thumb_path': null,
        'mime': 'image/jpeg',
        'width': null,
        'height': null,
        'bytes': null,
        'created_at': ts,
      }).inAlbum,
      isTrue,
    );

    final photos = await env.state.babyPhotos();
    expect(photos.map((p) => p.attachment.id), contains('album-photo'));
    expect(photos.map((p) => p.attachment.id), isNot(contains('private-photo')));

    // 记录本身仍然保留两张附件，只是相册不展示标记过的那张。
    final all = await dao.byEntry('diaper-entry');
    expect(all.map((a) => a.id), containsAll(['album-photo', 'private-photo']));
  });
}
