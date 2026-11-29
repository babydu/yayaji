import 'package:sqflite/sqflite.dart';

import '../models/attachment.dart';
import '../models/baby_photo.dart';

class AttachmentDao {
  AttachmentDao(this._db);

  final Database _db;

  /// 某个宝宝所有记录里的照片，按记录时间倒序；视频不进来。
  Future<List<BabyPhoto>> photosByBaby(String babyId) async {
    final rows = await _db.rawQuery(
      '''
      SELECT a.*, e.ts AS entry_ts, e.category AS entry_category
      FROM attachments a
      JOIN entries e ON e.id = a.entry_id
      WHERE e.baby_id = ? AND (a.mime = '' OR a.mime LIKE 'image/%')
        AND a.in_album = 1
      ORDER BY e.ts DESC, a.created_at DESC
      ''',
      [babyId],
    );
    return [
      for (final row in rows)
        BabyPhoto(
          attachment: Attachment.fromMap(row),
          entryTs: (row['entry_ts'] as int?) ?? 0,
          category: (row['entry_category'] as String?) ?? '',
        ),
    ];
  }

  Future<List<Attachment>> byEntry(String entryId) async {
    final rows = await _db.query(
      'attachments',
      where: 'entry_id = ?',
      whereArgs: [entryId],
      orderBy: 'created_at ASC, id ASC',
    );
    return rows.map(Attachment.fromMap).toList();
  }

  /// 导出用：全量附件引用。
  Future<List<Attachment>> all() async {
    final rows = await _db.query('attachments', orderBy: 'created_at ASC, id ASC');
    return rows.map(Attachment.fromMap).toList();
  }

  Future<void> insertAll(List<Attachment> items, {DatabaseExecutor? executor}) async {
    if (items.isEmpty) return;
    final db = executor ?? _db;
    final batch = db.batch();
    for (final item in items) {
      batch.insert(
        'attachments',
        item.toMap(),
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    }
    await batch.commit(noResult: true);
  }

  Future<void> deleteByEntry(String entryId, {DatabaseExecutor? executor}) async {
    final db = executor ?? _db;
    await db.delete('attachments', where: 'entry_id = ?', whereArgs: [entryId]);
  }
}
