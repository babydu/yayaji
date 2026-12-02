import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/stats/composition_stats.dart';
import '../../core/stats/day_stats.dart';
import '../../core/stats/stat_range.dart';
import '../../core/theme/tokens.dart';
import '../../core/theme/yaya_theme.dart';
import '../../core/time/day_window.dart';
import '../../data/categories.dart';
import '../../data/models/entry.dart';
import '../../l10n/app_lang.dart';
import '../../l10n/formats.dart';
import '../../l10n/names.dart';
import '../../l10n/tr.dart';
import '../../state/app_scope.dart';
import '../../state/app_state.dart';
import '../../widgets/m_card.dart';
import '../../widgets/m_note.dart';
import '../../widgets/m_stat_grid.dart';
import '../../widgets/m_toast.dart';

class TrendPage extends StatefulWidget {
  const TrendPage({super.key, this.active = true});

  /// 页面是否正被显示。IndexedStack 会把五个页面都建出来，
  /// 没显示时不去查上一周期，免得在后台白跑一次查询。
  final bool active;

  @override
  State<TrendPage> createState() => _TrendPageState();
}

enum _CompareBase { yesterday, weekAvg, lastWeek }

extension on _CompareBase {
  String get label => switch (this) {
    _CompareBase.yesterday => tr('昨天'),
    _CompareBase.weekAvg => tr('近 7 天均值'),
    _CompareBase.lastWeek => tr('上周同期'),
  };

  String get shortLabel => switch (this) {
    _CompareBase.yesterday => tr('昨天'),
    _CompareBase.weekAvg => tr('均值'),
    _CompareBase.lastWeek => tr('上周'),
  };
}

class _TrendPageState extends State<TrendPage> {
  static const Set<String> _coreKeys = {
    'bottle',
    'feed',
    'solid',
    'sleep',
    'diaper',
    'water',
    'sun',
  };

  /// 长周期健康事项不参与区间图，统一在「健康 · 健康事项」按事项罗列。
  static final Set<String> _healthKeys = kHealthEventCategories.toSet();

  StatRangeKind _kind = StatRangeKind.d7;
  String? _customFrom;
  String? _customTo;
  String _metric = 'bottle';
  _CompareBase _base = _CompareBase.yesterday;

  StatRange? _range;
  List<Entry>? _rangeEntries;
  int _loadedRev = -1;
  bool _loadingRange = false;

  // 上一个等长周期的对比数据：按天取回，展示时再对齐当前图表的列。
  String? _cmpKey;
  String _cmpLabel = '';
  List<double?>? _cmpRaw;
  bool _cmpLoading = false;

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final t = context.tokens;
    final imperial = state.isImperial;
    final custom = _customDefs(state);
    final metrics = dayMetrics(custom: custom);

    final range = _syncRange(state);
    final days = range.dayKeys();
    final entries = _syncRangeEntries(state, range);

    // 对比卡固定看最近 30 天，跟随今天，不受统计区间影响。
    final allDays = state.dayKeysOf(30);
    final allGrouped = <String, List<Entry>>{};
    for (final e in state.monthEntries) {
      allGrouped.putIfAbsent(e.dayKey, () => <Entry>[]).add(e);
    }
    final allStats = <String, DayStats>{
      for (final d in allDays)
        d: DayStats.of(allGrouped[d] ?? const <Entry>[]),
    };
    final todayStats = allStats[allDays.last]!;
    final yesterdayStats = allStats[allDays[28]]!;
    final prev7Stats = [
      for (var i = 22; i < 29; i++) allStats[allDays[i]]!,
    ];
    final lastWeekStats = allStats[allDays[22]]!;

    final grouped = <String, List<Entry>>{};
    for (final e in entries ?? const <Entry>[]) {
      grouped.putIfAbsent(e.dayKey, () => <Entry>[]).add(e);
    }
    final rangeStats = [
      for (final d in days) DayStats.of(grouped[d] ?? const <Entry>[]),
    ];

    final chartMetrics = [
      for (final m in metrics)
        if (m.chart && !_healthKeys.contains(m.key)) m,
    ];
    final present = <String>{};
    for (final s in rangeStats) {
      for (final m in chartMetrics) {
        if (m.pick(s) > 0) present.add(m.key);
      }
    }
    final available = [
      for (final m in chartMetrics)
        if (_coreKeys.contains(m.key) || present.contains(m.key)) m,
    ];
    final selected = available.firstWhere(
      (m) => m.key == _metric,
      orElse: () => available.first,
    );

