/// 成长参考带：逐值对齐旧版 `js/growth-ref.js`。
/// 数据为 WHO Child Growth Standards（0–24 月龄）P3 / P50 / P97 的
/// 近似取整值，只用于图表视觉参照，不构成医学结论。
library;

import 'dart:math' as math;

const double kAvgMonthDays = 30.4375;
const List<int> kGrowthPointMonths = [0, 1, 2, 3, 4, 6, 9, 12, 18, 24];

class GrowthRefPoint {
  const GrowthRefPoint({
    required this.days,
    required this.p3,
    required this.p50,
    required this.p97,
  });

  final double days;
  final double p3;
  final double p50;
  final double p97;
}

const Map<String, Map<String, List<List<double>>>> _raw = {
  'female': {
    'height': [
      [45.6, 49.1, 52.7],
      [49.8, 53.7, 57.6],
      [52.9, 57.1, 61.3],
      [55.4, 59.8, 64.2],
      [57.5, 62.1, 66.7],
      [60.8, 65.7, 70.7],
      [64.9, 70.1, 75.4],
      [68.5, 74.0, 79.6],
      [74.9, 80.7, 86.5],
      [80.0, 86.0, 92.9],
    ],
    'weight': [
      [2.4, 3.2, 4.2],
      [3.2, 4.2, 5.5],
      [3.9, 5.1, 6.6],
      [4.5, 5.8, 7.5],
      [5.0, 6.4, 8.2],
      [5.7, 7.3, 9.3],
      [6.5, 8.2, 10.5],
      [7.0, 8.9, 11.5],
      [8.1, 10.2, 13.2],
      [9.0, 11.5, 14.8],
    ],
    'head': [
      [31.7, 33.9, 36.1],
      [34.3, 36.5, 38.8],
      [36.0, 38.3, 40.6],
      [37.2, 39.5, 41.9],
      [38.2, 40.6, 43.0],
      [39.8, 42.2, 44.7],
      [41.4, 43.8, 46.3],
      [42.6, 45.0, 47.5],
      [44.0, 46.4, 48.9],
      [44.7, 47.2, 49.7],
    ],
  },
  'male': {
    'height': [
      [46.3, 49.9, 53.5],
      [50.8, 54.7, 58.6],
      [54.4, 58.4, 62.5],
      [57.3, 61.4, 65.6],
      [59.7, 63.9, 68.2],
      [63.3, 67.6, 72.0],
      [67.5, 72.0, 76.6],
      [71.0, 75.7, 80.5],
      [76.9, 82.3, 87.7],
      [81.7, 87.8, 93.9],
    ],
    'weight': [
      [2.5, 3.3, 4.4],
      [3.4, 4.5, 5.8],
      [4.3, 5.6, 7.1],
      [4.9, 6.4, 8.0],
      [5.5, 7.0, 8.7],
      [6.3, 7.9, 9.8],
      [7.1, 8.9, 11.0],
      [7.7, 9.6, 12.0],
      [8.7, 10.9, 13.7],
      [9.7, 12.2, 15.3],
    ],
    'head': [
      [32.1, 34.5, 36.9],
      [34.9, 37.3, 39.6],
      [36.8, 39.1, 41.5],
      [38.1, 40.5, 43.0],
      [39.2, 41.6, 44.1],
      [40.9, 43.3, 45.8],
      [42.6, 45.0, 47.5],
      [43.6, 46.1, 48.7],
      [45.7, 48.3, 50.9],
    ],
  },
};

final Map<String, Map<String, List<GrowthRefPoint>>> _ref = () {
  final out = <String, Map<String, List<GrowthRefPoint>>>{};
  _raw.forEach((sex, metrics) {
    out[sex] = {
      for (final e in metrics.entries)
        e.key: [
          for (var i = 0; i < e.value.length; i++)
            GrowthRefPoint(
              days: kGrowthPointMonths[i] * kAvgMonthDays,
              p3: e.value[i][0],
              p50: e.value[i][1],
              p97: e.value[i][2],
            ),
        ],
    };
  });
  return out;
}();

GrowthRefPoint? growthRefAt(String metric, String sex, double ageDays) {
  final list = (_ref[sex] ?? _ref['female']!)[metric];
  if (list == null || list.isEmpty) return null;
  final days = ageDays < 0 ? 0.0 : ageDays;
  if (days <= list.first.days) return list.first;
  if (days >= list.last.days) return list.last;
  for (var i = 1; i < list.length; i++) {
    if (days <= list[i].days) {
      final a = list[i - 1];
      final b = list[i];
      final t = (days - a.days) / (b.days - a.days);
      return GrowthRefPoint(
        days: days,
        p3: a.p3 + (b.p3 - a.p3) * t,
        p50: a.p50 + (b.p50 - a.p50) * t,
        p97: a.p97 + (b.p97 - a.p97) * t,
      );
    }
  }
  return list.last;
}

/// 正态分布 CDF 的近似（仅用于展示粗略百分位）。
double _erf(double x) {
  final sign = x < 0 ? -1.0 : 1.0;
  final ax = x.abs();
  final t = 1 / (1 + 0.3275911 * ax);
  final y = 1 -
      ((((1.061405429 * t - 1.453152027) * t + 1.421413741) * t -
                  0.284496736) *
              t +
          0.254829592) *
          t *
          math.exp(-ax * ax);
  return sign * y;
}

int? estimateGrowthPercentile(
  String metric,
  String sex,
  double ageDays,
  double? value,
) {
  if (value == null || value <= 0) return null;
  final ref = growthRefAt(metric, sex, ageDays);
  if (ref == null) return null;
  final sd = (ref.p97 - ref.p3) / 3.762;
  if (!(sd > 0)) return null;
  final z = (value - ref.p50) / sd;
  final p = 50 * (1 + _erf(z / math.sqrt2));
  final rounded = p.round();
  return rounded < 1 ? 1 : (rounded > 99 ? 99 : rounded);
}
