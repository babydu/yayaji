import 'package:sqflite/sqflite.dart';

import '../models/entry.dart';

class EntryDao {
  EntryDao(this._db);

  final Database _db;

  Future<List<Entry>> byDay(String babyId, String dayKey) async {
    final rows = await _db.query(
      'entries',
      where: 'baby_id = ? AND day_key = ?',
      whereArgs: [babyId, dayKey],
      orderBy: 'ts DESC, created_at DESC',
    );
    return _hydrate(rows);
  }

  /// 全量取几类记录（健康事项用），按时间倒序。
  Future<List<Entry>> byCategories(
    String babyId,
    List<String> categories,
  ) async {
    if (categories.isEmpty) return const [];
    final marks = List.filled(categories.length, '?').join(', ');
    final rows = await _db.query(
      'entries',
      where: 'baby_id = ? AND category IN ($marks)',
      whereArgs: [babyId, ...categories],
      orderBy: 'ts DESC, created_at DESC',
    );
    return _hydrate(rows);
  }

  /// 一次取多天的记录。时间轴需要前后各一天，才能画出跨夜时段在本窗口的
  /// 重叠部分。
  Future<List<Entry>> byDayKeys(String babyId, List<String> dayKeys) async {
    if (dayKeys.isEmpty) return const [];
    final marks = List.filled(dayKeys.length, '?').join(', ');
    final rows = await _db.query(
      'entries',
      where: 'baby_id = ? AND day_key IN ($marks)',
      whereArgs: [babyId, ...dayKeys],
      orderBy: 'ts DESC, created_at DESC',
    );
    return _hydrate(rows);
  }

  /// [fromTs, toTs) 区间内的记录，统计只用绝对时间戳。
  Future<List<Entry>> between(String babyId, int fromTs, int toTs) async {
    final rows = await _db.query(
      'entries',
      where: 'baby_id = ? AND ts >= ? AND ts < ?',
      whereArgs: [babyId, fromTs, toTs],
      orderBy: 'ts ASC',
    );
    return _hydrate(rows);
  }

  /// 按天聚合某个指标，供长区间的周期对比用。
  ///
  /// 只返回 `day_key → 数值`，不把整条记录读进来；口径与 [DayStats] 对齐：
  /// 亲喂、日晒、睡眠按「逐条取整后累加」而不是先加再取整。
  Future<Map<String, double>> dailyMetricSums({
    required String babyId,
    required String fromKey,
    required String toKey,
    required String metricKey,
  }) async {
    final spec = _metricAggSpec(metricKey);
    if (spec == null) return const {};
    final rows = await _db.rawQuery(
      'SELECT day_key AS d, ${spec.expr} AS v FROM entries '
      "WHERE baby_id = ? AND day_key >= ? AND day_key <= ? AND ${spec.where} "
      'GROUP BY day_key',
      [babyId, fromKey, toKey, ...spec.args],
    );
    return {
      for (final row in rows)
        if (row['d'] is String && row['v'] != null)
          row['d']! as String: (row['v'] as num).toDouble(),
    };
  }

  /// 指标在数据库里的取数方式；不支持的指标（快照、体温）返回 null。
  ({String expr, String where, List<Object> args})? _metricAggSpec(
    String metricKey,
  ) {
    switch (metricKey) {
      case 'bottle':
        return (
          expr: 'SUM(amount)',
          where: "category = 'milk' AND type_kind = 'bottle'",
          args: const [],
        );
      case 'breast':
        return (
          expr: 'SUM(CAST(ROUND(amount) AS INTEGER))',
          where: "category = 'milk' AND type_kind = 'breast'",
          args: const [],
        );
      case 'solid':
        return (
          expr: 'SUM(amount)',
          where: "category = 'milk' AND type_kind = 'solid'",
          args: const [],
        );
      case 'feed':
        return (
          expr: 'COUNT(*)',
          where: "category = 'milk'",
          args: const [],
        );
      case 'sleep':
        return (
          expr: 'SUM(CASE WHEN duration_min IS NOT NULL AND duration_min > 0 '
              'THEN duration_min ELSE CAST(ROUND(amount) AS INTEGER) END)',
          where: "category = 'sleep' AND type_kind NOT IN ('wake', 'awake')",
          args: const [],
        );
      case 'diaper':
        return (
          expr: 'COUNT(*)',
          where: "category = 'diaper'",
          args: const [],
        );
      case 'pee':
        return (
          expr: 'COUNT(*)',
          where: "category = 'diaper' AND type_kind = 'pee'",
          args: const [],
        );
      case 'poop':
        return (
          expr: 'COUNT(*)',
          where: "category = 'diaper' AND type_kind = 'poop'",
          args: const [],
        );
      case 'water':
        return (
          expr: 'SUM(amount)',
          where: "category = 'water'",
          args: const [],
        );
      case 'sun':
        return (
          expr: 'SUM(CAST(ROUND(amount) AS INTEGER))',
          where: "category = 'sun' AND type_kind = 'outdoor'",
          args: const [],
        );
      case 'temp':
        return (
          expr: 'MAX(amount)',
          where: "category = 'temp'",
          args: const [],
        );
      case 'med':
        return (
          expr: 'COUNT(*)',
          where: "category = 'med'",
          args: const [],
        );
      case 'care':
        return (
          expr: 'COUNT(*)',
          where: "category = 'care'",
          args: const [],
        );
    }
    if (metricKey.startsWith('custom:')) {
      final id = metricKey.substring('custom:'.length);
      return (
        expr: 'SUM(amount)',
        where: "category = 'custom' AND custom_category_id = ?",
        args: [id],
      );
    }
    return null;
  }