    final compare =
        (!widget.active ||
                selected.snapshot ||
                selected.key == 'temp' ||
                _loadingRange ||
                (entries?.isEmpty ?? true))
            ? null
            : _syncCompare(state, selected, range);

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(13, 13, 13, 56),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _rangeBar(t, range),
          const SizedBox(height: 7),
          Text(
            tr('出牙、测量、用药、疫苗不跟随统计区间，已移到「健康 · 健康事项」。'),
            style: YayaText.body(t, 10.5, color: t.muted, height: 1.45),
          ),
          Gap.v9,
          _SleepStripCard(
            days: state.dayKeysOf(7),
            entries: state.monthEntries,
          ),
          Gap.v9,
          _CompareCard(
            // 健康事项统一在健康页罗列，不在这里再出一份「今天 vs 对照」。
            metrics: [
              for (final m in metrics)
                if (!_healthKeys.contains(m.key)) m,
            ],
            today: todayStats,
            yesterday: yesterdayStats,
            prev7: prev7Stats,
            lastWeek: lastWeekStats,
            base: _base,
            imperial: imperial,
            onBase: (v) => setState(() => _base = v),
            todayKey: allDays.last,
          ),
          Gap.v9,
          _sectionHeader(
            t,
            tr('日常统计'),
            tr('{span} · {n} 天{weekly}', {
              'span': range.spanText,
              'n': range.days,
              'weekly': range.weekly ? tr(' · 按周汇总') : '',
            }),
          ),
          Gap.v6,
          _metricChips(available),
          Gap.v9,
          if (entries == null)
            MCard(
              title: tr('正在读取这段时间的记录…'),
              meta: range.label,
              child: MNote(tr('数据只在本机读取，稍等一下。')),
            )
          else if (entries.isEmpty)
            MCard(
              title: tr('{range}还没有记录', {'range': range.label}),
              meta: tr('空态'),
              child: MNote(
                tr(
                  '记下第一笔之后，这里会按类别生成走势图、均值与构成。'
                  '没有记录的日期按 0 计，不代表那天真的一无所记。',
                ),
              ),
            )
          else ...[
            _chartCard(
              selected,
              days,
              rangeStats,
              entries,
              imperial,
              range,
              state,
              compare,
            ),
            ..._compositionCards(
              selected,
              entries,
              grouped,
              days,
              imperial,
              range,
              t,
            ),
          ],
          Gap.v9,
          _DayNightCard(entries: state.todayEntries),
        ],
      ),
    );
  }

  // ---- 统计区间 ----

  /// 区间变化时清掉旧数据，避免短暂显示上一段区间的数字。
  StatRange _syncRange(AppState state) {
    final next = _computeRange(state);
    final prev = _range;
    if (prev == null || prev.key != next.key) {
      _range = next;
      _rangeEntries = null;
      _loadedRev = -1;
      _loadingRange = false;
    }
    return next;
  }

  StatRange _computeRange(AppState state) {
    final today = state.todayKey;
    if (_kind == StatRangeKind.custom) {
      return StatRange.custom(
        _customFrom ?? shiftDayKey(today, -6),
        _customTo ?? today,
        todayKey: today,
      );
    }
    return StatRange.preset(_kind, todayKey: today);
  }

  /// 近 30 天直接用内存里的记录；更长的区间按需查库并缓存。
  List<Entry>? _syncRangeEntries(AppState state, StatRange range) {
    if (range.withinRecentMonth(state.todayKey)) {
      return [
        for (final e in state.monthEntries)
          if (e.dayKey.compareTo(range.fromKey) >= 0 &&
              e.dayKey.compareTo(range.toKey) <= 0)
            e,
      ];
    }
    if (_rangeEntries != null && _loadedRev == state.dataRev) {
      return _rangeEntries;
    }
    if (!_loadingRange) {
      _loadingRange = true;
      final key = range.key;
      final rev = state.dataRev;
      state
          .entriesBetweenKeys(range.fromKey, range.toKey)
          .then((list) {
            if (!mounted || _range?.key != key) return;
            setState(() {
              _rangeEntries = list;
              _loadedRev = rev;
              _loadingRange = false;
            });
          })
          .catchError((_) {
            if (mounted) setState(() => _loadingRange = false);
          });
    }
    return null;
  }

  void _selectKind(StatRangeKind kind) {
    if (kind == StatRangeKind.custom) {
      _pickCustomRange();
      return;
    }
    if (_kind == kind) return;
    setState(() {
      _kind = kind;
      _range = null;
    });
  }

  Future<void> _pickCustomRange() async {
    final state = AppScope.of(context);
    final today = parseDayKey(state.todayKey)!;
    final start = _customFrom == null
        ? today.subtract(const Duration(days: 6))
        : parseDayKey(_customFrom!) ?? today;
    final end = _customTo == null
        ? today
        : parseDayKey(_customTo!) ?? today;
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2018, 1, 1),
      lastDate: today,
      initialDateRange: DateTimeRange(start: start, end: end),
      helpText: tr('选择统计区间'),
      saveText: tr('确定'),
    );
    if (picked == null || !mounted) return;

    var fromKey = calendarKey(picked.start);
    var toKey = calendarKey(picked.end);
    final clamped = StatRange.custom(fromKey, toKey, todayKey: state.todayKey);
    if (clamped.key != '$fromKey|$toKey') {
      showToast(
        context,
        tr('最多统计 {n} 天，已截取最近一段', {
          'n': StatRange.maxSpanDays,
        }),
      );
    }
    fromKey = clamped.fromKey;
    toKey = clamped.toKey;

    setState(() {
      _kind = StatRangeKind.custom;
      _customFrom = fromKey;
      _customTo = toKey;
      _range = null;
    });
  }

  // ---- 顶部范围切换 ----

  Widget _rangeBar(AppTokens t, StatRange range) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            _MetricChip(
              key: const ValueKey('trend-range-7'),
              label: tr('近 7 天'),
              selected: _kind == StatRangeKind.d7,
              onTap: () => _selectKind(StatRangeKind.d7),
            ),
            _MetricChip(
              key: const ValueKey('trend-range-30'),
              label: tr('近 30 天'),
              selected: _kind == StatRangeKind.d30,
              onTap: () => _selectKind(StatRangeKind.d30),
            ),
            _MetricChip(
              key: const ValueKey('trend-range-month'),
              label: tr('本月'),
              selected: _kind == StatRangeKind.thisMonth,
              onTap: () => _selectKind(StatRangeKind.thisMonth),
            ),
            _MetricChip(
              key: const ValueKey('trend-range-last-month'),
              label: tr('上月'),
              selected: _kind == StatRangeKind.lastMonth,
              onTap: () => _selectKind(StatRangeKind.lastMonth),
            ),
            _MetricChip(
              key: const ValueKey('trend-range-custom'),
              label: tr('自定义'),
              selected: _kind == StatRangeKind.custom,
              onTap: () => _selectKind(StatRangeKind.custom),
            ),
          ],
        ),
        const SizedBox(height: 7),
        Text(
          tr('{span} · {n} 天{weekly}', {
            'span': range.spanText,
            'n': range.days,
            'weekly': range.weekly ? tr(' · 按周汇总') : '',
          }),
          style: YayaText.mono(t, 10, color: t.muted),
        ),
      ],
    );
  }

  Widget _sectionHeader(AppTokens t, String title, String meta) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.baseline,
      textBaseline: TextBaseline.alphabetic,
      children: [
        Text(title, style: YayaText.display(t, 14.5)),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            meta,
            textAlign: TextAlign.right,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: YayaText.mono(t, 10, color: t.muted),
          ),
        ),
      ],
    );
  }

  Widget _metricChips(List<DayMetric> metrics) {
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: [
        for (final m in metrics)
          _MetricChip(
            key: ValueKey('trend-metric-${m.key}'),
            label: m.label,
            selected: m.key ==
                (metrics.any((x) => x.key == _metric) ? _metric : ''),
            onTap: () => setState(() => _metric = m.key),
          ),
      ],
    );
  }

  static String _shortDate(String dayKey) {
    final d = parseDayKey(dayKey);
    if (d == null) return dayKey;
    if (kAppLang == AppLang.en) return fmtMonthDayCompact(d);
    return '${d.month}/${d.day}';
  }

  /// 上一个等长周期：普通区间按长度向前平移；本月 / 上月按「日期对齐」，
  /// 上个月没有对应日期的天数留空，不再凑数。
  ({String fromKey, String toKey, String label}) _previousRange(
    StatRange range,
  ) {
    if (range.kind == StatRangeKind.thisMonth ||
        range.kind == StatRangeKind.lastMonth) {
      final first = parseDayKey(range.fromKey)!;
      final prevFirst = DateTime(first.year, first.month - 1, 1);
      final prevLast = DateTime(first.year, first.month, 0);
      final span = math.min(range.days, prevLast.day);
      final to = DateTime(prevFirst.year, prevFirst.month, span);
      final fromKey = calendarKey(prevFirst);
      final toKey = calendarKey(to);
      return (
        fromKey: fromKey,
        toKey: toKey,
        label: tr('对比 {from}–{to}{note}', {
          'from': _shortDate(fromKey),
          'to': _shortDate(toKey),
          'note': span < range.days
              ? tr('（按日期对齐，月末多出的天数不参与）')
              : '',
        }),
      );
    }
    final fromKey = shiftDayKey(range.fromKey, -range.days);
    final toKey = shiftDayKey(range.fromKey, -1);
    return (
      fromKey: fromKey,
      toKey: toKey,
      label: tr('对比 {from}–{to}{note}', {
        'from': _shortDate(fromKey),
        'to': _shortDate(toKey),
        'note': '',
      }),
    );
  }

  /// 读上一周期的每日值。走库里的按天聚合，不把整段记录读进内存。
  _CompareSeries? _syncCompare(AppState state, DayMetric m, StatRange range) {
    final spec = _previousRange(range);
    final key = '${range.key}|${m.key}|${state.dataRev}';
    if (_cmpKey != key) {
      if (_cmpLoading) return null;
      _cmpKey = key;
      _cmpLabel = spec.label;
      _cmpRaw = null;
      _cmpLoading = true;
      state.metricDailyValues(m.key, spec.fromKey, spec.toKey).then((map) {
        if (!mounted) return;
        final span =
            parseDayKey(spec.toKey)!.difference(parseDayKey(spec.fromKey)!).inDays;
        final prevDays = [
          for (var i = 0; i <= span; i++) shiftDayKey(spec.fromKey, i),
        ];
        final aligned = <double?>[
          for (var i = 0; i < range.days; i++)
            i < prevDays.length ? (map[prevDays[i]] ?? 0) : null,
        ];
        setState(() {
          _cmpLoading = false;
          if (_cmpKey == key) _cmpRaw = aligned;
        });
      }).catchError((_) {
        if (mounted) setState(() => _cmpLoading = false);
      });
      return null;
    }
    final raw = _cmpRaw;
    if (raw == null) return null;
    return _CompareSeries(
      label: _cmpLabel,
      values: raw,
      hasData: raw.any((v) => (v ?? 0) > 0),
    );
  }

  /// 对比值同样按 7 天合成一格；全空的一格保持 null，不画 0。
  static List<double?> _bucketNullable(List<double?> values, int buckets) {
    return [
      for (var b = 0; b < buckets; b++)
        () {
          final start = b * 7;
          final end = math.min(start + 7, values.length);
          var sum = 0.0;
          var any = false;
          for (var i = start; i < end; i++) {
            final v = values[i];
            if (v == null) continue;
            sum += v;
            any = true;
          }
          return any ? sum : null;
        }(),
    ];
  }

  /// 最小二乘直线拟合，只用有记录的点，避免把「没记」当成 0 拉低趋势。
  static ({double a, double b})? _fitTrend(List<double> values) {
    if (values.length < 5) return null;
    final xs = <double>[];
    final ys = <double>[];
    for (var i = 0; i < values.length; i++) {
      if (values[i] > 0) {
        xs.add(i.toDouble());
        ys.add(values[i]);
      }
    }
    if (xs.length < 4) return null;
    final n = xs.length;
    final mx = xs.reduce((a, b) => a + b) / n;
    final my = ys.reduce((a, b) => a + b) / n;
    var num = 0.0;
    var den = 0.0;
    for (var i = 0; i < n; i++) {
      num += (xs[i] - mx) * (ys[i] - my);
      den += (xs[i] - mx) * (xs[i] - mx);
    }
    if (den == 0) return null;
    final slope = num / den;
    return (a: my - slope * mx, b: slope);
  }

  Widget _chartCard(
    DayMetric m,
    List<String> days,
    List<DayStats> stats,
    List<Entry> entries,
    bool imperial,
    StatRange range,
    AppState state,
    _CompareSeries? compare,
  ) {
    final t = context.tokens;
    final title = tr('{range}{title}', {
      'range': range.label,
      'title': m.title,
    });
    final unit = _displayUnit(m, imperial);

    if (m.snapshot) {
      return MCard(
        title: title,
        meta: tr('记录卡'),
        child: _SnapshotSection(metric: m.key, entries: entries),
      );
    }

    if (m.key == 'temp') {
      return MCard(
        title: title,
        meta: '°C',
        child: _TempChart(days: days, entries: entries),
      );
    }

    final raw = [for (final s in stats) m.pick(s)];
    final values = [for (final v in raw) _displayValue(m, v, imperial)];
    final average =
        values.fold<double>(0, (a, b) => a + b) / values.length;
    final decimals = _displayDecimals(m, imperial);
    final recordedDays = stats.where((s) => !s.isEmpty).length;
    final color = m.category == 'custom' ? t.accent : t.category(m.category);

    // 长区间按周汇总，避免 366 根柱子挤在一起。
    final buckets = range.weekly ? weeklySumBuckets(days, values) : null;
    final chartDays = buckets != null
        ? [for (final b in buckets) b.label]
        : days;
    final chartValues = buckets != null
        ? [for (final b in buckets) b.value]
        : values;
    final per = buckets != null ? tr('周') : tr('日');
    final bar = state.setting('chartType.${m.key}', 'line') == 'bar';

    // 上一周期的对比值：口径换算后，按与当前图表相同的列宽对齐。
    List<double?>? cmpChart;
    if (compare != null && compare.hasData) {
      final conv = [
        for (final v in compare.values)
          v == null ? null : _displayValue(m, v, imperial),
      ];
      cmpChart = buckets == null
          ? conv
          : _bucketNullable(conv, buckets.length);
    }
    final trend = _fitTrend(chartValues);

    var maxValue = 0.0;
    var maxIndex = 0;
    for (var i = 0; i < chartValues.length; i++) {
      if (chartValues[i] > maxValue) {
        maxValue = chartValues[i];
        maxIndex = i;
      }
    }

    final summary = StringBuffer();
    if (average > 0) {
      final maxPart = maxValue > 0
          ? tr('，{which} {v} {unit}（{at}）', {
              'which': buckets != null ? tr('单周最高') : tr('最高'),
              'v': trimNumber(maxValue, decimals: decimals),
              'unit': unit,
              'at': buckets != null
                  ? chartDays[maxIndex]
                  : _shortDate(days[maxIndex]),
            })
          : '';
      summary.write(
        tr('{range}平均 {v} {unit} / 日{max}。', {
          'range': range.label,
          'v': trimNumber(average, decimals: decimals),
          'unit': unit,
          'max': maxPart,
        }),
      );
    } else {
      summary.write(tr('{range}没有这一类记录。', {'range': range.label}));
    }
    if (m.note.isNotEmpty) summary.write(m.note);
    if (trend != null && trend.b.abs() > 0.005) {
      summary.write(
        tr('趋势线平均每{per}{dir} {v} {unit}，只是这段时间的方向提示，不是预测。', {
          'per': per,
          'dir': trend.b > 0 ? tr('增加') : tr('减少'),
          'v': trimNumber(trend.b.abs(), decimals: 1),
          'unit': unit,
        }),
      );
    }

    return MCard(
      title: title,
      meta: tr('{unit} / {per}', {'unit': unit, 'per': per}),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Text(tr('图形'), style: YayaText.mono(t, 10, color: t.muted)),
              const SizedBox(width: 7),
              _MetricChip(
                key: const ValueKey('trend-chart-line'),
                label: tr('折线'),
                selected: !bar,
                onTap: () =>
                    state.setSetting('chartType.${m.key}', 'line'),
              ),
              const SizedBox(width: 6),
              _MetricChip(
                key: const ValueKey('trend-chart-bar'),
                label: tr('柱状'),
                selected: bar,
                onTap: () => state.setSetting('chartType.${m.key}', 'bar'),
              ),
            ],
          ),
          const SizedBox(height: 7),
          _TrendChart(
            days: chartDays,
            values: chartValues,
            compare: cmpChart,
            decimals: decimals,
            unit: unit,
            color: color,
            bar: bar,
            trend: trend,
          ),
          if (cmpChart != null) ...[
            const SizedBox(height: 6),
            _CompareLegend(
              label: compare!.label,
              color: color,
              bar: bar,
            ),
          ],
          const SizedBox(height: 9),
          MNote(summary.toString()),
          if (compare != null && !compare.hasData) ...[
            const SizedBox(height: 7),
            MNote(
              tr('{label}没有记录，暂时无从对比。', {
                'label': compare.label,
              }),
              plain: true,
            ),
          ],
          const SizedBox(height: 7),
          MNote(
            tr('{range}里有 {n} 天有本机记录{tail}。', {
              'range': range.label,
              'n': recordedDays,
              'tail': buckets != null
                  ? tr('；按周汇总，每格是 7 天合计')
                  : tr('；没有记录的日期按 0 计'),
            }),
            plain: true,
            hintId: 'trend.chart',
          ),
        ],
      ),
    );
  }

  /// 趋势卡下方的构成：环形图（整体占比）+ 按天/按周堆叠（逐日分层）。
  /// 两张图共用 [compositionOf] 输出的 label / value，口径不会互相打架。
  List<Widget> _compositionCards(
    DayMetric m,
    List<Entry> entries,
    Map<String, List<Entry>> grouped,
    List<String> days,
    bool imperial,
    StatRange range,
    AppTokens t,
  ) {
    final data = compositionOf(
      category: m.category,
      entries: entries,
      imperial: imperial,
    );
    if (data == null || !data.hasData) return const [];
    final palette = _compositionPalette(t, m.category);
    final slices = [
      for (final s in data.slices)
        if (s.value > 0)
          _Slice(s.label, s.value, palette[s.index % palette.length]),
    ];
    final total = slices.fold<double>(0, (a, s) => a + s.value);
    if (total <= 0) return const [];
    final compUnit = displayUnit(data.unit);

    final widgets = <Widget>[
      Gap.v9,
      if (slices.length >= 2)
        MCard(
          title: tr('{range}{title}', {
            'range': range.label,
            'title': data.title,
          }),
          meta: compUnit,
          child: _CompositionBody(
            slices: slices,
            total: total,
            unit: compUnit,
          ),
        ),
    ];

    final columns = days.length >= 2
        ? compositionColumns(
            category: m.category,
            days: days,
            grouped: grouped,
            imperial: imperial,
            weekly: range.weekly,
          )
        : const <CompositionColumn>[];
    final columnTotal = columns.fold<double>(
      0,
      (a, c) => a + c.values.fold<double>(0, (x, y) => x + y),
    );
    if (columns.length >= 2 && columnTotal > 0) {
      widgets.add(Gap.v9);
      widgets.add(
        MCard(
          title: tr('{range}按{period}构成', {
            'range': range.label,
            'period': range.weekly ? tr('周') : tr('天'),
          }),
          meta: data.title,
          child: _CompositionStack(
            columns: columns,
            slices: data.slices,
            palette: palette,
            unit: compUnit,
            note: _compositionNote(m.category, range.weekly),
          ),
        ),
      );
    }
    return widgets;
  }

  static List<Color> _compositionPalette(AppTokens t, String category) =>
      switch (category) {
        'milk' => [t.milk, t.water, t.accent, t.sun],
        'sleep' => [t.sleep, t.sun],
        'diaper' => [t.water, t.dry, t.med, t.muted, t.borderStrong],
        'water' => [t.water, t.accent, t.milk, t.measure],
        _ => [t.accent],
      };

  static String _compositionNote(String category, bool weekly) {
    final base = switch (category) {
      'milk' => tr('每根柱子是当天的喂养次数，按亲喂、母乳瓶喂、配方奶、辅食分层。'),
      'sleep' => tr('睡眠按与 18:00–06:00 的重叠时长拆成夜间和白天，'
          '各层相加等于当天睡眠总时长。'),
      'diaper' => tr('每根柱子是当天换尿裤的次数，按尿尿、拉屎、混合、干爽分层。'),
      'water' => tr('每根柱子是当天的喝水量，按白开水、水杯、吸管杯分层。'),
      _ => '',
    };
    return weekly
        ? '$base ${tr('区间超过 {n} 天，每根柱子是 7 天合计。', {
            'n': StatRange.weeklyThreshold,
          })}'
        : base;
  }

  Map<String, CustomMetricDef> _customDefs(AppState state) {
    final out = <String, CustomMetricDef>{};
    for (final c in state.customCategories) {
      out[c.id] = CustomMetricDef(
        label: c.label,
        unit: c.unit,
        decimals: _countUnit(c.unit) ? 0 : 1,
      );
    }
    for (final e in state.monthEntries) {
      if (e.category != 'custom' || e.customCategoryId.isEmpty) continue;
      out.putIfAbsent(
        e.customCategoryId,
        () => CustomMetricDef(
          label: e.type.isEmpty ? tr('自定义记录') : e.type,
          unit: e.unit.isEmpty ? '次' : e.unit,
          decimals: e.unit == '次' ? 0 : 1,
        ),
      );
    }
    return out;
  }

  static bool _countUnit(String unit) =>
      unit == '次' || unit == '颗' || unit == '段';

  static double _displayValue(DayMetric m, double v, bool imperial) =>
      imperial && m.unit == 'ml' ? v / mlPerFlOz : v;

  static String _displayUnit(DayMetric m, bool imperial) =>
      imperial && m.unit == 'ml' ? 'fl oz' : displayUnit(m.unit);

  static int _displayDecimals(DayMetric m, bool imperial) =>
      imperial && m.unit == 'ml' ? 1 : m.decimals;
}

