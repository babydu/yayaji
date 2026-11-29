import 'package:flutter_test/flutter_test.dart';

import '../helpers/test_env.dart';
import 'package:yayangji/core/time/day_window.dart';
import 'package:yayangji/data/dao/entry_dao.dart';
import 'package:yayangji/data/models/entry.dart';

Entry _entry(String id, DateTime at, String babyId) {
  final ts = at.millisecondsSinceEpoch;
  return Entry(
    id: id,
    babyId: babyId,
    category: 'diaper',
    type: '尿尿',
    typeKind: 'pee',
    amount: 1,
    unit: '次',
    ts: ts,
    dayKey: parentingDayKey(at),
    createdAt: ts,
    updatedAt: ts,
  );
}

void main() {
  tearDown(() => setDayStartMinutes(kDefaultDayStartMinutes));

  test('默认 06:00 换日：05:30 的尿裤算前一天', () async {
    final env = await createTestEnv();
    try {
      final at = DateTime(2026, 3, 18, 5, 30);
      expect(env.state.dayStartMinutes, 360);
      expect(parentingDayKey(at), '2026-03-17');
      expect(dayStartOf('2026-03-17').hour, 6);
    } finally {
      await env.dispose();
    }
  });

  test('改成 05:00 后历史记录的 day_key 立即重算', () async {
    final env = await createTestEnv();
    try {
      await EntryDao(env.db.db).insert(
        _entry('dr-1', DateTime(2026, 3, 18, 5, 30), env.state.baby!.id),
      );
      await env.state.load();

      final updated = await env.state.changeDayStart(300);
      expect(updated, greaterThanOrEqualTo(1));
      expect(env.state.dayStartMinutes, 300);
      expect(dayStartOf('2026-03-18').hour, 5);

      final rows = await env.db.db.query(
        'entries',
        columns: ['day_key', 'ts'],
        where: 'id = ?',
        whereArgs: ['dr-1'],
      );
      expect(rows.single['day_key'], '2026-03-18');
      expect(
        rows.single['ts'],
        DateTime(2026, 3, 18, 5, 30).millisecondsSinceEpoch,
        reason: '时间戳本身不能改',
      );
      expect(shiftDayKey('2026-03-01', -1), '2026-02-28');
    } finally {
      await env.dispose();
    }
  });

  test('改回 06:00 时归日恢复，记录一条不少', () async {
    final env = await createTestEnv();
    try {
      await EntryDao(env.db.db).insert(
        _entry('dr-2', DateTime(2026, 3, 18, 5, 30), env.state.baby!.id),
      );
      await env.state.load();
      final before = (await env.db.db.rawQuery(
        'SELECT COUNT(*) AS c FROM entries',
      ))
          .first['c'] as int;

      await env.state.changeDayStart(300);
      await env.state.changeDayStart(360);

      final rows = await env.db.db.query(
        'entries',
        columns: ['day_key'],
        where: 'id = ?',
        whereArgs: ['dr-2'],
      );
      expect(rows.single['day_key'], '2026-03-17');
      final after = (await env.db.db.rawQuery(
        'SELECT COUNT(*) AS c FROM entries',
      ))
          .first['c'] as int;
      expect(after, before);
    } finally {
      await env.dispose();
    }
  });

  test('进程跨过换日时刻后 reloadIfDayChanged 会重载今天', () async {
    var now = DateTime(2026, 3, 18, 20);
    final env = await createTestEnv(clock: () => now);
    try {
      expect(env.state.todayKey, '2026-03-18');
      expect(env.state.todayEntries, isNotEmpty);

      // 同一天内重复调用是零开销的早退。
      await env.state.reloadIfDayChanged();
      expect(env.state.todayKey, '2026-03-18');

      now = DateTime(2026, 3, 19, 7);
      await env.state.reloadIfDayChanged();
      expect(env.state.todayKey, '2026-03-19');
      expect(
        env.state.todayEntries.any((e) => e.dayKey == '2026-03-18'),
        isFalse,
        reason: '换日后不能还显示昨天的记录',
      );
    } finally {
      await env.dispose();
    }
  });

  test('换日时间写入 settings，重新加载后仍然生效', () async {
    final env = await createTestEnv();
    try {
      await env.state.changeDayStart(330);
      expect(env.state.setting('dayStartMin'), '330');

      await env.state.load();
      expect(env.state.dayStartMinutes, 330);
      expect(dayStartOf('2026-03-18').minute, 30);
    } finally {
      await env.dispose();
    }
  });
}
