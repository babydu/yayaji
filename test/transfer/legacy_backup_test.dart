import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:yayangji/core/time/day_window.dart';
import 'package:yayangji/data/transfer/legacy_backup.dart';

/// 旧版导出文件原样（store.js v5，2026-03-18 20:30 导出）。
Map<String, Object?> loadFixture() =>
    jsonDecode(File('test/fixtures/legacy_0_7_2_v5.json').readAsStringSync())
        as Map<String, Object?>;

void main() {
  final now = DateTime(2026, 3, 18, 20, 30);

  test('旧版 0.7.2 导出：宝宝、记录、附件引用与设置都按预期映射', () {
    final backup = parseLegacyBackup(loadFixture(), now: now);

    expect(backup.sourceVersion, 5);
    expect(backup.babies.length, 1);
    expect(backup.babies.first.id, 'baby-1');
    expect(backup.babies.first.name, '小满');
    expect(backup.babies.first.birth, '2025-12-20');
    expect(backup.currentBabyId, 'baby-1');

    expect(backup.entries.length, 8);
    expect(backup.skippedEntries, 0);
    // 旧备份只存附件引用，本版本不迁移旧文件本体，只统计数量。
    expect(backup.ignoredAttachmentRefs, 2);
    expect(backup.skippedMilestones, 0);
    expect(backup.milestones.length, 2);
    expect(backup.familyMembers.length, 2);
    expect(backup.customCategories.length, 1);
    expect(backup.customCategories.first.label, '抚触');
    expect(backup.customCategories.first.unit, '分');
    expect(backup.customCategories.first.presets, [10, 15]);

    // bases 一律忽略，只留一条解释性提示。
    expect(
      backup.warnings.any((w) => w.contains('bases')),
      isTrue,
      reason: '要明确告诉用户示例基数被忽略',
    );

    final settings = backup.settings;
    expect(settings['theme'], 'cool');
    expect(settings['quietOn'], '1');
    expect(settings.containsKey('trackNotify'), isFalse);
    expect(settings['vaxNotify'], '1');
    expect(settings['leadDays'], '7');
    expect(settings['quietStart'], '22');
    expect(settings['quietEnd'], '6');
    expect(settings['defaultOperator'], '妈妈');
    // 新版不认识的旧键不会被带进来。
    expect(settings.containsKey('leadHour'), isFalse);
    expect(settings.containsKey('thresholds'), isFalse);
  });

  test('记录字段：类型、育儿日、属性与计时都按旧版口径转换', () {
    final backup = parseLegacyBackup(loadFixture(), now: now);
    final byId = {for (final e in backup.entries) e.id: e};

    final bottle = byId['e-milk-1']!;
    expect(bottle.category, 'milk');
    expect(bottle.typeKind, 'bottle');
    expect(bottle.amount, 120);
    expect(bottle.unit, 'ml');
    expect(bottle.dayKey, '2026-03-18');
    expect(bottle.dayKey, parentingDayKey(DateTime(2026, 3, 18, 8)));

    final breast = byId['e-milk-2']!;
    expect(breast.typeKind, 'breast');
    expect(breast.side, '左');
    expect(breast.amount, 15);
    expect(breast.unit, '分');

    final sleep = byId['e-sleep-1']!;
    expect(sleep.typeKind, 'asleep');
    expect(sleep.durationMin, 90);
    expect(sleep.startTs, 1773810000000);
    expect(sleep.endTs, 1773815400000);
    expect(sleep.attrs['自主接觉'], '自主接觉');

    final diaper = byId['e-diaper-1']!;
    expect(diaper.typeKind, 'pee');
    expect(diaper.attrs['尿量'], '多');
    expect(diaper.attrs['清亮'], '清亮');

    final custom = byId['e-custom-1']!;
    expect(custom.category, 'custom');
    expect(custom.customCategoryId, 'c1');
    expect(custom.type, '抚触');
    expect(custom.unit, '分');
    expect(custom.amount, 10);

    // 23:30 属于同一个 06:00 起算的育儿日，不会被推到第二天。
    expect(byId['e-yesterday-1']!.dayKey, '2026-03-17');

    // 计时已下线：旧版 running 不再映射成结构，只留提示。
    expect(backup.warnings.join(), contains('进行中的计时已忽略'));

    final milk = backup.lastUsed['baby-1']!;
    expect(milk.keys.toSet(), {'milk:breast', 'milk:bottle'});
    expect(milk['milk:bottle']!.amount, 120);
    expect(milk['milk:breast']!.unit, '分');
  });

  test('非法条目被过滤，且过滤数量与附件引用分开统计', () {
    final raw = loadFixture();
    final entries = List<Object?>.from(raw['entries']! as List);
    entries.addAll(const [
      'not-a-map',
      {'id': '', 'key': 'milk', 'ts': 1773792000000, 'amount': 10},
      {'id': 'bad-key-1', 'key': 'nope', 'ts': 1773792000000},
      {
        'id': 'bad-amount-1',
        'key': 'milk',
        'type': '配方奶',
        'ts': 1773792000000,
        'amount': -5,
      },
      {'id': 'bad-date-1', 'key': 'water', 'date': '2026-13-40', 'time': '10:00'},
      {'id': 'e-milk-1', 'key': 'milk', 'type': '配方奶', 'ts': 1773792000000},
    ]);
    raw['entries'] = entries;

    final backup = parseLegacyBackup(raw, now: now);
    expect(backup.entries.length, 8, reason: '合法条目一条都不能丢');
    expect(backup.skippedEntries, 6);
    expect(backup.entries.map((e) => e.id).toSet().length, 8);
  });

  test('版本差异：更高版本拒绝，低版本缺字段也能读', () {
    final higher = loadFixture()..['version'] = 6;
    expect(
      () => parseLegacyBackup(higher, now: now),
      throwsA(
        isA<FormatException>().having(
          (e) => e.message,
          'message',
          contains('更高版本'),
        ),
      ),
    );

    final noEntries = loadFixture()..remove('entries');
    expect(
      () => parseLegacyBackup(noEntries, now: now),
      throwsA(isA<FormatException>()),
    );

    // v3 及以前只有单个 baby 对象，没有 babies 列表，也没有自定义类别。
    final old = <String, Object?>{
      'version': 3,
      'baby': {'id': 'b1', 'name': '豆豆', 'gender': '男宝', 'birth': '2026-01-02'},
      'entries': [
        {
          'id': 'old-1',
          'key': 'water',
          'type': '白开水',
          'date': '2026-03-18',
          'time': '09:15',
          'amount': 30,
        },
      ],
    };
    final backup = parseLegacyBackup(old, now: now);
    expect(backup.sourceVersion, 3);
    expect(backup.babies.single.name, '豆豆');
    expect(backup.babies.single.gender, '男宝');
    expect(
      backup.entries.single.ts,
      DateTime(2026, 3, 18, 9, 15).millisecondsSinceEpoch,
    );
    expect(backup.entries.single.dayKey, '2026-03-18');
    expect(backup.entries.single.unit, 'ml');
    expect(backup.customCategories, isEmpty);
    expect(backup.familyMembers, isEmpty);
  });
}