/// 今天 vs 昨天 / 近 7 天均值 / 上周同期。
class _CompareCard extends StatelessWidget {
  const _CompareCard({
    required this.metrics,
    required this.today,
    required this.yesterday,
    required this.prev7,
    required this.lastWeek,
    required this.base,
    required this.imperial,
    required this.onBase,
    required this.todayKey,
  });

  final List<DayMetric> metrics;
  final DayStats today;
  final DayStats yesterday;
  final List<DayStats> prev7;
  final DayStats lastWeek;
  final _CompareBase base;
  final bool imperial;
  final ValueChanged<_CompareBase> onBase;
  final String todayKey;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final rows = <(DayMetric, double, double)>[];
    for (final m in metrics) {
      final cur = m.pick(today);
      final ref = switch (base) {
        _CompareBase.yesterday => m.pick(yesterday),
        _CompareBase.weekAvg => prev7.isEmpty
            ? 0.0
            : prev7.map(m.pick).fold<double>(0, (a, b) => a + b) /
                  prev7.length,
        _CompareBase.lastWeek => m.pick(lastWeek),
      };
      if (cur == 0 && ref == 0) continue;
      rows.add((m, cur, ref));
    }

    return MCard(
      title: tr('今天 vs 对照'),
      meta: tr('{date} · 今天', {'date': _shortDate(todayKey)}),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final b in _CompareBase.values)
                _MetricChip(
                  key: ValueKey('trend-base-${b.name}'),
                  label: b.label,
                  selected: base == b,
                  onTap: () => onBase(b),
                ),
            ],
          ),
          const SizedBox(height: 9),
          if (rows.isEmpty)
            MNote(
              tr('今天和{base}都没有可对比的记录。', {'base': base.label}),
            )
          else ...[
            _headerRow(t),
            Divider(color: t.border, height: 13, thickness: 0.6),
            for (var i = 0; i < rows.length; i++) ...[
              if (i > 0) Divider(color: t.border, height: 1, thickness: 0.4),
              _compareRow(t, rows[i]),
            ],
          ],
          const SizedBox(height: 9),
          MNote(
            tr(
              '对比值按育儿日统计；基线为 0 时不显示百分比，用「—」表示。'
              '近 7 天均值取今天之前的 7 天，没有记录的日期按 0 计。',
            ),
            plain: true,
            hintId: 'trend.compare',
          ),
        ],
      ),
    );
  }

  Widget _headerRow(AppTokens t) {
    final style = YayaText.mono(t, 9.5, color: t.muted);
    Widget cell(String text, {int flex = 3}) => Expanded(
      flex: flex,
      child: Align(
        alignment: Alignment.centerRight,
        child: Text(text, maxLines: 1, style: style),
      ),
    );
    return Row(
      children: [
        Expanded(
          flex: 4,
          child: Text(tr('指标'), maxLines: 1, style: style),
        ),
        cell(tr('今天')),
        cell(base.shortLabel),
        cell(tr('变化')),
      ],
    );
  }

  Widget _compareRow(AppTokens t, (DayMetric, double, double) row) {
    final (m, cur, ref) = row;
    final delta = _fmtDelta(m, cur, ref);
    final deltaColor = ref <= 0 || (cur - ref).abs() < 0.0001
        ? t.muted
        : (cur > ref ? t.milk : t.water);
    Widget cell(String text, {int flex = 3, Color? color}) => Expanded(
      flex: flex,
      child: Align(
        alignment: Alignment.centerRight,
        child: FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerRight,
          child: Text(
            text,
            maxLines: 1,
            softWrap: false,
            style: YayaText.mono(
              t,
              10.5,
              color: color ?? t.fg,
              weight: color == null ? FontWeight.w400 : FontWeight.w600,
            ),
          ),
        ),
      ),
    );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: [
          Expanded(
            flex: 4,
            child: Text(
              m.label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: YayaText.body(t, 11, color: t.fg),
            ),
          ),
          cell(_fmtMetric(m, cur, imperial)),
          cell(_fmtMetric(m, ref, imperial), color: t.muted),
          cell(delta, color: deltaColor),
        ],
      ),
    );
  }

  static String _fmtMetric(DayMetric m, double v, bool imperial) {
    if (v == 0) return '—';
    if (m.key == 'sleep') {
      return tr('{v} 小时', {
        'v': trimNumber(v / 60, decimals: 1),
      });
    }
    if (m.unit == '°C') return '${v.toStringAsFixed(1)} °C';
    if (imperial && m.unit == 'ml') {
      return '${trimNumber(v / mlPerFlOz, decimals: 1)} fl oz';
    }
    final unit = displayUnit(m.unit.isEmpty ? '次' : m.unit);
    return tr('{v} {unit}', {
      'v': trimNumber(v, decimals: m.decimals),
      'unit': unit,
    });
  }

  static String _fmtDelta(DayMetric m, double cur, double ref) {
    if (ref <= 0) return '—';
    if (m.unit == '°C') {
      final d = cur - ref;
      final sign = d >= 0 ? '+' : '-';
      return '$sign${d.abs().toStringAsFixed(1)} °C';
    }
    final pct = (cur - ref) / ref * 100;
    final sign = pct >= 0 ? '+' : '-';
    return '$sign${pct.abs().toStringAsFixed(0)}%';
  }
}

