import 'package:flutter_test/flutter_test.dart';
import 'package:yayangji/core/growth/growth_reference.dart';
import 'package:yayangji/core/health/health_rules.dart';
import 'package:yayangji/core/stats/day_summary.dart';
import 'package:yayangji/core/time/day_window.dart';
import 'package:yayangji/data/models/entry.dart';
import 'package:yayangji/state/app_state.dart';

import 'helpers/test_env.dart';

/// 旧版 `computeStats` 的独立复刻：只按 typeKind 认瓶喂/亲喂/户外，
/// 不用单位反推，用来验证新实现同数据下数字一致。
Map<String, double> oldTotals(Iterable<Entry> entries) {
  var bottle = 0.0;
  var breast = 0.0;
  var feed = 0;
  var sleep = 0;
  var diaper = 0;
  var water = 0.0;
  var sun = 0.0;
  for (final e in entries) {
    if (e.category == 'milk') {
      feed++;
      if (e.typeKind == 'bottle') bottle += e.amount;
      if (e.typeKind == 'breast') breast += e.amount;
    } else if (e.category == 'sleep') {
      if (e.typeKind != 'wake' && e.typeKind != 'awake') {
        sleep += (e.durationMin != null && e.durationMin! > 0)
            ? e.durationMin!
            : e.amount.round();
      }
    } else if (e.category == 'diaper') {
      diaper++;
    } else if (e.category == 'water') {
      water += e.amount;
    } else if (e.category == 'sun') {
      if (e.typeKind == 'outdoor') sun += e.amount;
    }
  }
  return {
    'bottle': bottle,
    'breast': breast,
    'feed': feed.toDouble(),
    'sleep': sleep.toDouble(),
    'diaper': diaper.toDouble(),
    'water': water,
    'sun': sun,
  };
}

Entry _entry({
  required String id,
  required String category,
  String type = '',
  String typeKind = '',
  double amount = 0,
  String unit = '',
  Map<String, String> attrs = const {},
  DateTime? at,
}) {
  final stamp = at ?? kTestNow;
  return Entry(
    id: id,
    babyId: 'test',
    category: category,
    type: type,
    typeKind: typeKind,
    amount: amount,
    unit: unit,
    ts: stamp.millisecondsSinceEpoch,
    dayKey: parentingDayKey(stamp),
    createdAt: stamp.millisecondsSinceEpoch,
    updatedAt: stamp.millisecondsSinceEpoch,
    attrs: attrs,
  );
}

