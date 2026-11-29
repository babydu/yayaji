import 'package:flutter_test/flutter_test.dart';
import 'package:yayangji/core/stats/day_stats.dart';
import 'package:yayangji/core/time/day_window.dart';
import 'package:yayangji/data/models/entry.dart';

import '../helpers/test_env.dart';

Entry _entry({
  required String id,
  required String category,
  String type = '',
  String typeKind = '',
  String customCategoryId = '',
  double amount = 0,
  String unit = '',
  Map<String, String> attrs = const {},
}) {
  return Entry(
    id: id,
    babyId: 'test',
    category: category,
    customCategoryId: customCategoryId,
    type: type,
    typeKind: typeKind,
    amount: amount,
    unit: unit,
    ts: kTestNow.millisecondsSinceEpoch,
    dayKey: parentingDayKey(kTestNow),
    createdAt: kTestNow.millisecondsSinceEpoch,
    updatedAt: kTestNow.millisecondsSinceEpoch,
    attrs: attrs,
  );
}

void main() {
  test('今日全类别统计：7 项基础值沿用 DayTotals，其余按类别补齐', () async {
    final env = await createTestEnv();
    addTearDown(env.dispose);

    final stats = DayStats.of(env.state.todayEntries);
    final totals = env.state.todayTotals;

    // 7 项基础值与今日概览同源，口径不能漂移。
    expect(stats.base.bottleMl, totals.bottleMl);
    expect(stats.base.breastMin, totals.breastMin);
    expect(stats.base.feedCount, totals.feedCount);
    expect(stats.base.sleepMin, totals.sleepMin);
    expect(stats.base.diaperCount, totals.diaperCount);
    expect(stats.base.waterMl, totals.waterMl);
    expect(stats.base.sunMin, totals.sunMin);

    expect(stats.base.bottleMl, 220);
    expect(stats.base.breastMin, 38);
    expect(stats.base.feedCount, 4);
    expect(stats.base.sleepMin, 535);
    expect(stats.base.diaperCount, 3);
    expect(stats.base.waterMl, 30);
    expect(stats.base.sunMin, 15);

    // 补充类别：睡眠段数 / 最长段 / 尿裤细分 / 体温 / 用药 / 洗护 / 测量。
    expect(stats.sleepSegments, 3);
    expect(stats.longestSleepMin, 400);
    expect(stats.wakeCount, 0);
    expect(stats.peeCount, 2);
    expect(stats.poopCount, 1);
    expect(stats.mixedCount, 0);
    expect(stats.tempCount, 1);
    expect(stats.tempMax, 36.8);
    expect(stats.tempMin, 36.8);
    expect(stats.medCount, 1);
    expect(stats.careCount, 1);
    expect(stats.measureCount, 1);
    expect(stats.vaxCount, 0);
    expect(stats.toothCount, 0);
  });

  test('近 7 天每一天的 DayStats 基础值都与 totalsOn 一致', () async {
    final env = await createTestEnv();
    addTearDown(env.dispose);

    for (final key in env.state.weekDayKeys) {
      final stats = DayStats.of(
        env.state.monthEntries.where((e) => e.dayKey == key),
      );
      final totals = env.state.totalsOn(key);
      expect(stats.base.bottleMl, totals.bottleMl, reason: '$key 瓶喂量');
      expect(stats.base.breastMin, totals.breastMin, reason: '$key 亲喂时长');
      expect(stats.base.feedCount, totals.feedCount, reason: '$key 喂奶次数');
      expect(stats.base.sleepMin, totals.sleepMin, reason: '$key 睡眠分钟');
      expect(stats.base.diaperCount, totals.diaperCount, reason: '$key 尿裤次数');
      expect(stats.base.waterMl, totals.waterMl, reason: '$key 喝水量');
      expect(stats.base.sunMin, totals.sunMin, reason: '$key 日晒分钟');
    }

    // 昨天是种子数据里完整的 6 段对照日。
    final yesterday = DayStats.of(
      env.state.monthEntries.where(
        (e) => e.dayKey == shiftDayKey(env.state.todayKey, -1),
      ),
    );
    expect(yesterday.base.bottleMl, 590);
    expect(yesterday.base.feedCount, 6);
    expect(yesterday.base.sleepMin, 630);
    expect(yesterday.sleepSegments, 2);
    expect(yesterday.longestSleepMin, 540);
    expect(yesterday.base.diaperCount, 5);
    expect(yesterday.peeCount, 5);
  });

  test('辅食 g 与 ml 按数值相加，不做单位换算', () {
    final stats = DayStats.of([
      _entry(id: 's1', category: 'milk', typeKind: 'solid', amount: 30, unit: 'g'),
      _entry(id: 's2', category: 'milk', typeKind: 'solid', amount: 20, unit: 'ml'),
    ]);
    expect(stats.solidAmount, 50);
    final metric = dayMetrics().firstWhere((m) => m.key == 'solid');
    expect(metric.unit, 'g/ml');
    expect(metric.pick(stats), 50);
  });

  test('自定义类别按 id 聚合次数与用量', () {    final stats = DayStats.of([
      _entry(
        id: 'c1',
        category: 'custom',
        customCategoryId: 'oil',
        amount: 2,
        unit: '次',
      ),
      _entry(
        id: 'c2',
        category: 'custom',
        customCategoryId: 'oil',
        amount: 3,
        unit: '次',
      ),
      _entry(
        id: 'c3',
        category: 'custom',
        customCategoryId: 'water',
        amount: 150,
        unit: 'ml',
      ),
    ]);

    expect(stats.customCounts['custom:oil'], 2);
    expect(stats.customAmounts['custom:oil'], 5);
    expect(stats.customUnits['custom:oil'], '次');
    expect(stats.customCounts['custom:water'], 1);
    expect(stats.customAmounts['custom:water'], 150);
    expect(stats.customUnits['custom:water'], 'ml');

    final metrics = dayMetrics(
      custom: const {
        'oil': CustomMetricDef(label: '抚触油', unit: '次'),
        'water': CustomMetricDef(label: '补液', unit: 'ml'),
      },
    );
    final oil = metrics.firstWhere((m) => m.key == 'custom:oil');
    final water = metrics.firstWhere((m) => m.key == 'custom:water');
    expect(oil.pick(stats), 5);
    expect(oil.unit, '次');
    expect(water.pick(stats), 150);
  });
}