/// 7 天睡眠条带：一行一夜，横轴 06:00 → 次日 06:00。
class _SleepStripCard extends StatelessWidget {
  const _SleepStripCard({required this.days, required this.entries});

  final List<String> days;
  final List<Entry> entries;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final startMin = dayStartMinutes;
    final rows = [for (final d in days) _rowOf(d)];
    final totalMin = rows.fold<int>(0, (a, r) => a + r.minutes);
    final average = rows.isEmpty ? 0 : totalMin / rows.length;
    _SleepRow? longest;
    for (final r in rows) {
      if (r.minutes <= 0) continue;
      if (longest == null || r.minutes > longest.minutes) longest = r;
    }

    return MCard(
      title: tr('睡眠条带'),
      meta: tr('最近 {n} 天 · {from} → 次日 {to}', {
        'n': days.length,
        'from': _clockOf(startMin),
        'to': _clockOf(startMin),
      }),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (rows.every((r) => r.minutes == 0))
            MNote(
              tr('最近 {n} 天没有睡眠记录，记一段睡眠后这里会出现条带。', {
                'n': days.length,
              }),
            )
          else ...[
            for (final r in rows) _rowTile(t, r),
            const SizedBox(height: 5),
            _axis(t, startMin),
            const SizedBox(height: 7),
            Wrap(
              spacing: 12,
              runSpacing: 5,
              children: [
                _LegendItem(color: t.sleep, text: tr('睡眠')),
                _LegendItem(
                  color: t.border.withValues(alpha: 0.32),
                  text: tr('夜间 {from}–{to}', {
                    'from': _clockOf(startMin + 720),
                    'to': _clockOf(startMin),
                  }),
                ),
                _LegendItem(
                  color: t.sleep.withValues(alpha: 0.42),
                  text: tr('不足 15 分钟'),
                ),
              ],
            ),
            const SizedBox(height: 8),
            MNote(
              tr(
                '近 {n} 天平均每夜 {avg}{longest}。'
                '条带按睡眠实际发生的时段绘制：一段跨夜睡眠整段画在它发生的那一夜，'
                '与「今日概览」按醒来日累计的口径会差一天；夜醒次数按当夜记录统计。',
                {
                  'n': days.length,
                  'avg': durationText(average.round()),
                  'longest': longest == null
                      ? ''
                      : tr('，最长 {dur}（{date}）', {
                          'dur': durationText(longest.minutes),
                          'date': _shortDate(longest.dayKey),
                        }),
                },
              ),
              hintId: 'trend.sleepStrip',
            ),
          ],
        ],
      ),
    );
  }

  _SleepRow _rowOf(String dayKey) {
    final start = dayStartOf(dayKey).millisecondsSinceEpoch;
    final end = start + const Duration(hours: 24).inMilliseconds;
    final segments = <_SleepSeg>[];
    var minutes = 0;
    for (final e in entries) {
      if (e.category == 'sleep') {
        if (e.typeKind == 'wake' || e.typeKind == 'awake') continue;
      } else {
        continue;
      }
      final segEnd = e.endTs ?? e.ts;
      final dur = (e.durationMin != null && e.durationMin! > 0)
          ? e.durationMin!
          : e.amount.round();
      final segStart = e.startTs ?? segEnd - dur * 60000;
      final from = math.max(segStart, start);
      final to = math.min(segEnd, end);
      if (to <= from) continue;
      segments.add(
        _SleepSeg(
          left: (from - start) / (end - start),
          width: (to - from) / (end - start),
          short: (to - from) < const Duration(minutes: 15).inMilliseconds,
        ),
      );
      minutes += (to - from) ~/ 60000;
    }
    var wake = 0;
    for (final e in entries) {
      if (e.category != 'sleep') continue;
      if (e.typeKind != 'wake' && e.typeKind != 'awake') continue;
      if (e.ts >= start && e.ts < end) wake++;
    }
    return _SleepRow(
      dayKey: dayKey,
      segments: segments,
      minutes: minutes,
      wakeCount: wake,
    );
  }

  Widget _rowTile(AppTokens t, _SleepRow row) {
    final bits = <String>[];
    bits.add(row.minutes > 0 ? durationText(row.minutes) : tr('无睡眠'));
    if (row.segments.isNotEmpty) {
      bits.add(tr('{n} 段', {'n': row.segments.length}));
    }
    if (row.wakeCount > 0) {
      bits.add(tr('夜醒 {n} 次', {'n': row.wakeCount}));
    }
    return Padding(
      padding: const EdgeInsets.only(bottom: 7),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Text(
                '${_shortDate(row.dayKey)} ${_weekdayShort(row.dayKey)}',
                style: YayaText.mono(t, 10, color: t.muted),
              ),
              const Spacer(),
              Flexible(
                child: Text(
                  bits.join(' · '),
                  textAlign: TextAlign.right,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: YayaText.mono(t, 10.5, color: t.fg),
                ),
              ),
            ],
          ),
          const SizedBox(height: 3),
          LayoutBuilder(
            builder: (context, box) {
              final w = box.maxWidth;
              return ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: SizedBox(
                  height: 14,
                  child: Stack(
                    children: [
                      Positioned.fill(
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            color: t.bg,
                            border: Border.all(color: t.border, width: 0.5),
                            borderRadius: BorderRadius.circular(4),
                          ),
                        ),
                      ),
                      Positioned(
                        left: w * 0.5,
                        width: w * 0.5,
                        top: 0,
                        bottom: 0,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            color: t.border.withValues(alpha: 0.32),
                          ),
                        ),
                      ),
                      for (final tick in const [0.0, 0.25, 0.5, 0.75])
                        Positioned(
                          left: w * tick,
                          top: 0,
                          bottom: 0,
                          child: Container(width: 0.5, color: t.border),
                        ),
                      for (final seg in row.segments)
                        Positioned(
                          left: w * seg.left,
                          width: math.max(2, w * seg.width),
                          top: seg.short ? 5 : 3,
                          height: seg.short ? 4 : 8,
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              color: seg.short
                                  ? t.sleep.withValues(alpha: 0.42)
                                  : t.sleep,
                              borderRadius: BorderRadius.circular(3),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _axis(AppTokens t, int startMin) {
    final labels = [
      for (final h in const [0, 6, 12, 18, 24]) _hourOf(startMin + h * 60),
    ];
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        for (final label in labels)
          Text(label, style: YayaText.mono(t, 9, color: t.muted)),
      ],
    );
  }
}

