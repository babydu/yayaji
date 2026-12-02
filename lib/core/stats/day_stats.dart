import 'package:flutter/foundation.dart';

import '../../data/models/entry.dart';
import '../../l10n/tr.dart';
import '../../state/app_state.dart' show DayTotals;

/// 一天的完整统计。
///
/// 7 项基础值（瓶喂、亲喂、喂奶次数、睡眠、尿裤、饮水、日晒）直接委托
/// [DayTotals]，保证与今日概览、`test/stats_parity_test.dart` 的口径完全一致；
/// 其余类别只做补充，不改变任何既有算法。
@immutable
class DayStats {
  const DayStats({
    required this.base,
    this.solidAmount = 0,
    this.pumpMl = 0,
    this.pumpCount = 0,
    this.sleepSegments = 0,
    this.longestSleepMin = 0,
    this.wakeCount = 0,
    this.peeCount = 0,
    this.poopCount = 0,
    this.mixedCount = 0,
    this.dryCount = 0,
    this.tempCount = 0,
    this.tempMax = 0,
    this.tempMin = 0,
    this.medCount = 0,
    this.careCount = 0,
    this.vaxCount = 0,
    this.toothCount = 0,
    this.measureCount = 0,
    this.customCounts = const {},
    this.customAmounts = const {},
    this.customUnits = const {},
  });

  final DayTotals base;

  /// 辅食量：g 与 ml 都按数值相加，不做换算。
  final double solidAmount;

  /// 吸出量：单独统计，不并入瓶喂摄入。
  final double pumpMl;
  final int pumpCount;

  /// 有效睡眠段数（不含夜醒 / 醒着）。
  final int sleepSegments;
  final int longestSleepMin;
  final int wakeCount;

  final int peeCount;
  final int poopCount;
  final int mixedCount;
  final int dryCount;

  final int tempCount;
  final double tempMax;
  final double tempMin;

  final int medCount;
  final int careCount;
  final int vaxCount;
  final int toothCount;
  final int measureCount;

  /// 自定义类别：`custom:<id>` 为 key。
  final Map<String, int> customCounts;
  final Map<String, double> customAmounts;
  final Map<String, String> customUnits;

  bool get isEmpty =>
      base.isEmpty &&
      solidAmount == 0 &&
      pumpMl == 0 &&
      pumpCount == 0 &&
      sleepSegments == 0 &&
      wakeCount == 0 &&
      tempCount == 0 &&
      medCount == 0 &&
      careCount == 0 &&
      vaxCount == 0 &&
      toothCount == 0 &&
      measureCount == 0 &&
      customCounts.isEmpty;

  static DayStats of(Iterable<Entry> entries) {
    var solidAmount = 0.0;
    var pumpMl = 0.0;
    var pumpCount = 0;
    var sleepSegments = 0;
    var longestSleepMin = 0;
    var wakeCount = 0;
    var pee = 0;
    var poop = 0;
    var mixed = 0;
    var dry = 0;
    var tempCount = 0;
    var tempMax = 0.0;
    var tempMin = 0.0;
    var med = 0;
    var care = 0;
    var vax = 0;
    var tooth = 0;
    var measure = 0;
    final customCounts = <String, int>{};
    final customAmounts = <String, double>{};
    final customUnits = <String, String>{};

    for (final e in entries) {
      switch (e.category) {
        case 'milk':
          if (e.typeKind == 'solid') solidAmount += e.amount;
          break;
        case 'pump':
          pumpCount++;
          pumpMl += e.amount;
          break;
        case 'sleep':
          if (e.typeKind == 'wake' || e.typeKind == 'awake') {
            wakeCount++;
            break;
          }
          final min = (e.durationMin != null && e.durationMin! > 0)
              ? e.durationMin!
              : e.amount.round();
          if (min <= 0) break;
          sleepSegments++;
          if (min > longestSleepMin) longestSleepMin = min;
          break;
        case 'diaper':
          switch (e.typeKind) {
            case 'pee':
              pee++;
              break;
            case 'poop':
              poop++;
              break;
            case 'mixed':
              mixed++;
              break;
            case 'dry':
              dry++;
              break;
          }
          break;
        case 'temp':
          tempCount++;
          if (tempCount == 1) {
            tempMax = e.amount;
            tempMin = e.amount;
          } else {
            if (e.amount > tempMax) tempMax = e.amount;
            if (e.amount < tempMin) tempMin = e.amount;
          }
          break;
        case 'med':
          med++;
          break;
        case 'care':
          care++;
          break;
        case 'vax':
          vax++;
          break;
        case 'tooth':
          tooth++;
          break;
        case 'measure':
          measure++;
          break;
        case 'custom':
          final key = 'custom:${e.customCategoryId}';
          customCounts[key] = (customCounts[key] ?? 0) + 1;
          customAmounts[key] = (customAmounts[key] ?? 0) + e.amount;
          if (e.unit.isNotEmpty) customUnits[key] = e.unit;
          break;
      }
    }

    return DayStats(
      base: DayTotals.of(entries),
      solidAmount: solidAmount,
      pumpMl: pumpMl,
      pumpCount: pumpCount,
      sleepSegments: sleepSegments,
      longestSleepMin: longestSleepMin,
      wakeCount: wakeCount,
      peeCount: pee,
      poopCount: poop,
      mixedCount: mixed,
      dryCount: dry,
      tempCount: tempCount,
      tempMax: tempMax,
      tempMin: tempMin,
      medCount: med,
      careCount: care,
      vaxCount: vax,
      toothCount: tooth,
      measureCount: measure,
      customCounts: customCounts,
      customAmounts: customAmounts,
      customUnits: customUnits,
    );
  }
}

