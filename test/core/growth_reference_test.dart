import 'package:flutter_test/flutter_test.dart';
import 'package:yayangji/core/growth/growth_reference.dart';

void main() {
  test('0–60 月参考点齐全，P3 < P15 < P50 < P85 < P97', () {
    expect(kGrowthPointMonths.first, 0);
    expect(kGrowthPointMonths.last, 60);
    for (final sex in ['male', 'female']) {
      for (final metric in ['height', 'weight', 'head']) {
        for (final month in [0, 1, 3, 6, 12, 24, 36, 48, 60]) {
          final ref = growthRefAt(metric, sex, month * kAvgMonthDays);
          expect(ref, isNotNull, reason: '$sex-$metric-$month');
          expect(ref!.p3, lessThan(ref.p15), reason: '$sex-$metric-$month');
          expect(ref.p15, lessThan(ref.p50));
          expect(ref.p50, lessThan(ref.p85));
          expect(ref.p85, lessThan(ref.p97));
        }
      }
    }
  });

  test('超出 0–60 月时取端点，不返回 null', () {
    final low = growthRefAt('height', 'female', -10);
    final high = growthRefAt('weight', 'male', 80 * kAvgMonthDays);
    expect(low, isNotNull);
    expect(high, isNotNull);
    expect(low!.p50, growthRefAt('height', 'female', 0)!.p50);
    expect(high!.p50, growthRefAt('weight', 'male', 60 * kAvgMonthDays)!.p50);
  });

  test('P50 / P3 / P97 处估算出的百分位贴近对应值', () {
    const ageDays = 12 * 30.4375;
    final ref = growthRefAt('weight', 'male', ageDays)!;
    expect(estimateGrowthPercentile('weight', 'male', ageDays, ref.p50), 50);
    expect(
      estimateGrowthPercentile('weight', 'male', ageDays, ref.p3),
      closeTo(3, 1),
    );
    expect(
      estimateGrowthPercentile('weight', 'male', ageDays, ref.p97),
      closeTo(97, 1),
    );
    expect(
      estimateGrowthPercentile('weight', 'male', ageDays, ref.p50 * 3),
      greaterThan(97),
    );
    expect(
      estimateGrowthPercentile('weight', 'male', ageDays, ref.p50 / 3),
      lessThan(3),
    );
    expect(estimateGrowthPercentile('weight', 'male', ageDays, null), isNull);
  });

  test('早产矫正月龄：按预产期回推，未填或预产期早于出生时用实际天数', () {
    final birth = DateTime(2026, 1, 1);
    final at = DateTime(2026, 4, 11); // 出生后 100 天
    // 预产期晚 42 天，矫正后 58 天。
    expect(
      correctedAgeDays(birth: birth, dueDate: '2026-02-12', at: at),
      closeTo(58, 0.01),
    );
    expect(
      correctedAgeDays(birth: birth, dueDate: '', at: at),
      closeTo(100, 0.01),
    );
    expect(
      correctedAgeDays(birth: birth, dueDate: '2025-12-20', at: at),
      closeTo(100, 0.01),
    );
    // 矫正下限为 0，不会出现负月龄。
    expect(
      correctedAgeDays(birth: birth, dueDate: '2026-06-01', at: at),
      0,
    );
  });
}