class _SleepRow {
  const _SleepRow({
    required this.dayKey,
    required this.segments,
    required this.minutes,
    required this.wakeCount,
  });

  final String dayKey;
  final List<_SleepSeg> segments;
  final int minutes;
  final int wakeCount;
}

class _SleepSeg {
  const _SleepSeg({
    required this.left,
    required this.width,
    required this.short,
  });

  final double left;
  final double width;
  final bool short;
}

/// 上一次查询到的对比周期。
class _CompareSeries {
  const _CompareSeries({
    required this.label,
    required this.values,
    required this.hasData,
  });

  final String label;

  /// 与当前图表的列一一对应；null 表示上个月没有这一天。
  final List<double?> values;
  final bool hasData;
}

class _CompareLegend extends StatelessWidget {
  const _CompareLegend({
    required this.label,
    required this.color,
    required this.bar,
  });

  final String label;
  final Color color;
  final bool bar;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Row(
      children: [
        Container(
          width: bar ? 9 : 14,
          height: bar ? 9 : 2.5,
          decoration: BoxDecoration(
            color: color.withValues(alpha: bar ? 0.20 : 0.45),
            borderRadius: BorderRadius.circular(bar ? 3 : 2),
          ),
        ),
        const SizedBox(width: 5),
        Expanded(
          child: Text(
            tr('浅色 = {label}', {'label': label}),
            style: YayaText.mono(t, 10, color: t.muted),
          ),
        ),
      ],
    );
  }
}

/// 趋势画布：可切折线 / 柱状，浅色叠加上一周期，虚线均值 + 趋势线。
class _TrendChart extends StatelessWidget {
  const _TrendChart({
    required this.days,
    required this.values,
    required this.compare,
    required this.decimals,
    required this.unit,
    required this.color,
    required this.bar,
    required this.trend,
  });

  final List<String> days;
  final List<double> values;

  /// 上一周期，与 [values] 同列；null 表示这一段没有可对比的天。
  final List<double?>? compare;
  final int decimals;
  final String unit;
  final Color color;
  final bool bar;
  final ({double a, double b})? trend;

  static const double _plotHeight = 104;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final compact = days.length > 10;
    var maxValue = values.fold<double>(0, math.max);
    for (final v in compare ?? const <double?>[]) {
      if (v != null && v > maxValue) maxValue = v;
    }
    final top = _niceTop(maxValue, unit);
    final average =
        values.isEmpty ? 0.0 : values.fold<double>(0, (a, b) => a + b) / values.length;

    Widget axisLabel(double v) => Text(
      _axisText(v, decimals),
      maxLines: 1,
      softWrap: false,
      style: YayaText.mono(t, 9.5, color: t.muted),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            SizedBox(
              width: 36,
              height: _plotHeight,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [axisLabel(top), axisLabel(top / 2), axisLabel(0)],
              ),
            ),
            const SizedBox(width: 6),
            Expanded(
              child: SizedBox(
                height: _plotHeight,
                child: RepaintBoundary(
                  child: CustomPaint(
                    painter: _TrendPainter(
                      values: values,
                      compare: compare,
                      top: top <= 0 ? 1 : top,
                      color: color,
                      grid: t.border.withValues(alpha: 0.55),
                      average: average,
                      bar: bar,
                      trend: trend,
                      trendColor: t.muted,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Row(
          children: [
            const SizedBox(width: 42),
            Expanded(
              child: compact
                  ? Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          _shortDate(days.first),
                          style: YayaText.mono(t, 9, color: t.muted),
                        ),
                        Text(
                          _shortDate(days.last),
                          style: YayaText.mono(
                            t,
                            9,
                            color: t.accentStrong,
                            weight: FontWeight.w600,
                          ),
                        ),
                      ],
                    )
                  : Row(
                      children: [
                        for (final d in days)
                          Expanded(
                            child: Center(
                              child: Text(
                                _shortDate(d),
                                maxLines: 1,
                                style: YayaText.mono(t, 9, color: t.muted),
                              ),
                            ),
                          ),
                      ],
                    ),
            ),
          ],
        ),
      ],
    );
  }

  static double _niceTop(double maxValue, String unit) {
    if (maxValue <= 0) return 4;
    final step = switch (unit) {
      'ml' || 'fl oz' => maxValue <= 500
          ? 50.0
          : (maxValue <= 1500 ? 100.0 : 500.0),
      '分' || 'min' => maxValue <= 240 ? 30.0 : 60.0,
      '克' || 'g/ml' => maxValue <= 100 ? 20.0 : 50.0,
      _ => maxValue <= 10 ? 2.0 : 5.0,
    };
    return math.max(step * 3, (maxValue / (step * 3)).ceil() * step * 3);
  }

  static String _axisText(double v, int decimals) {
    if (v == 0) return '0';
    if (v >= 1000) return trimNumber(v, decimals: 0);
    return trimNumber(v, decimals: decimals > 0 ? 1 : 0);
  }
}

