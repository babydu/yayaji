import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import '../../data/models/entry.dart';
import '../../l10n/names.dart';
import '../../l10n/tr.dart';
import '../time/day_window.dart';
import 'stat_range.dart';

/// 构成里的一层。顺序固定（[index]），便于按天堆叠时对齐颜色；
/// 即使某天这一层为 0 也保留，调用方自行决定是否隐藏。
@immutable
class CompositionSlice {
  const CompositionSlice({
    required this.key,
    required this.label,
    required this.value,
    required this.index,
  });

  final String key;
  final String label;
  final double value;
  final int index;
}

/// 某类别的构成：环形图与堆叠柱共用同一份 label / value。
@immutable
class CompositionData {
  const CompositionData({
    required this.title,
    required this.unit,
    required this.slices,
  });

  final String title;
  final String unit;

  /// 固定顺序、包含 0 值层。
  final List<CompositionSlice> slices;

  bool get hasData => slices.any((s) => s.value > 0);

  List<double> get values => [for (final s in slices) s.value];
}

/// 堆叠图的一列。
@immutable
class CompositionColumn {
  const CompositionColumn({required this.label, required this.values});

  final String label;

  /// 与 [CompositionData.slices] 顺序一致。
  final List<double> values;
}

const List<String> _milkKeys = ['breast', 'bottle', 'formula', 'solid'];
const List<String> _milkLabels = ['亲喂', '母乳瓶喂', '配方奶', '辅食'];
const List<String> _sleepKeys = ['night', 'day'];
const List<String> _sleepLabels = ['夜间睡眠', '白天小睡'];
const List<String> _diaperKeys = ['pee', 'poop', 'mixed', 'dry', 'other'];
const List<String> _diaperLabels = ['尿尿', '拉屎', '混合', '干爽', '其他'];
const List<String> _waterKeys = ['白开水', '水杯', '吸管杯', 'other'];
const List<String> _waterLabels = ['白开水', '水杯', '吸管杯', '其他'];

/// 喂养 / 睡眠 / 尿裤 / 喝水四类的构成口径；其他类别返回 null。
/// 前三个按次数或分钟，喝水按体积（沿用平台单位，英制时折算为 fl oz）。
CompositionData? compositionOf({
  required String category,
  required Iterable<Entry> entries,
  required bool imperial,
}) {
  switch (category) {
    case 'milk':
      final values = List<double>.filled(4, 0);
      for (final e in entries) {
        if (e.category != 'milk') continue;
        if (e.typeKind == 'breast') {
          values[0]++;
        } else if (e.typeKind == 'solid') {
          values[3]++;
        } else if (e.type == '配方奶') {
          values[2]++;
        } else {
          values[1]++;
        }
      }
      return CompositionData(
        title: tr('喂养构成'),
        unit: '次',
        slices: _slices(_milkKeys, _milkLabels, values),
      );

    case 'sleep':
      var night = 0.0;
      var day = 0.0;
      for (final e in entries) {
        if (e.category != 'sleep') continue;
        if (e.typeKind == 'wake' || e.typeKind == 'awake') continue;
        final minutes = (e.durationMin != null && e.durationMin! > 0)
            ? e.durationMin!.toDouble()
            : e.amount.roundToDouble();
        if (minutes <= 0) continue;
        final split = _sleepSplit(e, minutes);
        night += split.night;
        day += split.day;
      }
      return CompositionData(
        title: tr('睡眠构成'),
        unit: '分',
        slices: _slices(_sleepKeys, _sleepLabels, [night, day]),
      );

    case 'diaper':
      final values = List<double>.filled(5, 0);
      for (final e in entries) {
        if (e.category != 'diaper') continue;
        values[_diaperIndex(e)]++;
      }
      return CompositionData(
        title: tr('尿裤构成'),
        unit: '次',
        slices: _slices(_diaperKeys, _diaperLabels, values),
      );

    case 'water':
      final values = List<double>.filled(4, 0);
      for (final e in entries) {
        if (e.category != 'water') continue;
        final v = imperial ? e.amount / mlPerFlOz : e.amount;
        values[_waterIndex(e)] += v;
      }
      return CompositionData(
        title: tr('喝水构成'),
        unit: imperial ? 'fl oz' : 'ml',
        slices: _slices(_waterKeys, _waterLabels, values),
      );

    default:
      return null;
  }
}

