import 'package:flutter_test/flutter_test.dart';
import 'package:yayaji/data/categories.dart';
import 'package:yayaji/data/dao/milestone_dao.dart';
import 'package:yayaji/data/models/baby.dart';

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

  test('清除示例与移除头像都保留预产期与自定义配色', () async {
    final env = await createTestEnv();
    addTearDown(env.dispose);
    final state = env.state;
    final baby = state.baby!;
    await state.updateBaby(
      Baby(
        id: baby.id,
        name: baby.name,
        gender: baby.gender,
        birth: baby.birth,
        dueDate: '2026-01-10',
        avatarPath: baby.avatarPath,
        color: '#123456',
        sortOrder: baby.sortOrder,
      ),
    );

    await state.clearSampleData();
    expect(state.baby!.dueDate, '2026-01-10');
    expect(state.baby!.color, '#123456');
    expect(state.baby!.avatarPath, isEmpty);

    await state.updateBaby(
      Baby(
        id: state.baby!.id,
        name: state.baby!.name,
        gender: state.baby!.gender,
        birth: state.baby!.birth,
        dueDate: state.baby!.dueDate,
        avatarPath: 'avatars/fake.jpg',
        color: state.baby!.color,
        sortOrder: state.baby!.sortOrder,
      ),
    );
    await state.removeBabyAvatar(state.baby!);
    expect(state.baby!.dueDate, '2026-01-10');
    expect(state.baby!.color, '#123456');
  });
}