/// 趋势画布：网格、均值虚线、浅色上一周期、长划线趋势，主体可折线或柱状。
class _TrendPainter extends CustomPainter {
  const _TrendPainter({
    required this.values,
    required this.compare,
    required this.top,
    required this.color,
    required this.grid,
    required this.average,
    required this.bar,
    required this.trend,
    required this.trendColor,
  });

  final List<double> values;
  final List<double?>? compare;
  final double top;
  final Color color;
  final Color grid;
  final double average;
  final bool bar;
  final ({double a, double b})? trend;
  final Color trendColor;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    if (w <= 0 || h <= 0) return;

    final gridPaint = Paint()
      ..color = grid
      ..strokeWidth = 1;
    for (var i = 0; i <= 2; i++) {
      final y = h * i / 2;
      canvas.drawLine(Offset(0, y), Offset(w, y), gridPaint);
    }
    if (values.isEmpty) return;

    double yOf(double v) =>
        h - 2 - (v / top).clamp(0.0, 1.0) * (h - 4);

    // 上一周期先画，压在本期下面。
    final cmp = compare;
    if (cmp != null) {
      if (bar) {
        _paintCompareBars(canvas, w, h, cmp);
      } else {
        _paintCompareLine(canvas, w, h, cmp);
      }
    }

    if (average > 0) {
      final y = yOf(average);
      final dash = Paint()
        ..color = color.withValues(alpha: 0.36)
        ..strokeWidth = 1;
      for (var x = 0.0; x < w; x += 6) {
        canvas.drawLine(
          Offset(x, y),
          Offset(math.min(x + 3, w), y),
          dash,
        );
      }
    }

    if (bar) {
      _paintBars(canvas, w, h);
    } else {
      _paintLine(canvas, w, h, yOf);
    }
    _paintTrend(canvas, w, h);
  }

  void _paintBars(Canvas canvas, double w, double h) {
    final slot = w / values.length;
    final bw = math.max(2.0, slot * 0.56);
    final paint = Paint()..color = color;
    for (var i = 0; i < values.length; i++) {
      final v = values[i];
      if (v <= 0) continue;
      final y = h - 2 - (v / top).clamp(0.0, 1.0) * (h - 4);
      final cx = slot * (i + 0.5);
      final rect = Rect.fromLTRB(cx - bw / 2, y, cx + bw / 2, h - 2);
      canvas.drawRRect(_barShape(rect), paint);
    }
  }

  void _paintCompareBars(
    Canvas canvas,
    double w,
    double h,
    List<double?> cmp,
  ) {
    final slot = w / values.length;
    final bw = math.max(2.0, slot * 0.86);
    final paint = Paint()..color = color.withValues(alpha: 0.20);
    final n = math.min(values.length, cmp.length);
    for (var i = 0; i < n; i++) {
      final v = cmp[i];
      if (v == null || v <= 0) continue;
      final y = h - 2 - (v / top).clamp(0.0, 1.0) * (h - 4);
      final cx = slot * (i + 0.5);
      final rect = Rect.fromLTRB(cx - bw / 2, y, cx + bw / 2, h - 2);
      canvas.drawRRect(_barShape(rect), paint);
    }
  }

  static RRect _barShape(Rect rect) {
    final r = Radius.circular(math.min(3.0, rect.height));
    return RRect.fromRectAndCorners(
      rect,
      topLeft: r,
      topRight: r,
    );
  }

  void _paintCompareLine(
    Canvas canvas,
    double w,
    double h,
    List<double?> cmp,
  ) {
    final paint = Paint()
      ..color = color.withValues(alpha: 0.45)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final dot = Paint()..color = color.withValues(alpha: 0.55);
    final n = values.length;
    final path = Path();
    var drawing = false;
    for (var i = 0; i < n && i < cmp.length; i++) {
      final v = cmp[i];
      if (v == null) {
        drawing = false;
        continue;
      }
      final x = n == 1 ? w / 2 : w * i / (n - 1);
      final y = h - 2 - (v / top).clamp(0.0, 1.0) * (h - 4);
      if (drawing) {
        path.lineTo(x, y);
      } else {
        path.moveTo(x, y);
        drawing = true;
      }
      if (n <= 31) canvas.drawCircle(Offset(x, y), 1.6, dot);
    }
    canvas.drawPath(path, paint);
  }

  void _paintLine(
    Canvas canvas,
    double w,
    double h,
    double Function(double) yOf,
  ) {
    final n = values.length;
    double xOf(int i) => n == 1 ? w / 2 : w * i / (n - 1);
    final path = Path()..moveTo(xOf(0), yOf(values[0]));
    for (var i = 1; i < n; i++) {
      path.lineTo(xOf(i), yOf(values[i]));
    }

    final area = Path.from(path)
      ..lineTo(w, h)
      ..lineTo(0, h)
      ..close();
    final fill = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          color.withValues(alpha: 0.18),
          color.withValues(alpha: 0.01),
        ],
      ).createShader(Offset(0, 0) & Size(w, h));
    canvas.drawPath(area, fill);

    final line = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas.drawPath(path, line);

    final dot = Paint()..color = color;
    if (n <= 31) {
      for (var i = 0; i < n; i++) {
        canvas.drawCircle(
          Offset(xOf(i), yOf(values[i])),
          i == n - 1 ? 3 : 1.8,
          dot,
        );
      }
    } else {
      canvas.drawCircle(Offset(xOf(n - 1), yOf(values[n - 1])), 3, dot);
    }
  }

  /// 最小二乘趋势：长划线，和均值的短虚线区分开。
  void _paintTrend(Canvas canvas, double w, double h) {
    final t = trend;
    final n = values.length;
    if (t == null || n < 2) return;
    final x0 = 0.0;
    final x1 = w;
    var y0 = h - 2 - (t.a / top).clamp(0.0, 1.0) * (h - 4);
    var y1 = h - 2 - ((t.a + t.b * (n - 1)) / top).clamp(0.0, 1.0) * (h - 4);
    final paint = Paint()
      ..color = trendColor.withValues(alpha: 0.55)
      ..strokeWidth = 1.4
      ..strokeCap = StrokeCap.round;
    const dash = 7.0;
    const gap = 4.0;
    final dx = x1 - x0;
    final dy = y1 - y0;
    final len = math.sqrt(dx * dx + dy * dy);
    if (len <= 0) return;
    final ux = dx / len;
    final uy = dy / len;
    var d = 0.0;
    while (d < len) {
      final e = math.min(d + dash, len);
      canvas.drawLine(
        Offset(x0 + ux * d, y0 + uy * d),
        Offset(x0 + ux * e, y0 + uy * e),
        paint,
      );
      d = e + gap;
    }
  }

  @override
  bool shouldRepaint(covariant _TrendPainter old) =>
      old.values != values ||
      old.compare != compare ||
      old.top != top ||
      old.color != color ||
      old.average != average ||
      old.bar != bar ||
      old.trend != trend;
}

/// 构成饼图的一格。
class _Slice {
  const _Slice(this.label, this.value, this.color);

  final String label;
  final double value;
  final Color color;
}

/// 环形图 + 图例，说明这段时间的类别构成。
class _CompositionBody extends StatelessWidget {
  const _CompositionBody({
    required this.slices,
    required this.total,
    required this.unit,
  });

