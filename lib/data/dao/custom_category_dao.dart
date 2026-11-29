import 'package:sqflite/sqflite.dart';

import '../models/custom_category.dart';

class CustomCategoryDao {
  CustomCategoryDao(this._db);

  final Database _db;

  Future<List<CustomCategory>> all() async {
    final rows = await _db.query(
      'custom_categories',
      orderBy: 'sort_order ASC, created_at ASC',
    );
    if (rows.isEmpty) return const [];
    final ids = rows.map((r) => r['id'] as String).toList();
    final placeholders = List.filled(ids.length, '?').join(',');
    final presetRows = await _db.query(
      'custom_category_presets',
      where: 'custom_category_id IN ($placeholders)',
      whereArgs: ids,
      orderBy: 'sort_order ASC',
    );
    final grouped = <String, List<double>>{};
    for (final row in presetRows) {
      grouped
          .putIfAbsent(row['custom_category_id'] as String, () => <double>[])
          .add(((row['value'] as num?) ?? 0).toDouble());
    }
    return [
      for (final row in rows)
        CustomCategory.fromMap(
          row,
          presets: grouped[row['id'] as String] ?? const [],
        ),
    ];
  }

  /// 类别与常用数量同一事务写入，避免只落一半。
  Future<void> insert(CustomCategory category) async {
    await _db.transaction((txn) async {
      await txn.insert('custom_categories', category.toMap());
      await _writePresets(txn, category);
    });
  }

  Future<void> update(CustomCategory category) async {
    await _db.transaction((txn) async {
      await txn.update(
        'custom_categories',
        category.toMap(),
        where: 'id = ?',
        whereArgs: [category.id],
      );
      await txn.delete(
        'custom_category_presets',
        where: 'custom_category_id = ?',
        whereArgs: [category.id],
      );
      await _writePresets(txn, category);
    });
  }

  /// 只删类别定义与预设；历史记录用 custom_category_id 保留，不级联删除。
  Future<void> delete(String id) async {
    await _db.transaction((txn) async {
      await txn.delete(
        'custom_category_presets',
        where: 'custom_category_id = ?',
        whereArgs: [id],
      );
      await txn.delete('custom_categories', where: 'id = ?', whereArgs: [id]);
    });
  }

  Future<void> _writePresets(
    DatabaseExecutor db,
    CustomCategory category,
  ) async {
    for (var i = 0; i < category.presets.length; i++) {
      await db.insert('custom_category_presets', {
        'custom_category_id': category.id,
        'value': category.presets[i],
        'sort_order': i,
      }, conflictAlgorithm: ConflictAlgorithm.replace);
    }
  }
}
