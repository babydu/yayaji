import 'package:sqflite/sqflite.dart';

import '../models/milestone.dart';

class MilestoneDao {
  MilestoneDao(this._db);

  final Database _db;

  Future<List<Milestone>> byBaby(String babyId) async {
    final rows = await _db.query(
      'milestones',
      where: 'baby_id = ?',
      whereArgs: [babyId],
      orderBy: 'done DESC, date DESC, created_at ASC',
    );
    return rows.map(Milestone.fromMap).toList();
  }

  /// 导出用：全部宝宝的里程碑。
  Future<List<Milestone>> all() async {
    final rows = await _db.query(
      'milestones',
      orderBy: 'baby_id ASC, created_at ASC, id ASC',
    );
    return rows.map(Milestone.fromMap).toList();
  }

  /// 达成 / 修改一条里程碑。id 已存在时覆盖，创建时间保持不变。
  Future<void> upsert(Milestone milestone) async {
    final existing = await _db.query(
      'milestones',
      columns: ['created_at'],
      where: 'id = ?',
      whereArgs: [milestone.id],
      limit: 1,
    );
    final stamp = DateTime.now().millisecondsSinceEpoch;
    await _db.insert(
      'milestones',
      {
        'id': milestone.id,
        'baby_id': milestone.babyId,
        'name': milestone.name,
        'done': milestone.done ? 1 : 0,
        'date': milestone.date,
        'note': milestone.note,
        'created_at': existing.isEmpty
            ? stamp
            : (existing.first['created_at'] as int? ?? stamp),
        'updated_at': stamp,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  /// 取消达成：只删这一条，交给内置参考项重新变成「待记录」。
  Future<void> remove(String id) async {
    await _db.delete('milestones', where: 'id = ?', whereArgs: [id]);
  }
}