  final List<_Slice> slices;
  final double total;
  final String unit;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        SizedBox(
          width: 104,
          height: 104,
          child: Stack(
            alignment: Alignment.center,
            children: [
              Positioned.fill(
                child: RepaintBoundary(
                  child: CustomPaint(
                    painter: _DonutPainter(slices: slices, total: total),
                  ),
                ),
              ),
              Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    trimNumber(total, decimals: 0),
                    style: YayaText.display(t, 15, height: 1.05),
                  ),
                  Text(
                    unit,
                    style: YayaText.mono(t, 9, color: t.muted),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final s in slices)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 2.5),
                  child: Row(
                    children: [
                      Container(
                        width: 8,
                        height: 8,
                        decoration: BoxDecoration(
                          color: s.color,
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                      const SizedBox(width: 7),
                      Expanded(
                        child: Text(
                          s.label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: YayaText.body(t, 11.5),
                        ),
                      ),
                      Text(
                        '${trimNumber(s.value, decimals: s.value % 1 == 0 ? 0 : 1)} $unit',
                        style: YayaText.mono(t, 10, color: t.muted),
                      ),
                      const SizedBox(width: 8),
                      SizedBox(
                        width: 34,
                        child: Text(
                          '${(s.value / total * 100).round()}%',
                          textAlign: TextAlign.right,
                          style: YayaText.mono(
                            t,
                            10,
                            color: t.muted,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

/// 按天（或按周）的堆叠柱：每列一天，颜色与上方环形图一致。
class _CompositionStack extends StatelessWidget {
  const _CompositionStack({
    required this.columns,
    required this.slices,
    required this.palette,
    required this.unit,
    required this.note,
  });

  final List<CompositionColumn> columns;
  final List<CompositionSlice> slices;
  final List<Color> palette;
  final String unit;
  final String note;

  static const double _plotHeight = 96;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final totals = [
      for (final c in columns) c.values.fold<double>(0, (a, b) => a + b),
    ];
    final maxTotal = totals.fold<double>(0, math.max);
    final top = _TrendChart._niceTop(maxTotal, unit);
    final usedLayers = [
      for (var i = 0; i < slices.length; i++)
        if (columns.any((c) => i < c.values.length && c.values[i] > 0)) i,
    ];
    final compact =
        columns.any((c) => c.label.contains('–')) || columns.length > 10;

    Widget axis(double v) => Text(
      _TrendChart._axisText(v, 0),
      maxLines: 1,
      softWrap: false,
      style: YayaText.mono(t, 9.5, color: t.muted),
    );

    Widget legend(int index) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(
            color: palette[index % palette.length],
            borderRadius: BorderRadius.circular(2),
          ),
        ),
        const SizedBox(width: 5),
        Text(
          slices[index].label,
          style: YayaText.body(t, 10.5, color: t.muted),
        ),
      ],
    );

    Widget columnLabel(String text, {bool strong = false}) => Text(
      text,
      maxLines: 1,
      softWrap: false,
      overflow: TextOverflow.ellipsis,
      style: YayaText.mono(
        t,
        9,
        color: strong ? t.accentStrong : t.muted,
        weight: strong ? FontWeight.w600 : FontWeight.w400,
      ),
    );

    return Semantics(
      label: tr('按天构成堆叠图，共 {n} 根柱子，最高合计 {v} {unit}', {
        'n': columns.length,
        'v': trimNumber(maxTotal, decimals: 0),
        'unit': unit,
      }),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: 10,
            runSpacing: 4,
            children: [for (final i in usedLayers) legend(i)],
          ),
          const SizedBox(height: 8),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              SizedBox(
                width: 36,
                height: _plotHeight,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [axis(top), axis(top / 2), axis(0)],
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: SizedBox(
                  height: _plotHeight,
                  child: RepaintBoundary(
                    child: CustomPaint(
                      painter: _StackPainter(
                        columns: columns,
                        palette: palette,
                        top: top <= 0 ? 1 : top,
                        grid: t.border.withValues(alpha: 0.55),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Row(
            children: [
              const SizedBox(width: 42),
              Expanded(
                child: compact
                    ? Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          columnLabel(columns.first.label),
                          columnLabel(columns.last.label, strong: true),
                        ],
                      )
                    : Row(
                        children: [
                          for (final c in columns)
                            Expanded(
                              child: Center(child: columnLabel(c.label)),
                            ),
                        ],
                      ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          MNote(note),
        ],
      ),
    );
  }
}

class _StackPainter extends CustomPainter {
  const _StackPainter({
    required this.columns,
    required this.palette,
    required this.top,
    required this.grid,
  });

  final List<CompositionColumn> columns;
  final List<Color> palette;
  final double top;
  final Color grid;

  @override
  void paint(Canvas canvas, Size size) {
    if (columns.isEmpty || size.width <= 0 || size.height <= 0) return;

    final gridPaint = Paint()
      ..color = grid
      ..strokeWidth = 1;
    for (var i = 0; i <= 2; i++) {
      final y = size.height - size.height * i / 2;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
    }

    final slot = size.width / columns.length;
    final barWidth = (slot * 0.62).clamp(2.0, 24.0).toDouble();
    final radius = math.min(3.0, barWidth / 3);
    final paint = Paint()..style = PaintingStyle.fill;

    for (var i = 0; i < columns.length; i++) {
      final values = columns[i].values;
      final total = values.fold<double>(0, (a, b) => a + b);
      if (total <= 0) continue;
      final centerX = slot * i + slot / 2;
      final left = centerX - barWidth / 2;
      final barHeight = size.height * (total / top).clamp(0.0, 1.0).toDouble();
      if (barHeight <= 0) continue;
      final rect = Rect.fromLTWH(
        left,
        size.height - barHeight,
        barWidth,
        barHeight,
      );

      canvas.save();
      canvas.clipRRect(
        RRect.fromRectAndRadius(rect, Radius.circular(radius)),
      );
      var y = size.height;
      for (var k = 0; k < values.length; k++) {
        final v = values[k];
        if (v <= 0) continue;
        final h = barHeight * v / total;
        paint.color = palette[k % palette.length];
        canvas.drawRect(Rect.fromLTWH(left, y - h, barWidth, h), paint);
        y -= h;
      }
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant _StackPainter old) =>
      old.columns != columns ||
      old.palette != palette ||
      old.top != top ||
      old.grid != grid;
}

class _DonutPainter extends CustomPainter {
  const _DonutPainter({required this.slices, required this.total});

  final List<_Slice> slices;
  final double total;

  @override
  void paint(Canvas canvas, Size size) {
    if (total <= 0) return;
    const stroke = 14.0;
    final radius = (size.shortestSide - stroke) / 2;
    final rect = Rect.fromCircle(
      center: size.center(Offset.zero),
      radius: radius,
    );
    var start = -math.pi / 2;
    const gap = 0.04;
    for (final s in slices) {
      final sweep = s.value / total * math.pi * 2;
      final paint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..color = s.color;
      canvas.drawArc(
        rect,
        start + gap / 2,
        math.max(sweep - gap, 0.01),
        false,
        paint,
      );
      start += sweep;
    }
  }

  @override
  bool shouldRepaint(covariant _DonutPainter old) =>
      old.slices != slices || old.total != total;
}

/// 体温用「每天最高 / 最低」的区间点图，避免把 36.x 画成贴底的柱子。
class _TempChart extends StatelessWidget {
  const _TempChart({required this.days, required this.entries});

  final List<String> days;
  final List<Entry> entries;

  static const double _plotHeight = 104;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final compact = days.length > 10;
    final byDay = <String, List<double>>{};
    for (final e in entries) {
      if (e.category != 'temp') continue;
      if (!days.contains(e.dayKey)) continue;
      byDay.putIfAbsent(e.dayKey, () => <double>[]).add(e.amount);
    }
    final all = [
      for (final list in byDay.values) ...list,
    ];
    if (all.isEmpty) {
      return MNote(
        tr('近 {n} 天没有体温记录，记一次体温后这里会出现区间点图。', {
          'n': days.length,
        }),
      );
    }
    final minV = all.reduce(math.min);
    final maxV = all.reduce(math.max);
    final lower = math.min((minV - 0.4).floorToDouble(), 36.0);
    final upper = math.max((maxV + 0.8).ceilToDouble(), lower + 1);
    final span = upper - lower;
    double yOf(double v) =>
        ((v - lower) / span).clamp(0.0, 1.0) * _plotHeight;

    Widget axisLabel(double v) => Text(
      v.toStringAsFixed(1),
      maxLines: 1,
      style: YayaText.mono(t, 9.5, color: t.muted),
    );

    final feverY = 37.5 >= lower && 37.5 <= upper ? yOf(37.5) : null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            SizedBox(
              width: 36,
              child: SizedBox(
                height: _plotHeight,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [axisLabel(upper), axisLabel(lower)],
                ),
              ),
            ),
            const SizedBox(width: 6),
            Expanded(
              child: SizedBox(
                height: _plotHeight,
                child: Stack(
                  children: [
                    if (feverY != null) ...[
                      Positioned(
                        left: 0,
                        right: 0,
                        bottom: feverY,
                        child: Container(
                          height: 1,
                          color: t.alert.withValues(alpha: 0.4),
                        ),
                      ),
                      Positioned(
                        right: 0,
                        bottom: feverY + 2,
                        child: Text(
                          '37.5',
                          maxLines: 1,
                          style: YayaText.mono(t, 8.5, color: t.alert),
                        ),
                      ),
                    ],
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        for (var i = 0; i < days.length; i++)
                          Expanded(
                            child: _tempCell(
                              t,
                              byDay[days[i]] ?? const <double>[],
                              yOf,
                              compact,
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Row(
          children: [
            const SizedBox(width: 42),
            Expanded(
              child: compact
                  ? Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          _shortDate(days.first),
                          style: YayaText.mono(t, 9, color: t.muted),
                        ),
                        Text(
                          _shortDate(days.last),
                          style: YayaText.mono(t, 9, color: t.accentStrong),
                        ),
                      ],
                    )
                  : Row(
                      children: [
                        for (final d in days)
                          Expanded(
                            child: Center(
                              child: Text(
                                _shortDate(d),
                                style: YayaText.mono(t, 9, color: t.muted),
                              ),
                            ),
                          ),
                      ],
                    ),
            ),
          ],
        ),
        const SizedBox(height: 9),
        MNote(
          tr(
            '近 {n} 天共 {m} 次测量，最高 {v} °C；竖线是当天的最低到最高。'
            '37.5 °C 以上视为发热。',
            {
              'n': days.length,
              'm': all.length,
              'v': maxV.toStringAsFixed(1),
            },
          ),
        ),
      ],
    );
  }

  Widget _tempCell(
    AppTokens t,
    List<double> values,
    double Function(double) yOf,
    bool compact,
  ) {
    if (values.isEmpty) {
      return SizedBox(
        height: _plotHeight,
        child: Align(
          alignment: Alignment.bottomCenter,
          child: Container(
            width: 3,
            height: 3,
            decoration: BoxDecoration(
              color: t.border,
              shape: BoxShape.circle,
            ),
          ),
        ),
      );
    }
    final lo = values.reduce(math.min);
    final hi = values.reduce(math.max);
    final bottom = yOf(lo);
    final height = math.max(3.0, yOf(hi) - bottom);
    return SizedBox(
      height: _plotHeight,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned(
            left: 0,
            right: 0,
            bottom: bottom,
            child: Center(
              child: Container(
                width: 3,
                height: height,
                decoration: BoxDecoration(
                  color: t.temp.withValues(alpha: 0.55),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: yOf(hi) - 2,
            child: Center(
              child: Container(
                width: 6,
                height: 6,
                decoration: BoxDecoration(color: t.temp, shape: BoxShape.circle),
              ),
            ),
          ),
          if (!compact)
            Positioned(
              left: 0,
              right: 0,
              bottom: math.min(_plotHeight - 12, yOf(hi) + 5),
              child: Center(
                child: Text(
                  hi.toStringAsFixed(1),
                  maxLines: 1,
                  style: YayaText.mono(t, 9, color: t.muted),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// 疫苗 / 出牙 / 测量这类稀疏事件用记录卡，不画按天柱状图。
class _SnapshotSection extends StatelessWidget {
  const _SnapshotSection({required this.metric, required this.entries});

  final String metric;
  final List<Entry> entries;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final items = [
      for (final e in entries)
        if (e.category == metric) e,
    ]..sort((a, b) => b.ts.compareTo(a.ts));
    if (items.isEmpty) {
      return MNote(tr('所选范围内没有这类记录。'));
    }

    if (metric == 'vax') {
      final counts = <String, int>{};
      for (final e in items) {
        counts[e.typeKind] = (counts[e.typeKind] ?? 0) + 1;
      }
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          MStatGrid(
            stats: [
              MStat(value: '${counts['done'] ?? 0}', label: tr('已接种')),
              MStat(value: '${counts['booked'] ?? 0}', label: tr('已预约')),
              MStat(value: '${counts['delayed'] ?? 0}', label: tr('已推迟')),
            ],
          ),
          const SizedBox(height: 9),
          for (final e in items.take(4))
            _line(
              t,
              '${_shortDate(e.dayKey)} · '
              '${e.vaxName.isEmpty ? displayType(e.type) : displayVax(e.vaxName)}',
              e.doseNo == null ? displayType(e.type) : fmtDose(e.doseNo!),
            ),
        ],
      );
    }

    if (metric == 'tooth') {
      final positions = kCategories['tooth']?.attrs?.options ?? const <String>[];
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          MStatGrid(
            stats: [
              MStat(value: '${items.length}', label: tr('出牙记录')),
              MStat(
                value: '${items.expand((e) => e.attrs.keys.where(positions.contains)).toSet().length}',
                label: tr('牙位'),
              ),
            ],
          ),
          const SizedBox(height: 9),
          for (final e in items.take(4))
            _line(
              t,
              '${_shortDate(e.dayKey)} · ${displayType(e.type)}',
              e.attrs.keys
                  .where(positions.contains)
                  .map(displayAttr)
                  .join(tr('、')),
            ),
        ],
      );
    }

    final latest = items.first;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        MStatGrid(
          stats: [
            MStat(
              value: latest.heightCm == null
                  ? '—'
                  : '${trimNumber(latest.heightCm!, decimals: 1)} cm',
              label: displayField('身长'),
            ),
            MStat(
              value: latest.weightKg == null
                  ? '—'
                  : '${trimNumber(latest.weightKg!, decimals: 2)} kg',
              label: displayField('体重'),
            ),
            MStat(
              value: latest.headCm == null
                  ? '—'
                  : '${trimNumber(latest.headCm!, decimals: 1)} cm',
              label: displayField('头围'),
            ),
          ],
        ),
        const SizedBox(height: 9),
        MNote(
          tr('所选范围内共 {n} 次测量，最近一次在 {date}。', {
            'n': items.length,
            'date': _shortDate(latest.dayKey),
          }),
        ),
      ],
    );
  }

  Widget _line(AppTokens t, String left, String right) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        children: [
          Expanded(
            child: Text(
              left,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: YayaText.body(t, 11.5),
            ),
          ),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              right,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.right,
              style: YayaText.mono(t, 10.5, color: t.muted),
            ),
          ),
        ],
      ),
    );
  }
}

class _MetricChip extends StatelessWidget {
  const _MetricChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return InkWell(
      borderRadius: BorderRadius.circular(9),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 8),
        decoration: BoxDecoration(
          // 选中靠底色和字重区分，未选中不再描一圈边。
          color: selected ? t.accentSoft : t.fgSoft,
          borderRadius: BorderRadius.circular(9),
        ),
        child: Text(
          label,
          style: YayaText.body(
            t,
            12,
            color: selected ? t.accentStrong : t.muted,
            weight: selected ? FontWeight.w600 : FontWeight.w400,
          ),
        ),
      ),
    );
  }
}

class _LegendItem extends StatelessWidget {
  const _LegendItem({required this.color, required this.text});

  final Color color;
  final String text;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 11,
          height: 11,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(2),
          ),
        ),
        const SizedBox(width: 4),
        Text(text, style: YayaText.body(t, 10.5, color: t.muted)),
      ],
    );
  }
}

