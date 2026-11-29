import 'package:flutter_test/flutter_test.dart';
import 'package:yayangji/data/categories.dart';
import 'package:yayangji/features/record/record_logic.dart';

import '../helpers/test_env.dart';

void main() {
  late TestEnv env;

  setUp(() async {
    env = await createTestEnv();
  });

  tearDown(() async {
    await env.dispose();
  });

  test('写盘失败会抛出，不假装成功', () async {
    final def = kCategories['water']!;
    final first = buildQuickEntry(
      def: def,
      type: def.types.first,
      last: null,
      babyId: 'baby-yaya',
      id: 'dup-id',
      now: env.state.now,
      operator: '妈妈',
    );
    await env.state.saveEntry(first);
    final before = env.state.todayEntries.length;

    final second = buildQuickEntry(
      def: def,
      type: def.types.first,
      last: null,
      babyId: 'baby-yaya',
      id: 'dup-id',
      now: env.state.now,
      operator: '妈妈',
    );

    await expectLater(env.state.saveEntry(second), throwsA(anything));
    expect(env.state.todayEntries.length, before);
  });

  test('写盘成功后才更新今日列表与上次用量', () async {
    final def = kCategories['water']!;
    final before = env.state.todayEntries.length;
    final entry = buildQuickEntry(
      def: def,
      type: def.types.first,
      last: null,
      babyId: 'baby-yaya',
      id: 'quick-water',
      now: env.state.now,
      operator: '妈妈',
    );

    await env.state.saveEntry(entry);

    expect(env.state.todayEntries.length, before + 1);
    expect(env.state.todayEntries.first.id, 'quick-water');
    expect(env.state.lastUsedPlain(def)?.amount, entry.amount);
  });

  test('quickAdd 自动按上次类型与用量入账', () async {
    final before = env.state.todayEntries.length;
    final entry = await env.state.quickAdd(kCategories['milk']!);
    expect(entry.type, '配方奶');
    expect(entry.amount, 120);
    expect(env.state.todayEntries.length, before + 1);
    expect(env.state.todayEntries.any((e) => e.id == entry.id), isTrue);
  });

  test('删除后今日列表与上次用量快照仍可用', () async {
    final def = kCategories['diaper']!;
    final before = env.state.todayEntries.length;
    final entry = buildQuickEntry(
      def: def,
      type: def.types.first,
      last: null,
      babyId: 'baby-yaya',
      id: 'quick-diaper',
      now: env.state.now,
      operator: '妈妈',
    );
    await env.state.saveEntry(entry);
    await env.state.deleteEntry(entry.id);

    expect(env.state.todayEntries.length, before);
    expect(env.state.todayEntries.any((e) => e.id == entry.id), isFalse);
  });
}
