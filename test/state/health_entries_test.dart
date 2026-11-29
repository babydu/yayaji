import 'package:flutter_test/flutter_test.dart';
import 'package:yayangji/core/time/day_window.dart';
import 'package:yayangji/data/dao/entry_dao.dart';
import 'package:yayangji/data/models/entry.dart';

import '../helpers/test_env.dart';

Entry _entry({
  required String id,
  required String babyId,
  required String category,
  required DateTime at,
  double amount = 1,
  String unit = '',
  Map<String, String> attrs = const {},
}) {
  final ts = at.millisecondsSinceEpoch;
  return Entry(
    id: id,
    babyId: babyId,
    category: category,
    type: category == 'tooth' ? '乳牙' : '配方奶',
    typeKind: category == 'tooth' ? 'tooth' : 'formula',
    amount: amount,
    unit: unit,
    ts: ts,
    dayKey: parentingDayKey(at),
    attrs: attrs,
    createdAt: ts,
    updatedAt: ts,
  );
}

void main() {
  test('健康事项取全量，不跟着 30 天窗口走', () async {
    final env = await createTestEnv();
    try {
      final babyId = env.state.baby!.id;
      final old = kTestNow.subtract(const Duration(days: 60));
      await EntryDao(env.db.db).insertAll([
        _entry(
          id: 'old-tooth',
          babyId: babyId,
          category: 'tooth',
          at: old,
          unit: '颗',
          attrs: const {'下颌左中切牙': '下颌左中切牙'},
        ),
        _entry(
          id: 'old-milk',
          babyId: babyId,
          category: 'milk',
          at: old,
          amount: 120,
          unit: 'ml',
        ),
      ]);
      // 重新加载，模拟写库后的状态刷新。
      await env.state.load();

      expect(env.state.monthEntries.where((e) => e.id == 'old-tooth'), isEmpty);
      expect(env.state.monthEntries.where((e) => e.id == 'old-milk'), isEmpty);

      final health = env.state.healthEntries;
      expect(health.where((e) => e.id == 'old-tooth'), hasLength(1));
      expect(health.where((e) => e.id == 'old-milk'), isEmpty);
      // 现有样本里的健康事项也都在，不会被窗口过滤掉。
      expect(health.any((e) => e.category == 'tooth'), isTrue);
      expect(health.any((e) => e.category == 'vax'), isTrue);
    } finally {
      await env.dispose();
    }
  });
}
