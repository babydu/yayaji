import 'package:flutter_test/flutter_test.dart';
import 'package:yayangji/core/stats/composition_stats.dart';
import 'package:yayangji/core/stats/day_stats.dart';
import 'package:yayangji/core/stats/stat_range.dart';
import 'package:yayangji/data/models/entry.dart';

var _seq = 0;

Entry _entry({
  required String category,
  String type = '',
  String typeKind = '',
  double amount = 0,
  int? start,
  int? end,
  int? durationMin,
  String dayKey = '2026-11-20',
}) {
  final stamp = DateTime(2026, 11, 20, 12).millisecondsSinceEpoch;
  return Entry(
    id: 'e${_seq++}',
    babyId: 'b',
    category: category,
    ts: end ?? start ?? stamp,
    dayKey: dayKey,
    type: type,
    typeKind: typeKind,
    amount: amount,
    startTs: start,
    endTs: end,
    durationMin: durationMin,
    createdAt: stamp,
    updatedAt: stamp,
  );
}

int _ms(DateTime d) => d.millisecondsSinceEpoch;

void main() {
  setUp(() => _seq = 0);

  test('喂养按次数拆分，四层相加等于总喂养次数', () {
    final entries = [
      _entry(category: 'milk', typeKind: 'breast'),
      _entry(category: 'milk', typeKind: 'breast'),
      _entry(category: 'milk', typeKind: 'bottle', type: '母乳瓶喂'),
      _entry(category: 'milk', typeKind: 'bottle', type: '配方奶'),
      _entry(category: 'milk', typeKind: 'solid', type: '米粉'),
    ];
    final data = compositionOf(
      category: 'milk',
      entries: entries,
      imperial: false,
    )!;
    expect(data.values, [2, 1, 1, 1]);
    expect(data.values.fold<double>(0, (a, b) => a + b), 5);
    expect(DayStats.of(entries).base.feedCount, 5);
  });

  test('睡眠按 18:00–06:00 重叠切分，昼夜相加恒等于时长', () {
    // 17:00–19:00：白天 60 分钟，夜间 60 分钟。
    final duskStart = DateTime(2026, 11, 20, 17);
    final duskEnd = DateTime(2026, 11, 20, 19);
    // 05:00–07:00：夜间 60 分钟，白天 60 分钟。
    final dawnStart = DateTime(2026, 11, 20, 5);
    final dawnEnd = DateTime(2026, 11, 20, 7);
    // 22:00–次日 06:00：整段都在夜间。
    final nightStart = DateTime(2026, 11, 20, 22);
    final nightEnd = DateTime(2026, 11, 21, 6);

    final data = compositionOf(
      category: 'sleep',
      entries: [
        _entry(
          category: 'sleep',
          typeKind: 'asleep',
          start: _ms(duskStart),
          end: _ms(duskEnd),
          durationMin: 120,
        ),
        _entry(
          category: 'sleep',
          typeKind: 'asleep',
          start: _ms(dawnStart),
          end: _ms(dawnEnd),
          durationMin: 120,
        ),
        _entry(
          category: 'sleep',
          typeKind: 'asleep',
          start: _ms(nightStart),
          end: _ms(nightEnd),
          durationMin: 480,
        ),
      ],
      imperial: false,
    )!;
    expect(data.values[0], 60 + 60 + 480);
    expect(data.values[1], 60 + 60);
    expect(data.values.fold<double>(0, (a, b) => a + b), 720);
  });

  test('每天睡眠堆叠和与趋势里的睡眠总时长一致', () {
    final d1 = '2026-11-20';
    final d2 = '2026-11-21';
    final nightStart = DateTime(2026, 11, 20, 20);
    final nightEnd = DateTime(2026, 11, 21, 3);
    final entries = [
      _entry(
        category: 'sleep',
        typeKind: 'asleep',
        start: _ms(nightStart),
        end: _ms(nightEnd),
        durationMin: 420,
        dayKey: d1,
      ),
      _entry(
        category: 'sleep',
        typeKind: 'asleep',
        amount: 45,
        dayKey: d2,
      ),
      _entry(
        category: 'sleep',
        typeKind: 'wake',
        durationMin: 10,
        dayKey: d2,
      ),
    ];
    final grouped = <String, List<Entry>>{
      d1: [entries[0]],
      d2: [entries[1], entries[2]],
    };
    for (final key in [d1, d2]) {
      final data = compositionOf(
        category: 'sleep',
        entries: grouped[key]!,
        imperial: false,
      )!;
      final stacked = data.values.fold<double>(0, (a, b) => a + b);
      expect(stacked, DayStats.of(grouped[key]!).base.sleepMin.toDouble());
    }
  });

  test('尿裤按类型计数，未知类型落到「其他」，总数不丢', () {
    final data = compositionOf(
      category: 'diaper',
      entries: [
        _entry(category: 'diaper', type: '尿尿'),
        _entry(category: 'diaper', type: '拉屎'),
        _entry(category: 'diaper', type: '混合'),
        _entry(category: 'diaper', type: '尿尿'),
        _entry(category: 'diaper', type: '旧类型'),
      ],
      imperial: false,
    )!;
    expect(data.values, [2, 1, 1, 0, 1]);
    expect(data.values.fold<double>(0, (a, b) => a + b), 5);
  });

  test('喝水按 ml 相加，英制只影响展示单位', () {
    final entries = [
      _entry(category: 'water', type: '白开水', amount: 100),
      _entry(category: 'water', type: '水杯', amount: 50),
    ];
    final metric = compositionOf(
      category: 'water',
      entries: entries,
      imperial: false,
    )!;
    expect(metric.unit, 'ml');
    expect(metric.values, [100, 50, 0, 0]);

    final imperial = compositionOf(
      category: 'water',
      entries: entries,
      imperial: true,
    )!;
    expect(imperial.unit, 'fl oz');
    expect(imperial.values[0], closeTo(100 / 29.5735, 0.001));
  });

  test('超过 45 天折成周柱，列数与周标签和趋势图一致', () {
    final range = StatRange(
      kind: StatRangeKind.custom,
      fromKey: '2026-10-01',
      toKey: '2026-11-24',
    );
    expect(range.weekly, isTrue);
    final days = range.dayKeys();
    final grouped = <String, List<Entry>>{};
    for (final d in days) {
      grouped[d] = [_entry(category: 'diaper', type: '尿尿', dayKey: d)];
    }

    final columns = compositionColumns(
      category: 'diaper',
      days: days,
      grouped: grouped,
      imperial: false,
      weekly: true,
    );
    final buckets = weeklySumBuckets(days, List<double>.filled(days.length, 1));
    expect(columns.length, buckets.length);
    expect(columns.first.label, buckets.first.label);
    expect(columns.last.label, buckets.last.label);
    // 每一列的尿尿层之和等于总天数。
    final sum = columns.fold<double>(
      0,
      (a, c) => a + c.values.fold<double>(0, (x, y) => x + y),
    );
    expect(sum, days.length.toDouble());
  });

  test('不支持的类别不做构成', () {
    expect(
      compositionOf(
        category: 'temp',
        entries: const <Entry>[],
        imperial: false,
      ),
      isNull,
    );
  });
}