  /// 最新一条「奶」记录：只含亲喂与瓶喂，辅食不参与喂养间隔提醒。
  Future<Entry?> latestMilkFeed(String babyId) async {
    final rows = await _db.query(
      'entries',
      where: "baby_id = ? AND category = 'milk' "
          "AND type_kind IN ('bottle', 'breast')",
      whereArgs: [babyId],
      orderBy: 'ts DESC',
      limit: 1,
    );
    final list = await _hydrate(rows);
    return list.isEmpty ? null : list.first;
  }

  /// 最新一条测量记录（成长页用）。
  Future<Entry?> latestByCategory(String babyId, String category) async {
    final rows = await _db.query(
      'entries',
      where: 'baby_id = ? AND category = ?',
      whereArgs: [babyId, category],
      orderBy: 'ts DESC',
      limit: 1,
    );
    final list = await _hydrate(rows);
    return list.isEmpty ? null : list.first;
  }

  /// 某个类别的全部记录（成长曲线的测量点、疫苗计划都要全量）。
  Future<List<Entry>> byCategory(String babyId, String category) async {
    final rows = await _db.query(
      'entries',
      where: 'baby_id = ? AND category = ?',
      whereArgs: [babyId, category],
      orderBy: 'ts ASC',
    );
    return _hydrate(rows);
  }

  /// 导出用：全量记录（含所有宝宝），属性一次性读出，避免逐条查询。
  Future<List<Entry>> all() async {
    final rows = await _db.query('entries', orderBy: 'ts ASC, created_at ASC');
    if (rows.isEmpty) return const [];
    final attrRows = await _db.query('entry_attrs');
    final grouped = <String, Map<String, String>>{};
    for (final row in attrRows) {
      grouped
          .putIfAbsent(row['entry_id'] as String, () => <String, String>{})[
          row['attr_key'] as String] = (row['attr_value'] as String?) ?? '';
    }
    return rows
        .map((row) => Entry.fromMap(
              row,
              attrs: grouped[row['id'] as String] ?? const {},
            ))
        .toList();
  }

  /// 主表与属性表同一事务：要么整条落盘，要么一条都不落。
  Future<void> insert(Entry entry) async {
    await save(entry, isNew: true);
  }

  /// 允许调用方把记录、属性与附件引用放进同一个事务。
  Future<void> save(
    Entry entry, {
    required bool isNew,
    DatabaseExecutor? executor,
  }) async {
    if (executor != null) {
      await _save(executor, entry, isNew);
      return;
    }
    await _db.transaction((txn) => _save(txn, entry, isNew));
  }

  Future<void> _save(DatabaseExecutor db, Entry entry, bool isNew) async {
    if (isNew) {
      await db.insert('entries', entry.toMap());
    } else {
      await db.update(
        'entries',
        entry.toMap(),
        where: 'id = ?',
        whereArgs: [entry.id],
      );
      await db.delete('entry_attrs', where: 'entry_id = ?', whereArgs: [entry.id]);
    }
    await _writeAttrs(db, entry);
  }

  Future<void> insertAll(List<Entry> entries) async {
    await _db.transaction((txn) async {
      for (final entry in entries) {
        await txn.insert('entries', entry.toMap());
        await _writeAttrs(txn, entry);
      }
    });
  }

  Future<void> update(Entry entry) async {
    await save(entry, isNew: false);
  }

  Future<void> delete(String id) async {
    await _db.delete('entries', where: 'id = ?', whereArgs: [id]);
  }

  Future<int> count(String babyId) async {
    final rows = await _db.rawQuery(
      'SELECT COUNT(*) AS c FROM entries WHERE baby_id = ?',
      [babyId],
    );
    return (rows.first['c'] as int?) ?? 0;
  }

  /// 每个类别（含自定义类别）最近一次记录的时间戳，给类别面板排序用。
  Future<Map<String, int>> lastTsByKey(String babyId) async {
    final rows = await _db.rawQuery(
      'SELECT category, custom_category_id, MAX(ts) AS last_ts '
      'FROM entries WHERE baby_id = ? '
      'GROUP BY category, custom_category_id',
      [babyId],
    );
    final result = <String, int>{};
    for (final row in rows) {
      final category = (row['category'] as String?) ?? '';
      if (category.isEmpty) continue;
      final customId = (row['custom_category_id'] as String?) ?? '';
      final key = category == 'custom' && customId.isNotEmpty
          ? 'custom:$customId'
          : category;
      result[key] = ((row['last_ts'] as num?) ?? 0).toInt();
    }
    return result;
  }

  Future<void> _writeAttrs(DatabaseExecutor db, Entry entry) async {
    if (entry.attrs.isEmpty) return;
    final batch = db.batch();
    entry.attrs.forEach((key, value) {
      batch.insert(
        'entry_attrs',
        {'entry_id': entry.id, 'attr_key': key, 'attr_value': value},
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    });
    await batch.commit(noResult: true);
  }

  Future<List<Entry>> _hydrate(List<Map<String, Object?>> rows) async {
    if (rows.isEmpty) return const [];
    final ids = rows.map((r) => r['id'] as String).toList();
    final placeholders = List.filled(ids.length, '?').join(',');
    final attrRows = await _db.query(
      'entry_attrs',
      where: 'entry_id IN ($placeholders)',
      whereArgs: ids,
    );
    final grouped = <String, Map<String, String>>{};
    for (final row in attrRows) {
      grouped
          .putIfAbsent(row['entry_id'] as String, () => <String, String>{})[
          row['attr_key'] as String] = (row['attr_value'] as String?) ?? '';
    }
    return rows
        .map((row) => Entry.fromMap(
              row,
              attrs: grouped[row['id'] as String] ?? const {},
            ))
        .toList();
  }
}
