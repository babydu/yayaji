import 'package:sqflite/sqflite.dart' show ConflictAlgorithm, Database, DatabaseExecutor;

import '../models/attr_option.dart';

class AttrOptionDao {
  AttrOptionDao(this._db);

  final Database _db;

  Future<List<AttrOption>> all() async {
    final rows = await _db.query(
      'attr_options',
      orderBy: 'category_key, attr_id, sort_order, created_at',
    );
    return [for (final row in rows) AttrOption.fromMap(row)];
  }

  Future<void> insert(AttrOption option, {DatabaseExecutor? executor}) async {
    await (executor ?? _db).insert(
      'attr_options',
      option.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> setDeleted(
    String categoryKey,
    String attrId,
    String value,
    bool deleted,
  ) async {
    await _db.update(
      'attr_options',
      {'deleted': deleted ? 1 : 0, 'updated_at': DateTime.now().millisecondsSinceEpoch},
      where: 'category_key = ? AND attr_id = ? AND value = ?',
      whereArgs: [categoryKey, attrId, value],
    );
  }
}
