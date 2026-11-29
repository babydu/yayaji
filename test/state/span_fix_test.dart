import 'package:flutter_test/flutter_test.dart';
import 'package:yayangji/core/time/day_window.dart';
import 'package:yayangji/data/dao/entry_dao.dart';
import 'package:yayangji/data/models/entry.dart';

import '../helpers/test_env.dart';

Entry _breast(
  String id,
  String babyId,
  DateTime end, {
  int? spanMin,
  required double amount,
  int? durationMin,
}) {
  final ts = end.millisecondsSinceEpoch;
  final start = spanMin == null ? null : end.subtract(Duration(minutes: spanMin));
  return Entry(
    id: id,
    babyId: babyId,
    category: 'milk',
    type: '母乳左',
    typeKind: 'breast',
    amount: amount,
    unit: '分',
    ts: ts,
    dayKey: parentingDayKey(end),
    startTs: start?.millisecondsSinceEpoch,
    endTs: start == null ? null : ts,
    durationMin: durationMin,
    createdAt: ts,
    updatedAt: ts,
  );
}

void main() {
  tearDown(() => setDayStartMinutes(kDefaultDayStartMinutes));

  test('老数据时长与起止时间冲突时，以起止时间为准做一次性对账', () async {
    final env = await createTestEnv();
    try {
      final end = DateTime(2026, 3, 18, 15, 0);
      await EntryDao(env.db.db).insert(
        _breast(
          'old-span-1',
          env.state.baby!.id,
          end,
          spanMin: 30,
          amount: 12, // 旧版「时长」输入框落库的值
          durationMin: 12,
        ),
      );
      // 模拟从旧版本升级：清掉对账标记后重新加载。
      await env.db.db.delete(
        'settings',
        where: 'key = ?',
        whereArgs: ['spanFix'],
      );
      await env.state.load();

      final row = (await env.db.db.query(
        'entries',
        where: 'id = ?',
        whereArgs: ['old-span-1'],
      ))
          .single;
      expect(row['amount'], 30.0);
      expect(row['duration_min'], 30);
      expect(row['ts'], end.millisecondsSinceEpoch, reason: '时间戳不能动');
      expect(row['day_key'], parentingDayKey(end), reason: '归日不能动');
      expect(env.state.setting('spanFix'), '1');

      final entry = env.state.todayEntries.firstWhere(
        (e) => e.id == 'old-span-1',
      );
      expect(entry.amount, 30);
      expect(entry.durationMin, 30);
    } finally {
      await env.dispose();
    }
  });

  test('只有时长、没有起止时间的老记录保持原样', () async {
    final env = await createTestEnv();
    try {
      await EntryDao(env.db.db).insert(
        _breast(
          'old-plain-1',
          env.state.baby!.id,
          DateTime(2026, 3, 18, 16, 0),
          amount: 18,
          durationMin: null,
        ),
      );
      await env.db.db.delete(
        'settings',
        where: 'key = ?',
        whereArgs: ['spanFix'],
      );
      await env.state.load();

      final row = (await env.db.db.query(
        'entries',
        where: 'id = ?',
        whereArgs: ['old-plain-1'],
      ))
          .single;
      expect(row['amount'], 18.0);
      expect(row['start_ts'], isNull);
      expect(row['end_ts'], isNull);
      expect(row['duration_min'], isNull);
    } finally {
      await env.dispose();
    }
  });

  test('对账只跑一次：标记写入后不再改写后来的记录', () async {
    final env = await createTestEnv();
    try {
      final dao = EntryDao(env.db.db);
      await env.db.db.delete(
        'settings',
        where: 'key = ?',
        whereArgs: ['spanFix'],
      );
      await env.state.load();
      expect(env.state.setting('spanFix'), '1');

      final end = DateTime(2026, 3, 18, 17, 0);
      await dao.insert(
        _breast(
          'later-1',
          env.state.baby!.id,
          end,
          spanMin: 40,
          amount: 25,
          durationMin: 25,
        ),
      );
      await env.state.load();

      final row = (await env.db.db.query(
        'entries',
        where: 'id = ?',
        whereArgs: ['later-1'],
      ))
          .single;
      expect(row['amount'], 25.0, reason: '一次性对账不覆盖之后的写入');
    } finally {
      await env.dispose();
    }
  });
}