/// 今日日间与夜间记录分布。没有记录时整卡不出现。
class _DayNightCard extends StatelessWidget {
  const _DayNightCard({required this.entries});

  final List<Entry> entries;

  @override
  Widget build(BuildContext context) {
    if (entries.isEmpty) return const SizedBox.shrink();
    final t = context.tokens;
    var dayN = 0;
    var nightN = 0;
    for (final e in entries) {
      final ts = DateTime.fromMillisecondsSinceEpoch(e.ts);
      final minutes = ts.hour * 60 + ts.minute;
      if (minutes >= 6 * 60 && minutes < 18 * 60) {
        dayN += 1;
      } else {
        nightN += 1;
      }
    }
    final total = dayN + nightN;
    final pct = total > 0 ? ((nightN / total) * 100).round() : 0;
    return MCard(
      title: tr('今日日间与夜间'),
      meta: tr('今日'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          MStatGrid(
            stats: [
              MStat(value: '$dayN', label: tr('日间记录')),
              MStat(value: '$nightN', label: tr('夜间记录')),
              MStat(value: '$pct%', label: tr('夜间占比')),
            ],
          ),
          const SizedBox(height: 9),
          Text(
            tr(
              '今日列表共 {total} 条记录，其中 {night} 条落在夜间（18:00 – 次日 06:00）。'
              '夜间占比高通常意味着夜醒频繁。',
              {'total': total, 'night': nightN},
            ),
            style: YayaText.body(t, 11.5, color: t.muted, height: 1.5),
          ),
        ],
      ),
    );
  }
}

String _shortDate(String key) {
  final parts = key.split('-');
  if (parts.length != 3) return key;
  if (kAppLang == AppLang.en) {
    final d = parseDayKey(key);
    if (d != null) return fmtMonthDayCompact(d);
  }
  return '${int.tryParse(parts[1]) ?? parts[1]}/${int.tryParse(parts[2]) ?? parts[2]}';
}

String _weekdayShort(String key) {
  final d = parseDayKey(key);
  if (d == null) return '';
  return fmtWeekday(d);
}

/// 一天内的分钟数 → 两位小时数，如 390 → '06'。
String _hourOf(int minutes) =>
    ((minutes % 1440) ~/ 60).toString().padLeft(2, '0');

/// 一天内的分钟数 → HH:mm，如 390 → '06:30'。
String _clockOf(int minutes) {
  final m = minutes % 1440;
  return '${(m ~/ 60).toString().padLeft(2, '0')}:'
      '${(m % 60).toString().padLeft(2, '0')}';
}