void main() {
  test('今日概览、七天内各天数字与旧版算法一致', () async {
    final env = await createTestEnv();
    addTearDown(env.dispose);

    final today = oldTotals(env.state.todayEntries);
    final totals = env.state.todayTotals;
    expect(totals.bottleMl, today['bottle']);
    expect(totals.breastMin.toDouble(), today['breast']);
    expect(totals.feedCount.toDouble(), today['feed']);
    expect(totals.sleepMin.toDouble(), today['sleep']);
    expect(totals.diaperCount.toDouble(), today['diaper']);
    expect(totals.waterMl, today['water']);
    expect(totals.sunMin.toDouble(), today['sun']);

    // 报告里引用的固定值（kTestNow = 2026-03-18 20:30 的种子数据）。
    expect(totals.bottleMl, 220);
    expect(totals.breastMin, 38);
    expect(totals.feedCount, 4);
    expect(totals.sleepMin, 535);
    expect(totals.diaperCount, 3);
    expect(totals.waterMl, 30);
    expect(totals.sunMin, 15);

    for (final key in env.state.weekDayKeys) {
      final ref = oldTotals(
        env.state.weekEntries.where((e) => e.dayKey == key),
      );
      final got = env.state.totalsOn(key);
      expect(got.bottleMl, ref['bottle'], reason: '$key 瓶喂量');
      expect(got.feedCount.toDouble(), ref['feed'], reason: '$key 喂奶次数');
      expect(got.diaperCount.toDouble(), ref['diaper'], reason: '$key 尿裤次数');
      expect(got.sleepMin.toDouble(), ref['sleep'], reason: '$key 睡眠分钟');
    }

    final bars = [
      for (final key in env.state.weekDayKeys)
        env.state.totalsOn(key).bottleMl,
    ];
    expect(bars, [590, 590, 590, 590, 590, 590, 220]);
    expect(
      [for (final key in env.state.weekDayKeys) env.state.totalsOn(key).feedCount],
      [6, 6, 6, 6, 6, 6, 4],
    );
  });

  test('上一周期按天聚合与七项口径一致', () async {
    final env = await createTestEnv();
    addTearDown(env.dispose);
    final state = env.state;
    final keys = state.weekDayKeys;
    final from = keys.first;
    final to = keys.last;
    final fields = <String, double Function(DayTotals)>{
      'bottle': (t) => t.bottleMl,
      'breast': (t) => t.breastMin.toDouble(),
      'feed': (t) => t.feedCount.toDouble(),
      'sleep': (t) => t.sleepMin.toDouble(),
      'diaper': (t) => t.diaperCount.toDouble(),
      'water': (t) => t.waterMl,
      'sun': (t) => t.sunMin.toDouble(),
    };
    for (final entry in fields.entries) {
      final sums = await state.metricDailyValues(entry.key, from, to);
      for (final key in keys) {
        expect(
          sums[key] ?? 0,
          entry.value(state.totalsOn(key)),
          reason: '${entry.key} @ $key',
        );
      }
    }
  });

  test('今日小结按当天实际出现的类别全量输出', () async {
    final env = await createTestEnv();
    addTearDown(env.dispose);

    final rows = daySummaryRows(env.state.todayEntries);
    expect(
      rows.map((r) => r.key).toList(),
      ['milk', 'diaper', 'water', 'sun', 'sleep', 'temp', 'measure', 'med', 'care'],
    );
    final text = {for (final r in rows) r.key: r.text};
    expect(text['milk'], '4 次 · 瓶喂 220 ml · 亲喂 38 分');
    expect(text['diaper'], '3 次 · 尿尿 ×2 · 拉屎 ×1');
    expect(text['water'], '1 次 · 30 ml');
    expect(text['sun'], '1 次 · 15 分');
    expect(text['sleep'], '共 8 小时 55 分 · 3 次');
    expect(text['temp'], '1 次 · 最高 36.8 °C');
    expect(text['measure'], '身长 53.8 cm · 体重 4.3 kg · 头围 37.2 cm');
    expect(text['med'], '1 次 · 维生素D 400 IU');
    expect(text['care'], '1 次 · 洗澡 ×1');
  });

  test('健康信号：种子数据给出尿量偏少与睡眠偏少', () async {
    final env = await createTestEnv();
    addTearDown(env.dispose);
    final state = env.state;
    final result = evaluateHealth(
      todayEntries: state.todayEntries,
      vaxEntries: state.vaxEntries,
      birth: state.baby!.birth,
      ageDays: state.ageDays,
      now: state.now,
      leadDays: state.vaxLeadDays,
      overdueDays: state.vaxOverdueDays,
    );

    expect(result.young, isTrue);
    expect(result.hasData, isTrue);
    expect(result.checkedTemp, 1);
    expect(result.checkedDiaper, 3);
    expect(result.checkedPoop, 1);
    expect(result.checkedSleepH.toStringAsFixed(1), '8.9');
    expect(result.signals.map((s) => s.kind).toSet(), {'urine', 'sleep'});
    expect(result.signals.every((s) => s.isConsult), isTrue);
    for (final s in result.signals) {
      expect(s.entryId.isNotEmpty, isTrue, reason: '${s.kind} 要能定位到记录');
    }

    expect(result.plan.done.length, 2);
    expect(result.plan.booked.length, 1);
    expect(result.plan.overdue.length, 1);
    expect(result.plan.overdue.first.name, '乙肝疫苗');
    expect(result.plan.overdue.first.dose, 2);
    expect(result.plan.overdue.first.dueDays, -14);
    expect(result.plan.upcoming.length, 14);
  });

  test('健康信号：体温按部位换算后分档', () {
    // 40 天龄，落在 0–3 月龄档。
    final birth = calendarKey(kTestNow.subtract(const Duration(days: 40)));
    HealthResult run(double temp, String site) => evaluateHealth(
          todayEntries: [
            _entry(
              id: 't1',
              category: 'temp',
              type: site,
              typeKind: 'axillary',
              amount: temp,
              unit: '°C',
            ),
          ],
          vaxEntries: const [],
          birth: birth,
          ageDays: 40,
          now: kTestNow,
          leadDays: 3,
          overdueDays: 14,
        );

    expect(run(37.6, '腋温').signals.first.level, 'consult');
    expect(run(37.3, '腋温').signals.first.level, 'observe');
    expect(run(35.4, '腋温').signals.first.title, '体温偏低');
    // 耳温 37.7 换算成腋温 37.4，只到观察档。
    expect(run(37.7, '耳温').signals.first.level, 'observe');
    // 38.0 额温换算 38.1，直接建议咨询。
    expect(run(38.0, '额温').signals.first.level, 'consult');
  });

  test('健康信号：稀便与异常大便', () {
    List<Entry> stools(int n, Map<String, String> attrs) => [
          for (var i = 0; i < n; i++)
            _entry(
              id: 's$i',
              category: 'diaper',
              type: '拉屎',
              typeKind: 'poop',
              attrs: attrs,
              at: kTestNow.subtract(Duration(minutes: i)),
            ),
        ];
    HealthResult run(List<Entry> entries) => evaluateHealth(
          todayEntries: entries,
          vaxEntries: const [],
          birth: '',
          ageDays: 40,
          now: kTestNow,
          leadDays: 3,
          overdueDays: 14,
        );

    final loose = run(stools(3, const {'偏稀': '偏稀'}));
    expect(loose.signals.any((s) => s.kind == 'stool' && !s.isConsult), isTrue);
    final abnormal = run(stools(1, const {'有血丝': '有血丝'}));
    expect(abnormal.signals.any((s) => s.kind == 'stool' && s.isConsult), isTrue);
  });

  test('疫苗计划：应种日进入提醒期会出现在健康信号里', () {
    final now = DateTime(2026, 3, 18, 9);
    final result = evaluateHealth(
      todayEntries: [
        _entry(
          id: 'd1',
          category: 'diaper',
          type: '尿尿',
          typeKind: 'pee',
          at: now,
        ),
      ],
      vaxEntries: const [],
      birth: calendarKey(DateTime(2026, 2, 18)),
      ageDays: 28,
      now: now,
      leadDays: 3,
      overdueDays: 14,
    );
    final vax = result.signals.where((s) => s.kind == 'vax').toList();
    expect(vax, isNotEmpty);
    expect(vax.first.vaxName, '乙肝疫苗');
    expect(vax.first.isConsult, isFalse);
  });

  test('今日小结：当天多次测量取最新一条（输入为时间倒序）', () {
    Entry measure(String id, DateTime at, double h, double w, double head) {
      final ms = at.millisecondsSinceEpoch;
      return Entry(
        id: id,
        babyId: 'test',
        category: 'measure',
        type: '测量',
        ts: ms,
        dayKey: parentingDayKey(at),
        heightCm: h,
        weightKg: w,
        headCm: head,
        createdAt: ms,
        updatedAt: ms,
      );
    }

    // 与 EntryDao 一致：新的排在前面。
    final entries = [
      measure('new', DateTime(2026, 3, 18, 19), 60, 6.5, 40),
      measure('old', DateTime(2026, 3, 18, 9), 53.8, 4.3, 37.2),
    ];
    final row = daySummaryRows(entries).firstWhere((r) => r.key == 'measure');
    expect(row.text, '身长 60 cm · 体重 6.5 kg · 头围 40 cm');
  });

  test('健康信号：干爽与只有大便的尿裤不抵尿湿次数', () {
    final entries = [
      _entry(
        id: 'wet',
        category: 'diaper',
        type: '尿尿',
        typeKind: 'pee',
        at: kTestNow.subtract(const Duration(minutes: 30)),
      ),
      for (var i = 0; i < 4; i++)
        _entry(
          id: 'dry$i',
          category: 'diaper',
          type: '干爽',
          typeKind: 'dry',
          at: kTestNow.subtract(Duration(minutes: 5 + i)),
        ),
    ];
    final result = evaluateHealth(
      todayEntries: entries,
      vaxEntries: const [],
      birth: calendarKey(kTestNow.subtract(const Duration(days: 40))),
      ageDays: 40,
      now: kTestNow,
      leadDays: 3,
      overdueDays: 14,
    );
    final urine = result.signals.where((s) => s.kind == 'urine').toList();
    expect(urine, isNotEmpty);
    // 只有 1 次尿湿，参考 6 次 → 差距达到咨询档。
    expect(urine.first.isConsult, isTrue);
    expect(urine.first.body, contains('1 次尿湿'));
    expect(urine.first.entryId, 'wet', reason: '来源应是那条湿尿裤');
  });

  test('健康信号：没填出生日期时不按婴儿档判断年龄阈值', () {
    final result = evaluateHealth(
      todayEntries: [
        _entry(
          id: 't-fever',
          category: 'temp',
          type: '腋温',
          typeKind: 'axillary',
          amount: 37.8,
          unit: '°C',
        ),
        _entry(
          id: 'd1',
          category: 'diaper',
          type: '尿尿',
          typeKind: 'pee',
        ),
        _entry(
          id: 's1',
          category: 'sleep',
          type: '入睡',
          typeKind: 'asleep',
          amount: 60,
          unit: '分',
        ),
        _entry(
          id: 'poop-blood',
          category: 'diaper',
          type: '拉屎',
          typeKind: 'poop',
          attrs: const {'有血丝': '有血丝'},
        ),
      ],
      vaxEntries: const [],
      birth: '',
      ageDays: 0,
      now: kTestNow,
      leadDays: 3,
      overdueDays: 14,
    );

    expect(result.ageKnown, isFalse);
    expect(
      result.signals.where(
        (s) => s.kind == 'temp' || s.kind == 'urine' || s.kind == 'sleep',
      ),
      isEmpty,
      reason: '缺出生日期时不应落 0–3 月龄阈值',
    );
    // 大便性状不受月龄影响，仍然照常提示。
    expect(result.signals.any((s) => s.kind == 'stool'), isTrue);
  });

  test('健康信号：多条偏稀大便以最新一条为来源', () {
    List<Entry> loose(int n) => [
          for (var i = 0; i < n; i++)
            _entry(
              id: 's$i',
              category: 'diaper',
              type: '拉屎',
              typeKind: 'poop',
              attrs: const {'偏稀': '偏稀'},
              // s0 最新，依次往前。
              at: kTestNow.subtract(Duration(minutes: i * 30)),
            ),
        ];
    final result = evaluateHealth(
      todayEntries: loose(3),
      vaxEntries: const [],
      birth: '',
      ageDays: 40,
      now: kTestNow,
      leadDays: 3,
      overdueDays: 14,
    );
    final stool =
        result.signals.firstWhere((s) => s.kind == 'stool' && !s.isConsult);
    expect(stool.entryId, 's0');
  });

  test('成长参考带与百分位', () {
    expect(growthRefAt('height', 'female', 0)!.p50, 49.1);
    final a = growthRefAt('height', 'female', 30)!.p50;
    final b = growthRefAt('height', 'female', 60)!.p50;
    expect(b, greaterThan(a));
    final p = estimateGrowthPercentile('height', 'female', 42, 53.8);
    expect(p, isNotNull);
    expect(p!, inInclusiveRange(20, 40));
    expect(estimateGrowthPercentile('weight', 'male', 0, null), isNull);
    expect(estimateGrowthPercentile('head', 'male', 42, 40.0), inInclusiveRange(1, 99));
  });
}
