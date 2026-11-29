import 'package:sqflite/sqflite.dart';

import '../models/baby.dart';

class BabyDao {
  BabyDao(this._db);

  final Database _db;

  Future<List<Baby>> all() async {
    final rows = await _db.query('babies', orderBy: 'sort_order ASC, created_at ASC');
    return rows.map(Baby.fromMap).toList();
  }

  Future<Baby?> byId(String id) async {
    final rows = await _db.query('babies', where: 'id = ?', whereArgs: [id], limit: 1);
    if (rows.isEmpty) return null;
    return Baby.fromMap(rows.first);
  }

  Future<void> insert(Baby baby) async {
    final now = DateTime.now().millisecondsSinceEpoch;
    await _db.insert('babies', {
      ...baby.toMap(),
      'created_at': now,
      'updated_at': now,
    });
  }

  Future<void> update(Baby baby) async {
    await _db.update(
      'babies',
      {
        ...baby.toMap(),
        'updated_at': DateTime.now().millisecondsSinceEpoch,
      },
      where: 'id = ?',
      whereArgs: [baby.id],
    );
  }

  /// 外键级联：该宝宝的记录、里程碑、计时与 last_used 一并删除。
  Future<void> delete(String id) async {
    await _db.delete('babies', where: 'id = ?', whereArgs: [id]);
  }
}
