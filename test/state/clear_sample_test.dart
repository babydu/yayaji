import 'package:flutter_test/flutter_test.dart';
import 'package:yayangji/data/categories.dart';
import 'package:yayangji/data/dao/milestone_dao.dart';

import '../helpers/test_env.dart';

void main() {
  test('清除示例只删示例记录与种子里程碑，真实记录与档案都保留', () async {
    final env = await createTestEnv();
    addTearDown(env.dispose);
    final state = env.state;

    final sampleCount = state.totalEntries;
    expect(sampleCount, greaterThan(20), reason: '示例数据本身要有内容');
    expect((await MilestoneDao(env.db.db).all()).length, 3);

    // 用户自己记一条，清除后必须还在。
    final real = await state.quickAdd(kCategories['milk']!);
    expect(state.totalEntries, sampleCount + 1);

    final removed = await state.clearSampleData();
    expect(removed, sampleCount);
    expect(state.totalEntries, 1);
    expect(state.todayEntries.single.id, real.id);
    expect(await MilestoneDao(env.db.db).all(), isEmpty);

    // 宝宝档案、家人、设置、上次用量不受影响。
    expect(state.baby!.name, '芽芽');
    expect(state.babies.length, 1);
    expect(state.familyMembers.length, 2);
    expect(state.lastUsedPlain(kCategories['milk']!), isNotNull);
    expect(state.themeChoice, isNotEmpty);

    // 再次启动不会把示例补回来。
    await state.load();
    expect(state.totalEntries, 1);
  });

  test('没有示例数据时清除返回 0，不报错', () async {
    final env = await createTestEnv();
    addTearDown(env.dispose);
    await env.state.clearSampleData();
    final again = await env.state.clearSampleData();
    expect(again, 0);
    expect(env.state.totalEntries, 0);
  });
}
