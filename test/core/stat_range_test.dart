import 'package:flutter_test/flutter_test.dart';
import 'package:yayangji/core/stats/stat_range.dart';

void main() {
  group('统计区间预设', () {
    const today = '2026-03-18';

    test('近 7 天 / 近 30 天含今天', () {
      final d7 = StatRange.preset(StatRangeKind.d7, todayKey: today);
      expect(d7.fromKey, '2026-03-12');
      expect(d7.toKey, today);
      expect(d7.days, 7);
      expect(d7.weekly, isFalse);

      final d30 = StatRange.preset(StatRangeKind.d30, todayKey: today);
      expect(d30.fromKey, '2026-02-17');
      expect(d30.days, 30);
    });

    test('本月从 1 号到今天，上月整月', () {
      final month = StatRange.preset(
        StatRangeKind.thisMonth,
        todayKey: today,
      );
      expect(month.fromKey, '2026-03-01');
      expect(month.toKey, today);
      expect(month.days, 18);

      final last = StatRange.preset(
        StatRangeKind.lastMonth,
        todayKey: today,
      );
      expect(last.fromKey, '2026-02-01');
      expect(last.toKey, '2026-02-28');
      expect(last.days, 28);
    });

    test('跨年：1 月的上月是去年 12 月', () {
      final last = StatRange.preset(
        StatRangeKind.lastMonth,
        todayKey: '2026-01-05',
      );
      expect(last.fromKey, '2025-12-01');
      expect(last.toKey, '2025-12-31');
    });
  });

  group('自定义区间', () {
    test('不能晚于今天，跨度最多 366 天', () {
      final r = StatRange.custom(
        '2024-01-01',
        '2027-05-01',
        todayKey: '2026-11-19',
      );
      expect(r.toKey, '2026-11-19');
      expect(r.days, StatRange.maxSpanDays);

      final tooLong = StatRange.custom(
        '2024-01-01',
        '2026-11-19',
        todayKey: '2026-11-19',
      );
      expect(tooLong.days, 366);
      expect(tooLong.fromKey, '2025-11-19');
    });

    test('起点晚于终点时自动对调', () {
      final r = StatRange.custom(
        '2026-03-18',
        '2026-03-01',
        todayKey: '2026-03-18',
      );
      expect(r.fromKey, '2026-03-01');
      expect(r.toKey, '2026-03-18');
      expect(r.days, 18);
    });

    test('超过 45 天改按周汇总', () {
      final r = StatRange.custom(
        '2026-01-01',
        '2026-03-18',
        todayKey: '2026-03-18',
      );
      expect(r.days, 77);
      expect(r.weekly, isTrue);
    });
  });

  group('周汇总', () {
    test('7 天一格求和，末格不足 7 天也保留', () {
      final days = StatRange.custom(
        '2026-01-01',
        '2026-01-17',
        todayKey: '2026-03-18',
      ).dayKeys();
      final values = [for (var i = 0; i < days.length; i++) i + 1.0];

      final buckets = weeklySumBuckets(days, values);
      expect(buckets, hasLength(3));
      expect(buckets[0].value, 28); // 1..7
      expect(buckets[1].value, 77); // 8..14
      expect(buckets[2].value, 48); // 15..17
      expect(buckets[2].dayCount, 3);
      expect(buckets[0].label, '1/1–1/7');
      expect(buckets[2].label, '1/15–1/17');
    });
  });

  test('近 30 天缓存判断', () {
    final d7 = StatRange.preset(StatRangeKind.d7, todayKey: '2026-03-18');
    expect(d7.withinRecentMonth('2026-03-18'), isTrue);

    final custom = StatRange.custom(
      '2026-01-01',
      '2026-01-20',
      todayKey: '2026-03-18',
    );
    expect(custom.withinRecentMonth('2026-03-18'), isFalse);
  });
}
