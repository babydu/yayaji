import 'package:sqflite/sqflite.dart';

/// 「上次用量」快照，用于首页快记与表单默认值。
class LastUsed {
  const LastUsed({
    required this.type,
    required this.amount,
    required this.unit,
    this.attrs = const {},
  });

  final String type;
  final double amount;
  final String unit;
  final Map<String, String> attrs;
}

/// last_used 表：主键 (baby_id, category)。
/// 这里把 [bucket] 写进 category 列（如 `milk:bottle`），
/// 与 Web 版「按宝宝 + 类型桶记忆」一致，不需要改 schema。
class LastUsedDao {
  LastUsedDao(this._db);

  final Database _db;

  Future<LastUsed?> read(String babyId, String bucket) async {
    final rows = await _db.query(
      'last_used',
      where: 'baby_id = ? AND category = ?',
      whereArgs: [babyId, bucket],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    final row = rows.first;
    final attrRows = await _db.query(
      'last_used_attrs',
      where: 'baby_id = ? AND category = ?',
      whereArgs: [babyId, bucket],
    );
    final attrs = <String, String>{};
    for (final a in attrRows) {
      final key = (a['attr_key'] as String?) ?? '';
      if (key.isEmpty) continue;
      attrs[key] = (a['attr_value'] as String?) ?? key;
    }
    return LastUsed(
      type: (row['type'] as String?) ?? '',
      amount: ((row['amount'] as num?) ?? 0).toDouble(),
      unit: (row['unit'] as String?) ?? '',
      attrs: attrs,
    );
  }

  /// 一次读出该宝宝所有桶，供首页快记提示与表单默认值使用。
  Future<Map<String, LastUsed>> readAll(String babyId) async {
    final rows = await _db.query('last_used', where: 'baby_id = ?', whereArgs: [babyId]);
    if (rows.isEmpty) return const {};
    final attrRows = await _db.query(
      'last_used_attrs',
      where: 'baby_id = ?',
      whereArgs: [babyId],
    );
    final grouped = <String, Map<String, String>>{};
    for (final a in attrRows) {
      final key = (a['attr_key'] as String?) ?? '';
      if (key.isEmpty) continue;
      grouped.putIfAbsent((a['category'] as String?) ?? '', () => {})[key] =
          (a['attr_value'] as String?) ?? key;
    }
    final out = <String, LastUsed>{};
    for (final row in rows) {
      final bucket = (row['category'] as String?) ?? '';
      out[bucket] = LastUsed(
        type: (row['type'] as String?) ?? '',
        amount: ((row['amount'] as num?) ?? 0).toDouble(),
        unit: (row['unit'] as String?) ?? '',
        attrs: grouped[bucket] ?? const {},
      );
    }
    return out;
  }

  Future<void> write(
    String babyId,
    String bucket, {
    required String type,
    required double amount,
    required String unit,
    Map<String, String> attrs = const {},
    required int nowMs,
  }) async {
    await _db.insert(
      'last_used',
      {
        'baby_id': babyId,
        'category': bucket,
        'type': type,
        'amount': amount,
        'unit': unit,
        'updated_at': nowMs,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
    await _db.delete(
      'last_used_attrs',
      where: 'baby_id = ? AND category = ?',
      whereArgs: [babyId, bucket],
    );
    if (attrs.isEmpty) return;
    final batch = _db.batch();
    attrs.forEach((key, value) {
      batch.insert('last_used_attrs', {
        'baby_id': babyId,
        'category': bucket,
        'attr_key': key,
        'attr_value': value,
      });
    });
    await batch.commit(noResult: true);
  }
}
