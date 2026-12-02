/// 成长参考带：WHO Child Growth Standards 0–60 月龄的近似 P3 / P50 / P97。
///
/// 原始数据是按官方百分位取整的近似值，这里用 LMS 公式反推 L/M/S，再由
/// L/M/S 生成 P15 / P85 并估算百分位。只用于图表视觉参照与家长自查，
/// 不构成医学结论；早产儿可用预产期换算矫正月龄。
library;

import 'dart:math' as math;

const double kAvgMonthDays = 30.4375;
const List<int> kGrowthPointMonths = [
  0,
  1,
  2,
  3,
  4,
  6,
  9,
  12,
  18,
  24,
  30,
  36,
  42,
  48,
  54,
  60,
];

class GrowthRefPoint {
  const GrowthRefPoint({
    required this.days,
    required this.p3,
    required this.p50,
    required this.p97,
    required this.p15,
    required this.p85,
    required this.l,
    required this.m,
    required this.s,
  });

  final double days;
  final double p3;
  final double p50;
  final double p97;
  final double p15;
  final double p85;

  /// LMS 参数，用于估算百分位与生成内层参考带。
  final double l;
  final double m;
  final double s;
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
      [84.0, 91.0, 97.5],
      [87.9, 95.1, 101.6],
      [91.5, 99.0, 105.9],
      [94.9, 102.7, 109.9],
      [98.1, 106.1, 113.6],
      [101.1, 109.4, 117.1],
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
      [9.9, 12.7, 16.2],
      [10.8, 13.9, 17.7],
      [11.6, 15.0, 19.1],
      [12.3, 16.1, 20.6],
      [13.0, 17.2, 22.1],
      [13.7, 18.2, 23.6],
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
      [45.3, 47.9, 50.4],
      [45.8, 48.4, 51.0],
      [46.1, 48.8, 51.4],
      [46.4, 49.1, 51.7],
      [46.6, 49.3, 52.0],
      [46.8, 49.5, 52.2],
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
      [85.5, 91.9, 98.3],
      [89.3, 96.1, 102.9],
      [92.9, 99.9, 107.0],
      [96.1, 103.3, 110.9],
      [99.2, 106.7, 114.6],
      [102.1, 110.0, 118.2],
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
      [10.5, 13.3, 16.7],
      [11.3, 14.3, 18.0],
      [12.0, 15.3, 19.4],
      [12.7, 16.3, 20.9],
      [13.4, 17.3, 22.4],
      [14.1, 18.3, 23.9],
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
      [45.1, 47.6, 50.2],
      [45.7, 48.3, 50.9],
      [46.3, 49.0, 51.6],
      [46.8, 49.5, 52.2],
      [47.1, 49.9, 52.6],
      [47.4, 50.2, 52.9],
      [47.6, 50.4, 53.2],
      [47.8, 50.7, 53.4],
    ],
  },
};

/// 由 P3 / P50 / P97 反推 LMS。
///
/// 解 a^L + b^L = 2（a=P3/P50，b=P97/P50），取非零根；
/// 右偏分布时 L 为负。S 由 P97 的 z=1.88079 反解。
({double l, double m, double s}) _lmsOf(double p3, double p50, double p97) {
  final a = p3 / p50;
  final b = p97 / p50;
  double f(double l) => math.pow(a, l) + math.pow(b, l) - 2;

  var l = 0.0;
  if (f(-1e-4) < 0) {
    var lo = -5.0;
    var hi = -1e-4;
    for (var i = 0; i < 120; i++) {
      final mid = (lo + hi) / 2;
      if (f(mid) > 0) {
        lo = mid;
      } else {
        hi = mid;
      }
    }
    l = (lo + hi) / 2;
  }

  final s = l.abs() < 1e-6
      ? math.log(b) / 1.88079
      : (math.pow(b, l).toDouble() - 1) / (l * 1.88079);
  return (l: l, m: p50, s: s);
}

/// 由 LMS 与 z 值反推测量值。
double _valueAtZ(double l, double m, double s, double z) {
  if (l.abs() < 1e-6) return m * math.exp(s * z);
  final base = 1 + l * s * z;
  if (base <= 0) return 0;
  return m * math.pow(base, 1 / l).toDouble();
}

GrowthRefPoint _pointOf(int month, double p3, double p50, double p97) {
  final lms = _lmsOf(p3, p50, p97);
  return GrowthRefPoint(
    days: month * kAvgMonthDays,
    p3: p3,
    p50: p50,
    p97: p97,
    p15: _valueAtZ(lms.l, lms.m, lms.s, -1.036433),
    p85: _valueAtZ(lms.l, lms.m, lms.s, 1.036433),
    l: lms.l,
    m: lms.m,
    s: lms.s,
  );
}

final Map<String, Map<String, List<GrowthRefPoint>>> _ref = () {
  final out = <String, Map<String, List<GrowthRefPoint>>>{};
  _raw.forEach((sex, metrics) {
    out[sex] = {
      for (final e in metrics.entries)
        e.key: [
          for (var i = 0; i < e.value.length; i++)
            _pointOf(
              kGrowthPointMonths[i],
              e.value[i][0],
              e.value[i][1],
              e.value[i][2],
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
      double mix(double from, double to) => from + (to - from) * t;
      return GrowthRefPoint(
        days: days,
        p3: mix(a.p3, b.p3),
        p50: mix(a.p50, b.p50),
        p97: mix(a.p97, b.p97),
        p15: mix(a.p15, b.p15),
        p85: mix(a.p85, b.p85),
        l: mix(a.l, b.l),
        m: mix(a.m, b.m),
        s: mix(a.s, b.s),
      );
    }
  }
  return list.last;
}

/// 早产儿矫正月龄对应的天数；未填预产期或预产期不晚于出生日期时返回实际天数。
double correctedAgeDays({
  required DateTime birth,
  required String dueDate,
  required DateTime at,
}) {
  final actual = at.difference(birth).inMinutes / (60 * 24);
  final due = DateTime.tryParse(dueDate);
  if (due == null) return actual;
  final offset = due.difference(birth).inMinutes / (60 * 24);
  if (offset <= 0) return actual;
  final corrected = actual - offset;
  return corrected < 0 ? 0 : corrected;
}

/// 正态分布 CDF 的近似（仅用于展示粗略百分位）。
double _erf(double x) {
  final sign = x < 0 ? -1.0 : 1.0;
  final ax = x.abs();
  final t = 1 / (1 + 0.3275911 * ax);
  final y =
      1 -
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
  if (ref == null || !(ref.m > 0) || !(ref.s > 0)) return null;
  var z = ref.l.abs() < 1e-6
      ? math.log(value / ref.m) / ref.s
      : (math.pow(value / ref.m, ref.l).toDouble() - 1) / (ref.l * ref.s);
  if (z.isNaN || z.isInfinite) return null;
  z = z.clamp(-8.0, 8.0);
  final p = 50 * (1 + _erf(z / math.sqrt2));
  final rounded = p.round();
  return rounded < 1 ? 1 : (rounded > 99 ? 99 : rounded);
}
