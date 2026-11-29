import 'package:sqflite/sqflite.dart';

import '../models/running_timer.dart';

/// 进行中的时段计时。按宝宝隔离；同一类别在应用层限制为一条。
class RunningTimerDao {
  RunningTimerDao(this.db);

  final Database db;

  Future<List<RunningTimer>> byBaby(String babyId) async {
    final rows = await db.query(
      'running_timers',
      where: 'baby_id = ?',
      whereArgs: [babyId],
      orderBy: 'started_at ASC',
    );
    return [for (final row in rows) RunningTimer.fromRow(row)];
  }

  Future<void> insert(RunningTimer timer) async {
    await db.insert('running_timers', timer.toRow());
  }

  /// 亲喂换侧：只更新当前侧、两侧累计秒与当前段起点。
  Future<int> updateSide({
    required String id,
    required String side,
    required String type,
    required int leftSec,
    required int rightSec,
    required int sideStartedAt,
  }) => db.update(
    'running_timers',
    {
      'side': side,
      'type': type,
      'left_sec': leftSec,
      'right_sec': rightSec,
      'side_started_at': sideStartedAt,
    },
    where: 'id = ?',
    whereArgs: [id],
  );

  Future<int> deleteById(String id) =>
      db.delete('running_timers', where: 'id = ?', whereArgs: [id]);

  Future<int> deleteByCategory(String babyId, String category) => db.delete(
    'running_timers',
    where: 'baby_id = ? AND category = ?',
    whereArgs: [babyId, category],
  );

  /// 删类别时跨宝宝清理，避免留下结束不了的计时。
  Future<int> deleteByCategoryAll(String category) =>
      db.delete('running_timers', where: 'category = ?', whereArgs: [category]);
}
