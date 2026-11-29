import 'package:flutter_test/flutter_test.dart';
import 'package:yayangji/core/time/day_window.dart';
import 'package:yayangji/data/dao/entry_dao.dart';
import 'package:yayangji/data/models/entry.dart';

import '../helpers/test_env.dart';

Entry _sleep(String id, String babyId, DateTime start, DateTime end) {
  final startMs = start.millisecondsSinceEpoch;
  final endMs = end.millisecondsSinceEpoch;
  return Entry(
    id: id,
    babyId: babyId,
    category: 'sleep',
    type: '夜间睡眠',
    amount: end.difference(start).inMinutes.toDouble(),
    unit: '分',
    ts: endMs,
    dayKey: parentingDayKey(end),
    startTs: startMs,
    endTs: endMs,
    durationMin: end.difference(start).inMinutes,
    createdAt: endMs,
    updatedAt: endMs,
  );
}

void main() {
  tearDown(() => setDayStartMinutes(kDefaultDayStartMinutes));

  test('跨夜时段在前后两天的 entriesAround 里都能取到', () async {
    final env = await createTestEnv();
    try {
      final babyId = env.state.baby!.id;
      await EntryDao(env.db.db).insert(
        _sleep(
          'cross-night',
          babyId,
          DateTime(2026, 11, 21, 21, 0),
          DateTime(2026, 11, 22, 8, 0),
        ),
      );

      // 归属仍是结束日：21 日列表不包含它，这是按天列表的既有口径。
      final list21 = await env.state.entriesOn('2026-11-21');
      expect(list21.where((e) => e.id == 'cross-night'), isEmpty);

      // 时间轴取相邻两天：21 日与 22 日都能拿到，交给时间轴各自裁窗口。
      final around21 = await env.state.entriesAround('2026-11-21');
      final around22 = await env.state.entriesAround('2026-11-22');
      expect(around21.where((e) => e.id == 'cross-night'), hasLength(1));
      expect(around22.where((e) => e.id == 'cross-night'), hasLength(1));

      final entry = around21.firstWhere((e) => e.id == 'cross-night');
      expect(entry.dayKey, '2026-11-22');
      expect(entry.startTs, DateTime(2026, 11, 21, 21).millisecondsSinceEpoch);
      expect(entry.endTs, DateTime(2026, 11, 22, 8).millisecondsSinceEpoch);
    } finally {
      await env.dispose();
    }
  });
}