/// 逐日（或按 7 天折周）的堆叠列。区间超过 [StatRange.weeklyThreshold] 天时
/// 与趋势图一样按周合并，保证两张图的列一一对应。
List<CompositionColumn> compositionColumns({
  required String category,
  required List<String> days,
  required Map<String, List<Entry>> grouped,
  required bool imperial,
  required bool weekly,
}) {
  final daily = [
    for (final d in days)
      compositionOf(
        category: category,
        entries: grouped[d] ?? const <Entry>[],
        imperial: imperial,
      )?.values ??
          const <double>[],
  ];
  final layerCount = daily.isEmpty ? 0 : daily.first.length;
  if (layerCount == 0) return const [];

  if (!weekly) {
    return [
      for (var i = 0; i < days.length; i++)
        CompositionColumn(label: shortDay(days[i]), values: daily[i]),
    ];
  }

  final out = <CompositionColumn>[];
  for (var i = 0; i < days.length; i += 7) {
    final end = math.min(i + 7, days.length);
    final values = List<double>.filled(layerCount, 0);
    for (var j = i; j < end; j++) {
      final day = daily[j];
      for (var k = 0; k < layerCount; k++) {
        values[k] += day[k];
      }
    }
    out.add(
      CompositionColumn(
        label: '${shortDay(days[i])}–${shortDay(days[end - 1])}',
        values: values,
      ),
    );
  }
  return out;
}

List<CompositionSlice> _slices(
  List<String> keys,
  List<String> labels,
  List<double> values,
) => [
  for (var i = 0; i < keys.length; i++)
    CompositionSlice(
      key: keys[i],
      label: displayType(labels[i]),
      value: values[i],
      index: i,
    ),
];

int _diaperIndex(Entry e) {
  switch (e.typeKind) {
    case 'pee':
      return 0;
    case 'poop':
      return 1;
    case 'mixed':
      return 2;
    case 'dry':
      return 3;
  }
  return switch (e.type) {
    '尿尿' => 0,
    '拉屎' => 1,
    '混合' => 2,
    '干爽' => 3,
    _ => 4,
  };
}

int _waterIndex(Entry e) => switch (e.type) {
  '白开水' => 0,
  '水杯' => 1,
  '吸管杯' => 2,
  _ => 3,
};

/// 把一段睡眠按与 18:00–06:00 的重叠时长拆成夜间 / 白天。
/// 两段之和恒等于 [minutes]，所以每天的堆叠和与趋势里的睡眠总时长一致。
({double night, double day}) _sleepSplit(Entry e, double minutes) {
  var start = e.startTs;
  var end = e.endTs;
  if (start != null && end != null && end > start) {
    // 用真实起止算重叠比例。
  } else if (start != null) {
    end = start + (minutes * 60000).round();
  } else if (end != null) {
    start = end - (minutes * 60000).round();
  } else {
    final hour = DateTime.fromMillisecondsSinceEpoch(e.ts).hour;
    final night = hour >= 18 || hour < 6;
    return (night: night ? minutes : 0, day: night ? 0 : minutes);
  }
  final span = end - start;
  if (span <= 0) return (night: 0, day: minutes);
  final nightMs = _nightOverlapMs(start, end);
  final night = minutes * nightMs / span;
  return (night: night, day: minutes - night);
}

/// [startMs, endMs) 与 18:00–次日 06:00 的重叠毫秒数。
int _nightOverlapMs(int startMs, int endMs) {
  var total = 0;
  final start = DateTime.fromMillisecondsSinceEpoch(startMs);
  final end = DateTime.fromMillisecondsSinceEpoch(endMs);
  // 从前一天 18:00 开始算：凌晨 0–6 点属于「前一天的夜间」。
  var cursor = DateTime(start.year, start.month, start.day - 1);
  final last = DateTime(end.year, end.month, end.day);
  while (!cursor.isAfter(last)) {
    final nightStart = DateTime(cursor.year, cursor.month, cursor.day, 18);
    final nightEnd = DateTime(cursor.year, cursor.month, cursor.day + 1, 6);
    final from = math.max(startMs, nightStart.millisecondsSinceEpoch);
    final to = math.min(endMs, nightEnd.millisecondsSinceEpoch);
    if (to > from) total += to - from;
    cursor = DateTime(cursor.year, cursor.month, cursor.day + 1);
  }
  return total;
}