/// 一个可统计、可对比的指标。
class DayMetric {
  const DayMetric({
    required this.key,
    required this.label,
    required this.title,
    required this.unit,
    required this.decimals,
    required this.category,
    required this.pick,
    this.note = '',
    this.chart = true,
    this.snapshot = false,
  });

  final String key;

  /// 指标按钮 / 对比行里的短名，如「瓶喂」「尿裤」。
  final String label;

  /// 图表卡片标题里的全名，如「瓶喂量」「换尿裤次数」。
  final String title;
  final String unit;
  final int decimals;

  /// 取色用的类别 key（milk / diaper / water …，自定义为 custom）。
  final String category;
  final double Function(DayStats) pick;

  /// 图表下方的口径说明。
  final String note;

  /// 是否出现在趋势图的指标条里。睡眠段数 / 夜醒只进入对比，不单画。
  final bool chart;

  /// 稀疏事件（疫苗 / 出牙 / 测量）用记录卡展示，不画柱状图。
  final bool snapshot;
}

/// 自定义类别的展示名与单位。来自用户当前类别定义，
/// 已删除类别在趋势页会从历史记录里兜底取名。
class CustomMetricDef {
  const CustomMetricDef({
    required this.label,
    required this.unit,
    this.decimals = 1,
  });

  final String label;
  final String unit;
  final int decimals;
}

