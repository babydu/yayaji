import 'package:flutter_test/flutter_test.dart';
import 'package:yayangji/core/time/day_window.dart';
import 'package:yayangji/data/seed/seed_data.dart';

import '../helpers/test_env.dart';

void main() {
  late TestEnv env;

  setUp(() async {
    env = await createTestEnv();
  });

  tearDown(() async {
    await env.dispose();
  });

  test('v4 schema 建齐业务表与索引', () async {
    final tables = await env.db.db.rawQuery(
      "SELECT name FROM sqlite_master WHERE type = 'table' ORDER BY name",
    );
    final names = tables.map((r) => r['name'] as String).toSet();
    expect(
      names,
      containsAll([
        'babies',
        'entries',
        'entry_attrs',
        'attachments',
        'custom_categories',
        'custom_category_presets',
        'milestones',
        'attr_options',
        'last_used',
        'last_used_attrs',
        'family_members',
        'settings',
        'running_timers',
      ]),
    );

    final indexes = await env.db.db.rawQuery(
      "SELECT name FROM sqlite_master WHERE type = 'index' AND name LIKE 'idx_%'",
    );
    expect(indexes.length, 9);
  });

  test('真实种子：宝宝、记录与设置都在，且没有 bases 字段', () async {
    final baby = env.state.baby;
    expect(baby, isNotNull);
    expect(baby!.name, '芽芽');
    expect(baby.gender, '女宝');
    expect(baby.birth, calendarKey(kTestNow.subtract(const Duration(days: 42))));
    expect(env.state.babies.length, 1);

    expect(env.state.todayEntries, isNotEmpty);
    expect(env.state.totalEntries, greaterThan(40));
    expect(env.state.todayTotals.feedCount, 4);
    expect(env.state.todayTotals.bottleMl, 220);
    expect(env.state.todayTotals.breastMin, 38);
    expect(env.state.todayTotals.waterMl, 30);
    expect(env.state.todayTotals.sunMin, 15);
    expect(env.state.todayTotals.diaperCount, 3);
    expect(env.state.todayTotals.sleepMin, 535);

    final settings = await env.db.db.query('settings');
    expect(settings.any((r) => r['key'] == 'bases'), isFalse);
    expect(env.state.themeChoice, 'light');
    expect(env.state.units, 'metric');
  });

  test('种子可重复执行，不会翻倍', () async {
    final before = await env.db.db.rawQuery('SELECT COUNT(*) AS c FROM entries');
    await SeedData.ensure(env.db.db, now: kTestNow);
    final after = await env.db.db.rawQuery('SELECT COUNT(*) AS c FROM entries');
    expect(after.first['c'], before.first['c']);
  });

  test('今日记录按时间倒序，跨夜睡眠按醒来时刻归属', () async {
    final entries = env.state.todayEntries;
    for (var i = 1; i < entries.length; i++) {
      expect(entries[i - 1].ts >= entries[i].ts, isTrue);
    }
    final nightSleep = entries.firstWhere(
      (e) => e.category == 'sleep' && (e.durationMin ?? 0) == 400,
    );
    expect(nightSleep.dayKey, '2026-03-18');
    expect(DateTime.fromMillisecondsSinceEpoch(nightSleep.startTs!).day, 18);
    expect(nightSleep.operator, '妈妈');
  });

  test('entry_attrs 随记录一起读回', () async {
    final diaper = env.state.todayEntries
        .firstWhere((e) => e.category == 'diaper' && e.typeKind == 'poop');
    expect(diaper.attrs['糊状'], '糊状');

    final temp = env.state.todayEntries.firstWhere((e) => e.category == 'temp');
    expect(temp.amount, 36.8);
    expect(temp.type, '腋温');
  });

  test('最近 7 天查询按绝对时间戳截断', () async {
    final week = env.state.weekDayKeys;
    expect(week.length, 7);
    expect(week.last, '2026-03-18');
    for (final key in week.take(6)) {
      expect(env.state.totalsOn(key).bottleMl, greaterThan(0), reason: key);
    }
    expect(env.state.totalsOn('2026-03-11').bottleMl, 0);
  });

  test('主题与单位写入 settings 并可回读', () async {
    await env.state.setTheme('forest');
    await env.state.setUnits('imperial');
    final rows = await env.db.db.query('settings');
    final map = {
      for (final row in rows) row['key'] as String: row['value'] as String,
    };
    expect(map['theme'], 'forest');
    expect(map['units'], 'imperial');

    await env.state.load();
    expect(env.state.themeChoice, 'forest');
    expect(env.state.isImperial, isTrue);
  });

  test('写入一条记录后今日汇总实时变化', () async {
    final before = env.state.todayTotals.bottleMl;
    final nowMs = kTestNow.millisecondsSinceEpoch;
    await env.db.db.insert('entries', {
      'id': 'test-1',
      'baby_id': SeedData.babyId,
      'category': 'milk',
      'type': '配方奶',
      'type_kind': 'bottle',
      'amount': 60.0,
      'unit': 'ml',
      'ts': nowMs,
      'day_key': parentingDayKey(kTestNow),
      'created_at': nowMs,
      'updated_at': nowMs,
    });
    await env.state.load();
    expect(env.state.todayTotals.bottleMl, before + 60);
  });
}
