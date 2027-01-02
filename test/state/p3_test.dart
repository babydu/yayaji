import 'package:flutter_test/flutter_test.dart';
import 'package:yayaji/core/time/day_window.dart';
import 'package:yayaji/data/categories.dart';
import 'package:yayaji/data/dao/entry_dao.dart';
import 'package:yayaji/data/models/baby.dart';
import 'package:yayaji/data/models/entry.dart';
import 'package:yayaji/features/record/record_logic.dart';

import '../helpers/test_env.dart';

void main() {
  group('多宝宝隔离', () {
    test('新建后自动切换，记录、统计与里程碑都为空', () async {
      final env = await createTestEnv();
      final state = env.state;
      final original = state.baby!.id;
      expect(state.todayEntries.length, 16);

      final err = await state.addBaby(
        name: '二宝',
        birth: '2025-03-18',
        gender: '男宝',
      );
      expect(err, isNull);
      expect(state.baby!.name, '二宝');
      expect(state.todayEntries, isEmpty);
      expect(state.todayTotals.isEmpty, isTrue);
      expect(state.milestones, isEmpty);
      expect(state.toothEntries, isEmpty);

      await state.switchBaby(original);
      expect(state.baby!.id, original);
      expect(state.todayEntries.length, 16);

      await env.dispose();
    });

    test('删除当前宝宝会切到剩余档案，最后一个不能删', () async {
      final env = await createTestEnv();
      final state = env.state;
      await state.addBaby(name: '二宝', birth: '');
      final created = state.baby!.id;

      final err = await state.deleteBaby(created);
      expect(err, isNull);
      expect(state.babies.length, 1);
      expect(state.baby!.name, '芽芽');
      expect(state.todayEntries.length, 16);

      expect(await state.deleteBaby(state.baby!.id), '至少保留一个宝宝档案');
      await env.dispose();
    });

    test('上次用量按宝宝隔离', () async {
      final env = await createTestEnv();
      final state = env.state;
      final water = categoryDefOf('water')!;
      final type = water.byValue('白开水')!;
      expect(state.lastUsedFor(water, type), isNotNull);

      await state.addBaby(name: '二宝', birth: '');
      expect(state.lastUsedFor(water, type), isNull);

      await state.switchBaby(state.babies.first.id);
      expect(state.lastUsedFor(water, type)?.amount, 30);
      await env.dispose();
    });
  });

  group('喂养提醒取数', () {
    test('只认亲喂与瓶喂，最新一条辅食不会重置两顿奶间隔', () async {
      final env = await createTestEnv();
      final state = env.state;
      final ts = kTestNow.millisecondsSinceEpoch;
      await EntryDao(env.db.db).insert(
        Entry(
          id: 'solid-late',
          babyId: state.baby!.id,
          category: 'milk',
          type: '辅食',
          typeKind: 'solid',
          amount: 50,
          unit: 'g',
          ts: ts,
          dayKey: parentingDayKey(kTestNow),
          createdAt: ts,
          updatedAt: ts,
        ),
      );
      await state.load();

      // 今天最新的一条确实是辅食，但提醒取数要跳过它。
      expect(state.todayEntries.first.id, 'solid-late');
      final last = await state.latestMilkFeedEntry();
      expect(last, isNotNull);
      expect(last!.typeKind, anyOf('bottle', 'breast'));
      expect(last.id, isNot('solid-late'));

      await env.dispose();
    });
  });

  group('家庭成员', () {
    test('名字去重、默认记录人可切换，删除默认人后回落第一位', () async {
      final env = await createTestEnv();
      final state = env.state;
      expect(state.operatorOptions, ['妈妈', '爸爸']);
      expect(state.defaultOperator, '妈妈');

      expect(await state.addFamilyMember('妈妈'), isNotNull);
      expect(await state.addFamilyMember('   '), isNotNull);
      expect(await state.addFamilyMember('奶奶', role: '夜班'), isNull);
      expect(state.operatorOptions, contains('奶奶'));

      await state.setDefaultOperator('奶奶');
      expect(state.defaultOperator, '奶奶');

      final grandma = state.familyMembers.firstWhere((m) => m.name == '奶奶');
      expect(await state.removeFamilyMember(grandma.id), isNull);
      expect(state.operatorOptions, isNot(contains('奶奶')));
      expect(state.defaultOperator, '妈妈');
      await env.dispose();
    });

    test('至少保留一位家庭成员', () async {
      final env = await createTestEnv();
      final state = env.state;
      final ids = state.familyMembers.map((m) => m.id).toList();
      expect(await state.removeFamilyMember(ids.last), isNull);
      expect(
        await state.removeFamilyMember(ids.first),
        '至少保留一位家庭成员',
      );
      expect(state.operatorOptions.length, 1);
      await env.dispose();
    });
  });

  group('母乳手填元数据', () {
    test('按侧拆秒，编辑时保留手工累计', () {
      final left = breastMeta(typeValue: '母乳左', minutes: 12);
      expect(left.side, '左');
      expect(left.leftSec, 720);
      expect(left.rightSec, 0);

      final both = breastMeta(typeValue: '母乳双侧', minutes: 10);
      expect(both.leftSec + both.rightSec, 600);

      final old = Entry(
        id: 'x',
        babyId: 'b',
        category: 'milk',
        type: '母乳双侧',
        typeKind: 'breast',
        amount: 9,
        unit: '分',
        ts: 0,
        dayKey: '2026-03-18',
        side: '双侧',
        leftSec: 300,
        rightSec: 240,
        createdAt: 0,
        updatedAt: 0,
      );
      final kept = breastMeta(typeValue: '母乳双侧', minutes: 9, old: old);
      expect(kept.leftSec, 300);
      expect(kept.rightSec, 240);
    });
  });

  group('宝宝出生日期与预产期互斥及去重', () {
    test('未出生宝宝 birth 为空、dueDate 保留，ageLabel 显示未出生', () async {
      final env = await createTestEnv();
      addTearDown(env.dispose);
      final state = env.state;
      final err = await state.addBaby(
        name: '三宝',
        birth: '',
        dueDate: '2026-06-01',
      );
      expect(err, isNull);
      expect(state.baby!.birth, isEmpty);
      expect(state.baby!.dueDate, '2026-06-01');
      expect(state.ageLabel, '未出生');
    });

    test('拒绝未来出生日期、预产期不早于出生日期与非法日期', () async {
      final env = await createTestEnv();
      addTearDown(env.dispose);
      final state = env.state;
      expect(await state.addBaby(name: '未来宝', birth: '2026-03-19'), '出生日期不能晚于今天');
      expect(await state.addBaby(name: '乱序宝', birth: '2026-02-10', dueDate: '2026-02-10'), '预产期须早于出生日期');
      expect(await state.addBaby(name: '格式错', birth: '2026-02-30'), isNotNull);
    });

    test('同名或同出生日期重复建档被拦截，编辑自身不误判', () async {
      final env = await createTestEnv();
      addTearDown(env.dispose);
      final state = env.state;
      expect(await state.addBaby(name: '二宝', birth: '2025-05-01'), isNull);
      final count = state.babies.length;
      expect(await state.addBaby(name: '二宝', birth: '2025-06-01'), isNotNull);
      expect(await state.addBaby(name: '另一个', birth: '2025-05-01'), isNotNull);
      expect(state.babies.length, count);

      final b = state.baby!;
      expect(await state.updateBaby(b), isNull);
      expect(await state.updateBaby(Baby(id: b.id, name: '芽芽', gender: b.gender, birth: b.birth)), isNotNull);
    });

    test('存量 birth == dueDate 且晚于今天的脏数据自动归位为未出生', () async {
      final env = await createTestEnv();
      addTearDown(env.dispose);
      final state = env.state;
      await state.updateBaby(Baby(
        id: state.baby!.id,
        name: state.baby!.name,
        gender: state.baby!.gender,
        birth: '',
        dueDate: '2026-04-01',
      ));
      // 模拟旧版本直接写入 birth == dueDate 的脏记录
      await env.db.db.update(
        'babies',
        {'birth': '2026-04-01'},
        where: 'id = ?',
        whereArgs: [state.baby!.id],
      );
      await state.load();
      expect(state.baby!.birth, isEmpty);
      expect(state.baby!.dueDate, '2026-04-01');
    });
  });
}