/// 全类别指标定义。顺序即对比卡与指标条的顺序。
List<DayMetric> dayMetrics({
  Map<String, CustomMetricDef> custom = const {},
}) {
  final customIds = custom.keys.toList()..sort();
  return [
    DayMetric(
      key: 'bottle',
      label: tr('瓶喂'),
      title: tr('瓶喂量'),
      unit: 'ml',
      decimals: 0,
      category: 'milk',
      pick: (s) => s.base.bottleMl,
      note: tr('只算能记毫升数的奶液，母乳亲喂按分钟另算。'),
    ),
    DayMetric(
      key: 'breast',
      label: tr('亲喂'),
      title: tr('亲喂时长'),
      unit: '分',
      decimals: 0,
      category: 'milk',
      pick: (s) => s.base.breastMin.toDouble(),
      note: tr('亲喂按分钟累计，左右侧分开记的会加在一起。'),
    ),
    DayMetric(
      key: 'solid',
      label: tr('辅食'),
      title: tr('辅食量'),
      unit: 'g/ml',
      decimals: 0,
      category: 'milk',
      pick: (s) => s.solidAmount,
      note: tr('不论 g 还是 ml 都按数值相加，不做单位换算。'),
    ),
    DayMetric(
      key: 'feed',
      label: tr('喂奶'),
      title: tr('喂奶次数'),
      unit: '次',
      decimals: 0,
      category: 'milk',
      pick: (s) => s.base.feedCount.toDouble(),
      note: tr('含亲喂、瓶喂与辅食，每次计一次。'),
    ),
    DayMetric(
      key: 'pump',
      label: tr('吸奶'),
      title: tr('吸出量'),
      unit: 'ml',
      decimals: 0,
      category: 'pump',
      pick: (s) => s.pumpMl,
      note: tr('吸出量单独统计，不并入瓶喂摄入。'),
    ),
    DayMetric(
      key: 'sleep',
      label: tr('睡眠'),
      title: tr('睡眠时长'),
      unit: '分',
      decimals: 0,
      category: 'sleep',
      pick: (s) => s.base.sleepMin.toDouble(),
      note: tr('按育儿日累计，跨夜睡眠记在醒来那天。'),
    ),
    DayMetric(
      key: 'sleep_segments',
      label: tr('睡眠段数'),
      title: tr('睡眠段数'),
      unit: '段',
      decimals: 0,
      category: 'sleep',
      pick: (s) => s.sleepSegments.toDouble(),
      chart: false,
    ),
    DayMetric(
      key: 'sleep_wake',
      label: tr('夜醒'),
      title: tr('夜醒次数'),
      unit: '次',
      decimals: 0,
      category: 'sleep',
      pick: (s) => s.wakeCount.toDouble(),
      chart: false,
    ),
    DayMetric(
      key: 'diaper',
      label: tr('尿裤'),
      title: tr('换尿裤次数'),
      unit: '次',
      decimals: 0,
      category: 'diaper',
      pick: (s) => s.base.diaperCount.toDouble(),
      note: tr('尿尿、拉屎与混合都各计一次。'),
    ),
    DayMetric(
      key: 'pee',
      label: tr('尿尿'),
      title: tr('尿尿次数'),
      unit: '次',
      decimals: 0,
      category: 'diaper',
      pick: (s) => s.peeCount.toDouble(),
    ),
    DayMetric(
      key: 'poop',
      label: tr('拉屎'),
      title: tr('拉屎次数'),
      unit: '次',
      decimals: 0,
      category: 'diaper',
      pick: (s) => s.poopCount.toDouble(),
    ),
    DayMetric(
      key: 'water',
      label: tr('喝水'),
      title: tr('喝水量'),
      unit: 'ml',
      decimals: 0,
      category: 'water',
      pick: (s) => s.base.waterMl,
      note: tr('只算喝水记录，奶液不计入。'),
    ),
    DayMetric(
      key: 'sun',
      label: tr('日晒'),
      title: tr('晒太阳时长'),
      unit: '分',
      decimals: 0,
      category: 'sun',
      pick: (s) => s.base.sunMin.toDouble(),
      note: tr('只有「户外」计入日晒，阳台与窗边不算。'),
    ),
    DayMetric(
      key: 'temp',
      label: tr('体温'),
      title: tr('体温'),
      unit: '°C',
      decimals: 1,
      category: 'temp',
      pick: (s) => s.tempCount > 0 ? s.tempMax : 0,
      note: tr('每天取最高一次；37.5 °C 以上视为发热。'),
    ),
    DayMetric(
      key: 'med',
      label: tr('用药'),
      title: tr('用药次数'),
      unit: '次',
      decimals: 0,
      category: 'med',
      pick: (s) => s.medCount.toDouble(),
    ),
    DayMetric(
      key: 'care',
      label: tr('洗护'),
      title: tr('洗护次数'),
      unit: '次',
      decimals: 0,
      category: 'care',
      pick: (s) => s.careCount.toDouble(),
    ),
    DayMetric(
      key: 'vax',
      label: tr('疫苗'),
      title: tr('疫苗记录'),
      unit: '次',
      decimals: 0,
      category: 'vax',
      pick: (s) => s.vaxCount.toDouble(),
      snapshot: true,
    ),
    DayMetric(
      key: 'tooth',
      label: tr('出牙'),
      title: tr('出牙记录'),
      unit: '颗',
      decimals: 0,
      category: 'tooth',
      pick: (s) => s.toothCount.toDouble(),
      snapshot: true,
    ),
    DayMetric(
      key: 'measure',
      label: tr('测量'),
      title: tr('测量记录'),
      unit: '次',
      decimals: 0,
      category: 'measure',
      pick: (s) => s.measureCount.toDouble(),
      snapshot: true,
    ),
    for (final id in customIds)
      DayMetric(
        key: 'custom:$id',
        label: custom[id]!.label,
        title: custom[id]!.unit == '次'
            ? tr('{label}次数', {'label': custom[id]!.label})
            : tr('{label}用量', {'label': custom[id]!.label}),
        unit: custom[id]!.unit.isEmpty ? '次' : custom[id]!.unit,
        decimals: custom[id]!.decimals,
        category: 'custom',
        pick: (s) => s.customAmounts['custom:$id'] ?? 0,
      ),
  ];
}
