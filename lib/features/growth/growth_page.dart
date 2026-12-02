import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/growth/growth_reference.dart';
import '../../core/theme/tokens.dart';
import '../../core/theme/yaya_theme.dart';
import '../../core/time/day_window.dart';
import '../../data/development_stages.dart';
import '../../data/models/entry.dart';
import '../../data/models/milestone.dart';
import '../../l10n/formats.dart';
import '../../l10n/names.dart';
import '../../l10n/tr.dart';
import '../../state/app_scope.dart';
import '../../state/app_state.dart';
import '../../widgets/m_card.dart';
import '../../widgets/m_note.dart';
import '../../widgets/m_stat_grid.dart';
import '../../widgets/m_toast.dart';
import '../../widgets/tooth_chart.dart';
import '../record/record_sheet.dart';

class GrowthPage extends StatefulWidget {
  const GrowthPage({super.key});

  @override
  State<GrowthPage> createState() => _GrowthPageState();
}

class _GrowthPageState extends State<GrowthPage> {
  String _metric = 'height';

  /// 早产儿默认按矫正月龄看曲线，也可以切回实际月龄。
  bool _corrected = true;

  static const _keys = ['height', 'weight', 'head'];

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final t = context.tokens;
    final sex = (state.baby?.gender ?? '').contains('男') ? 'male' : 'female';
    final def = _GrowthMetric.of(_metric, state.isImperial);
    final birth = state.baby?.birth ?? '';
    final dueDate = state.baby?.dueDate ?? '';
    final birthDate = DateTime.tryParse(birth);
    final due = DateTime.tryParse(dueDate);
    final preterm =
        birthDate != null && due != null && due.isAfter(birthDate);
    final useCorrected = preterm && _corrected;
    // 没填出生日期时无法换算月龄，曲线与百分位一律不给，只提示先补生日。
    final hasBirth = birth.isNotEmpty;
    final series = <_GrowthPoint>[];
    for (final e in state.measureEntries) {
      final value = def.rawValue(e);
      if (value == null || value <= 0) continue;
      final ts = DateTime.fromMillisecondsSinceEpoch(e.ts);
      final ageDays = useCorrected
          ? correctedAgeDays(
              birth: birthDate,
              dueDate: dueDate,
              at: ts,
            )
          : ageDaysOf(birth, now: ts).toDouble();
      series.add(_GrowthPoint(ageDays: ageDays, value: value, entry: e));
    }
    final latest = series.isEmpty ? null : series.last;
    final latestPercentile = (!hasBirth || latest == null)
        ? null
        : estimateGrowthPercentile(
            _metric,
            sex,
            latest.ageDays,
            latest.value,
          );
    final maxAge = series.isEmpty ? 0.0 : series.last.ageDays;
    final endMonths = math
        .min(60, math.max(6, ((maxAge / kAvgMonthDays + 3) / 3).ceil() * 3))
        .toInt();

    final latestHeight = _latestRaw(state.measureEntries, 'height');
    final latestWeight = _latestRaw(state.measureEntries, 'weight');
    final latestHead = _latestRaw(state.measureEntries, 'head');
    final lastMeasure = state.latestMeasure;

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(13, 13, 13, 56),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              for (final key in _keys) ...[
                _GrowthChip(
                  label: _GrowthMetric.of(key, state.isImperial).label,
                  selected: _metric == key,
                  onTap: () => setState(() => _metric = key),
                ),
                const SizedBox(width: 6),
              ],
            ],
          ),
          if (preterm) ...[
            const SizedBox(height: 7),
            Row(
              children: [
                Text(
                  tr('月龄口径'),
                  style: YayaText.body(t, 11, color: t.muted),
                ),
                const SizedBox(width: 8),
                _GrowthChip(
                  label: tr('矫正月龄'),
                  selected: _corrected,
                  onTap: () => setState(() => _corrected = true),
                ),
                const SizedBox(width: 6),
                _GrowthChip(
                  label: tr('实际月龄'),
                  selected: !_corrected,
                  onTap: () => setState(() => _corrected = false),
                ),
              ],
            ),
          ],
          Gap.v9,
          MCard(
            title: tr('成长曲线'),
            meta: hasBirth
                ? tr('{range} · {sex}{corrected}', {
                    'range': fmtMonthRange(0, endMonths),
                    'sex': tr(state.baby?.gender ?? ''),
                    'corrected': useCorrected ? tr(' · 矫正月龄') : '',
                  })
                : tr('先补出生日期'),
            child: hasBirth
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      SizedBox(
                        height: 190,
                        child: series.isEmpty
                            ? Center(
                                child: Text(
                                  tr('还没有{v}记录。', {'v': displayField(def.label)}),
                                  style:
                                      YayaText.body(t, 12, color: t.muted),
                                ),
                              )
                            : CustomPaint(
                                painter: _GrowthPainter(
                                  refs: _refsFor(
                                    _metric,
                                    sex,
                                    endMonths,
                                    def,
                                  ),
                                  points: [
                                    for (final p in series)
                                      _PlotPoint(
                                        day: p.ageDays,
                                        value: def.display(p.value),
                                      ),
                                  ],
                                  endMonths: endMonths.toDouble(),
                                  bandColor:
                                      t.measure.withValues(alpha: 0.16),
                                  refColor:
                                      t.measure.withValues(alpha: 0.55),
                                  midColor: t.measure,
                                  lineColor: t.accent,
                                  dotColor: t.accent,
                                  gridColor: t.border,
                                  textColor: t.muted,
                                  unit: def.unit,
                                ),
                              ),
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 14,
                        runSpacing: 5,
                        children: [
                          _ChartLegend(color: t.measure, text: 'WHO P50'),
                          _ChartLegend(
                            color: t.measure.withValues(alpha: 0.55),
                            text: 'P3 / P97',
                          ),
                          _ChartLegend(
                            color: t.measure.withValues(alpha: 0.30),
                            text: 'P15 / P85',
                          ),
                          _ChartLegend(
                            color: t.accent,
                            text: tr('宝宝的测量'),
                            dot: true,
                          ),
                        ],
                      ),
                      const SizedBox(height: 9),
                      Text(
                        _percentileText(
                          def,
                          latest,
                          latestPercentile,
                          corrected: useCorrected,
                        ),
                        style: YayaText.body(t, 12, height: 1.55),
                      ),
                      const SizedBox(height: 7),
                      MNote(
                        tr(
                          '阴影带为 WHO 0–5 岁{sex} P3–P97 的近似值，'
                          '内层细线为 P15 / P85；线条是宝宝的每一条真实测量。'
                          '百分位由 LMS 近似估算，只作趋势参考，不构成医学结论。',
                          {'sex': sex == 'male' ? tr('男童') : tr('女童')},
                        ),
                        hintId: 'growth.curve',
                      ),
                    ],
                  )
                : Text(
                    tr(
                      '还没填出生日期，填好后才能按月龄对照 WHO 参考曲线与百分位。'
                      '可以在「我的 → 宝宝档案」里补上。',
                    ),
                    style: YayaText.body(t, 12, color: t.muted, height: 1.55),
                  ),
          ),
          Gap.v9,
          MCard(
            title: tr('最新测量'),
            meta: lastMeasure == null
                ? tr('暂无')
                : fmtMonthDay(lastMeasure.dateTime),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                MStatGrid(
                  stats: [
                    MStat(
                      value: latestHeight == null
                          ? '—'
                          : trimNumber(
                              state.isImperial
                                  ? latestHeight / 2.54
                                  : latestHeight,
                            ),
                      label: state.isImperial ? tr('身长 in') : tr('身长 cm'),
                    ),
                    MStat(
                      value: latestWeight == null
                          ? '—'
                          : trimNumber(
                              state.isImperial
                                  ? latestWeight * 2.2046226218
                                  : latestWeight,
                              decimals: 2,
                            ),
                      label: state.isImperial ? tr('体重 lb') : tr('体重 kg'),
                    ),
                    MStat(
                      value: latestHead == null
                          ? '—'
                          : trimNumber(
                              state.isImperial
                                  ? latestHead / 2.54
                                  : latestHead,
                            ),
                      label: state.isImperial ? tr('头围 in') : tr('头围 cm'),
                    ),
                    MStat(
                      value: latestPercentile == null
                          ? '—'
                          : 'P$latestPercentile',
                      label: tr('{v}百分位', {'v': displayField(def.label)}),
                    ),
                  ],
                ),
                const SizedBox(height: 9),
                Text(
                  hasBirth
                      ? tr(
                          '测量记录与时间线共用一张表：一次记录可只填一项，也可三项一起填。'
                          '百分位按当前选择的「{v}」计算。',
                          {'v': displayField(def.label)},
                        )
                      : tr(
                          '测量记录与时间线共用一张表。补上出生日期后才能换算月龄、'
                          '给出百分位。',
                        ),
                  style: YayaText.body(t, 11.5, color: t.muted, height: 1.5),
                ),
              ],
            ),
          ),
          Gap.v9,
          _milestoneCard(context, state, t),
          Gap.v9,
          _toothCard(context, state, t),
          Gap.v9,
          MCard(
            title: tr('成长小结'),
            meta: tr('后续阶段'),
            child: PhaseNote(
              phase: tr('后续'),
              text: tr(
                '按周汇总身长/体重/头围变化与新增里程碑，生成可在本机回看的小结卡片；'
                '本轮先完成成长曲线、百分位与测量读写。',
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// 里程碑：上方是内置的发育参考项，点一下就记下达成日期；
  /// 下方是已经记过的条目，可以改日期或取消。
  Widget _milestoneCard(BuildContext context, AppState state, AppTokens t) {
    final done = state.milestones;
    final doneNames = {for (final m in done) m.name};
    final pending = [
      for (final s in kDevelopmentStages)
        if (!_recorded(s, doneNames)) s,
    ];
    final next = _monthBuckets(pending, state);

    return MCard(
      title: tr('里程碑'),
      meta: trn(done.length, '已达成 1 项', '已达成 {n} 项'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (done.isEmpty)
            Text(
              tr(
                '还没有记录。下面这些是可以照着记的能力，点一下就记下达成时间；'
                '也可以自己加一条。',
              ),
              style: YayaText.body(t, 11.5, color: t.muted, height: 1.5),
            )
          else
            for (var i = 0; i < done.length; i++)
              InkWell(
                onTap: () => _openMilestoneActions(context, state, done[i]),
                child: _MilestoneRow(milestone: done[i], first: i == 0),
              ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: Text(
                  tr('可以照着记'),
                  style: YayaText.body(
                    t,
                    12,
                    color: t.fg,
                    weight: FontWeight.w600,
                  ),
                ),
              ),
              TextButton.icon(
                onPressed: () => _addMilestone(context, state),
                icon: const Icon(Icons.add, size: 15),
                label: Text(tr('加一条')),
              ),
            ],
          ),
          if (next.isEmpty)
            Text(
              tr('内置的参考项都记过了，有新本领就用「加一条」补上。'),
              style: YayaText.body(t, 11.5, color: t.muted, height: 1.5),
            )
          else
            for (final bucket in next) ...[
              Padding(
                padding: const EdgeInsets.only(top: 8, bottom: 6),
                child: Text(
                  bucket.$1,
                  style: YayaText.body(t, 11, color: t.muted),
                ),
              ),
              Wrap(
                spacing: 7,
                runSpacing: 7,
                children: [
                  for (final stage in bucket.$2)
                    _StageChip(
                      stage: stage,
                      onTap: () => _markStage(context, state, stage),
                    ),
                ],
              ),
            ],
          const SizedBox(height: 9),
          MNote(
            tr(
              '月龄区间只是大多数宝宝出现该能力的大致时间，早晚都属正常范围，'
              '落后或提前都不用着急；有担心就问儿保医生。',
            ),
            hintId: 'growth.milestone',
          ),
        ],
      ),
    );
  }

  /// 出牙：点牙位图记录，已记录的牙位高亮；牙位名只作辅助信息。
  /// 没有逐颗记录时仍然回落到里程碑里的「第一颗乳牙」。
  Widget _toothCard(BuildContext context, AppState state, AppTokens t) {
    final teeth = [...state.toothEntries]
      ..sort((a, b) => a.ts.compareTo(b.ts));
    final recorded = <String, String>{};
    final entryOf = <String, Entry>{};
    for (final e in teeth) {
      for (final key in e.attrs.keys) {
        if (toothPositionOf(key) == null) continue;
        recorded.putIfAbsent(key, () => _monthDay(e.dayKey));
        entryOf.putIfAbsent(key, () => e);
      }
    }
    final latest = teeth.isEmpty ? null : teeth.last;
    final milestones = [
      for (final m in state.milestones)
        if (developmentStageOf(m.name)?.group == '出牙') m,
    ];
    final firstMilestone = milestones.isEmpty ? null : milestones.first;
    final meta = recorded.isNotEmpty
        ? trn(
            recorded.length,
            '已出 1 颗 · 最近 {date}',
            '已出 {n} 颗 · 最近 {date}',
            {'date': _monthDay(latest!.dayKey)},
          )
        : (firstMilestone == null
              ? tr('还没记录')
              : tr('第一颗 {date}', {
                  'date': _monthDay(firstMilestone.date),
                }));
    return MCard(
      title: tr('出牙'),
      meta: meta,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ToothChart(
            tag: 'growth',
            recorded: recorded,
            onTap: (name) => _addTooth(context, entryOf[name], name),
            onLongPress: (name) {
              final pos = toothPositionOf(name);
              if (pos != null) showToast(context, pos.detail);
            },
            onHelp: () => showToast(
              context,
              tr('{orient}；长按单颗牙可看萌出月龄。', {
                'orient': tr(kToothChartOrientation),
              }),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            recorded.isEmpty
                ? tr('点图上对应的那颗牙就能记下出牙日期；同一颗牙只记第一次。')
                : tr('点已亮的牙可以改日期或取消，换一颗牙继续记。'),
            style: YayaText.body(t, 11.5, color: t.muted, height: 1.5),
          ),
          if (teeth.isNotEmpty) ...[
            const SizedBox(height: 4),
            for (final e in teeth.reversed.take(4))
              InkWell(
                borderRadius: BorderRadius.circular(8),
                onTap: () => _addTooth(context, e),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 2,
                    vertical: 7,
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          _toothLabel(e),
                          style: YayaText.body(t, 12),
                        ),
                      ),
                      Text(
                        _monthDay(e.dayKey),
                        style: YayaText.mono(t, 11, color: t.muted),
                      ),
                    ],
                  ),
                ),
              ),
          ] else if (firstMilestone != null)
            Align(
              alignment: Alignment.centerLeft,
              child: OutlinedButton.icon(
                onPressed: () => _undoMilestone(context, state, firstMilestone),
                icon: const Icon(Icons.undo, size: 16),
                label: Text(tr('取消第一颗牙记录')),
              ),
            ),
          const SizedBox(height: 10),
          Text(
            tr('乳牙萌出的一般顺序（只作参考，点上面的牙位记录具体牙齿）'),
            style: YayaText.body(t, 11.5, color: t.muted, height: 1.5),
          ),
          const SizedBox(height: 7),
          for (var i = 0; i < kToothStages.length; i++)
            Container(
              padding: EdgeInsets.only(top: i == 0 ? 0 : 6, bottom: 6),
              decoration: BoxDecoration(
                border: i == 0
                    ? null
                    : Border(top: BorderSide(color: t.border)),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: 74,
                    child: Text(
                      kToothStages[i].displayName,
                      style: YayaText.body(t, 12),
                    ),
                  ),
                  SizedBox(
                    width: 74,
                    child: Text(
                      kToothStages[i].range,
                      style: YayaText.mono(t, 11, color: t.muted),
                    ),
                  ),
                  Expanded(
                    child: Text(
                      kToothStages[i].displayNote,
                      style: YayaText.body(t, 11, color: t.muted),
                    ),
                  ),
                ],
              ),
            ),
          const SizedBox(height: 8),
          MNote(
            tr(
              '出牙时间个体差异很大，4 个月前或 12 个月后出第一颗牙都可能是正常的；'
              '如果一岁半还没有出牙，建议带去看儿保医生。',
            ),
            hintId: 'growth.tooth',
          ),
        ],
      ),
    );
  }

  // ---- 里程碑相关的读写 ----

  bool _recorded(DevelopmentStage stage, Set<String> doneNames) {
    for (final name in doneNames) {
      if (developmentStageOf(name) == stage) return true;
    }
    return false;
  }

  String _stageTitle(String name) {
    final stage = developmentStageOf(name);
    if (stage != null && stage.name == name) return stage.displayName;
    return tr(name);
  }

  /// 把未达成的参考项按「宝宝现在几个月」分成三组：正当时、还可以等、已久等。
  List<(String, List<DevelopmentStage>)> _monthBuckets(
    List<DevelopmentStage> pending,
    AppState state,
  ) {
    final months = state.ageDays / kAvgMonthDays;
    final now = <DevelopmentStage>[];
    final soon = <DevelopmentStage>[];
    final later = <DevelopmentStage>[];
    for (final s in pending) {
      if (months > s.toMonth) {
        now.add(s);
      } else if (months >= s.fromMonth - 1) {
        soon.add(s);
      } else {
        later.add(s);
      }
    }
    return [
      if (now.isNotEmpty) (tr('这个阶段可以留意'), now),
      if (soon.isNotEmpty) (tr('快到了'), soon),
      if (later.isNotEmpty) (tr('还早，先放这里'), later),
    ];
  }

  Future<void> _markStage(
    BuildContext context,
    AppState state,
    DevelopmentStage stage, {
    String? name,
  }) async {
    final today = parentingDayKey(state.now);
    final label = name ?? stage.displayName;
    try {
      await state.saveMilestone(name: name ?? stage.name, date: today);
      if (!context.mounted) return;
      showToast(context, tr('已记下：{label}', {'label': label}));
    } catch (_) {
      if (context.mounted) {
        showToast(context, tr('没有记上，请再试一次'), error: true);
      }
    }
  }

  /// 记错、记早都可以改：点已达成的一行，选改日期或取消达成。
  Future<void> _openMilestoneActions(
    BuildContext context,
    AppState state,
    Milestone milestone,
  ) async {
    final action = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(_stageTitle(milestone.name)),
        content: Text(
          milestone.date.isEmpty
              ? tr('还没有日期')
              : tr('记于 {date}', {'date': _monthDay(milestone.date)}),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, 'delete'),
            child: Text(tr('取消达成')),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, 'date'),
            child: Text(tr('改日期')),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(tr('关闭')),
          ),
        ],
      ),
    );
    if (!context.mounted) return;
    if (action == 'delete') {
      await _undoMilestone(context, state, milestone);
    } else if (action == 'date') {
      await _editMilestoneDate(context, state, milestone);
    }
  }

  /// 记错了可以改日期：出牙时间常常是回想起来才补的。
  Future<void> _editMilestoneDate(
    BuildContext context,
    AppState state,
    Milestone milestone,
  ) async {
    final initial = parseDayKey(milestone.date) ?? state.now;
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2000),
      lastDate: state.now,
      helpText: tr('选择达成日期'),
    );
    if (picked == null || !context.mounted) return;
    try {
      await state.saveMilestone(
        id: milestone.id,
        name: milestone.name,
        date: calendarKey(picked),
        note: milestone.note,
      );
      if (context.mounted) {
        showToast(context, tr('已改为 {date}', {'date': fmtMonthDay(picked)}));
      }
    } catch (_) {
      if (context.mounted) {
        showToast(context, tr('没有改成，请再试一次'), error: true);
      }
    }
  }

  Future<void> _undoMilestone(
    BuildContext context,
    AppState state,
    Milestone milestone,
  ) async {
    try {
      await state.deleteMilestone(milestone.id);
      if (!context.mounted) return;
      showToast(context, tr('已取消：{name}', {'name': _stageTitle(milestone.name)}));
    } catch (_) {
      if (context.mounted) {
        showToast(context, tr('取消失败，记录还在'), error: true);
      }
    }
  }

  Future<void> _addMilestone(BuildContext context, AppState state) async {
    final controller = TextEditingController();
    final name = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(tr('加一条里程碑')),
        content: TextField(
          controller: controller,
          autofocus: true,
          textInputAction: TextInputAction.done,
          decoration: InputDecoration(
            labelText: tr('记下什么'),
            hintText: tr('例如：会挥手再见'),
          ),
          onSubmitted: (value) => Navigator.pop(ctx, value.trim()),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(tr('取消')),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, controller.text.trim()),
            child: Text(tr('记下')),
          ),
        ],
      ),
    );
    controller.dispose();
    if (name == null || name.isEmpty || !context.mounted) return;
    await _markStage(
      context,
      state,
      const DevelopmentStage('', '自定义', 0, 0),
      name: name,
    );
  }

  Future<void> _addTooth(
    BuildContext context, [
    Entry? entry,
    String? tooth,
  ]) async {
    final saved = await openRecordSheet(
      context,
      category: 'tooth',
      entry: entry,
      initialAttrs: tooth == null ? null : [tooth],
    );
    if (saved == true && context.mounted) {
      showToast(context, tr('已保存记录'));
    }
  }

  String _toothLabel(Entry e) {
    final names = [
      for (final key in e.attrs.keys)
        if (toothPositionOf(key) != null) key,
    ];
    if (names.isEmpty) {
      return e.attrs.isEmpty ? tr('一颗乳牙') : displayAttr(e.attrs.keys.first);
    }
    return names.length == 1
        ? displayAttr(names.first)
        : tr('{name} 等 {n} 颗', {
            'name': displayAttr(names.first),
            'n': names.length,
          });
  }

  String _monthDay(String dayKey) {
    final d = parseDayKey(dayKey);
    return d == null ? dayKey : fmtMonthDay(d);
  }

  static double? _latestRaw(List<Entry> entries, String field) {
    for (var i = entries.length - 1; i >= 0; i--) {
      final e = entries[i];
      final v = switch (field) {
        'height' => e.heightCm,
        'weight' => e.weightKg,
        'head' => e.headCm,
        _ => null,
      };
      if (v != null) return v;
    }
    return null;
  }

  static List<_PlotPoint> _refsFor(
    String metric,
    String sex,
    int endMonths,
    _GrowthMetric def,
  ) {
    final out = <_PlotPoint>[];
    for (var i = 0; i <= 12; i++) {
      final month = endMonths * i / 12;
      final days = month * kAvgMonthDays;
      final ref = growthRefAt(metric, sex, days);
      if (ref == null) continue;
      out.add(_PlotPoint(
        day: days,
        value: def.display(ref.p3),
        p15: def.display(ref.p15),
        p50: def.display(ref.p50),
        p85: def.display(ref.p85),
        p97: def.display(ref.p97),
      ));
    }
    return out;
  }

  String _percentileText(
    _GrowthMetric def,
    _GrowthPoint? latest,
    int? percentile, {
    bool corrected = false,
  }) {
    if (latest == null) {
      return tr('还没有{v}记录，记一次就能看到百分位。', {'v': displayField(def.label)});
    }
    final date = DateTime.fromMillisecondsSinceEpoch(latest.entry.ts);
    final value = trimNumber(def.display(latest.value));
    final age = (latest.ageDays / kAvgMonthDays).toStringAsFixed(1);
    final ageText = corrected
        ? tr('{n} 月龄（矫正）', {'n': age})
        : tr('{n} 月龄', {'n': age});
    if (percentile == null) {
      return tr(
        '最新一次{v}为 {value} {unit}（{date}，{age}），暂时估算不出百分位。',
        {
          'v': displayField(def.label),
          'value': value,
          'unit': def.unit,
          'date': fmtMonthDay(date),
          'age': ageText,
        },
      );
    }
    return tr(
      '最新一次{v}为 {value} {unit}（{date}，{age}），约在 WHO 参考的第 {p} 百分位。',
      {
        'v': displayField(def.label),
        'value': value,
        'unit': def.unit,
        'date': fmtMonthDay(date),
        'age': ageText,
        'p': percentile,
      },
    );
  }
}

/// 参考项小方块：名称 + 月龄区间。
class _StageChip extends StatelessWidget {
  const _StageChip({required this.stage, required this.onTap});

  final DevelopmentStage stage;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Semantics(
      button: true,
      label: tr('{name}，{range}', {
        'name': stage.displayName,
        'range': stage.range,
      }),
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
          decoration: BoxDecoration(
            color: t.bg,
            border: Border.all(color: t.border),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(stage.displayName, style: YayaText.body(t, 12)),
              const SizedBox(height: 2),
              Text(stage.range, style: YayaText.mono(t, 10, color: t.muted)),
            ],
          ),
        ),
      ),
    );
  }
}

class _GrowthPoint {
  const _GrowthPoint({
    required this.ageDays,
    required this.value,
    required this.entry,
  });

  final double ageDays;
  final double value;
  final Entry entry;
}

class _GrowthMetric {
  const _GrowthMetric({
    required this.label,
    required this.unit,
    required this.raw,
  });

  final String label;
  final String unit;
  final double? Function(Entry) raw;

  static _GrowthMetric of(String key, bool imperial) {
    switch (key) {
      case 'weight':
        return _GrowthMetric(
          label: tr('体重'),
          unit: imperial ? 'lb' : 'kg',
          raw: (e) => e.weightKg,
        );
      case 'head':
        return _GrowthMetric(
          label: tr('头围'),
          unit: imperial ? 'in' : 'cm',
          raw: (e) => e.headCm,
        );
      case 'height':
      default:
        return _GrowthMetric(
          label: tr('身长'),
          unit: imperial ? 'in' : 'cm',
          raw: (e) => e.heightCm,
        );
    }
  }

  double? rawValue(Entry e) => raw(e);

  double display(double metricValue) {
    if (unit == 'in') return metricValue / 2.54;
    if (unit == 'lb') return metricValue * 2.2046226218;
    return metricValue;
  }
}

class _PlotPoint {
  const _PlotPoint({
    required this.day,
    required this.value,
    this.p15 = 0,
    this.p50 = 0,
    this.p85 = 0,
    this.p97 = 0,
  });

  final double day;
  final double value;
  final double p15;
  final double p50;
  final double p85;
  final double p97;
}

class _GrowthPainter extends CustomPainter {
  _GrowthPainter({
    required this.refs,
    required this.points,
    required this.endMonths,
    required this.bandColor,
    required this.refColor,
    required this.midColor,
    required this.lineColor,
    required this.dotColor,
    required this.gridColor,
    required this.textColor,
    required this.unit,
  });

  final List<_PlotPoint> refs;
  final List<_PlotPoint> points;
  final double endMonths;
  final Color bandColor;
  final Color refColor;
  final Color midColor;
  final Color lineColor;
  final Color dotColor;
  final Color gridColor;
  final Color textColor;
  final String unit;

  @override
  void paint(Canvas canvas, Size size) {
    const left = 34.0;
    const right = 10.0;
    const top = 12.0;
    const bottom = 22.0;
    final w = size.width - left - right;
    final h = size.height - top - bottom;
    if (w <= 0 || h <= 0) return;

    final all = <double>[
      for (final r in refs) ...[r.value, r.p15, r.p50, r.p85, r.p97],
      for (final p in points) p.value,
    ];
    var minV = all.fold<double>(double.infinity, math.min);
    var maxV = all.fold<double>(double.negativeInfinity, math.max);
    if (!minV.isFinite || !maxV.isFinite) {
      minV = 0;
      maxV = 1;
    }
    final pad = (maxV - minV) * 0.08 + 0.5;
    minV = math.max(0, minV - pad);
    maxV = maxV + pad;

    double xOf(double day) =>
        left +
        (day / (endMonths * kAvgMonthDays)).clamp(0.0, 1.0).toDouble() * w;
    double yOf(double v) => top + (1 - (v - minV) / (maxV - minV)) * h;

    final grid = Paint()
      ..color = gridColor
      ..strokeWidth = 1;
    canvas.drawLine(Offset(left, top + h), Offset(left + w, top + h), grid);

    if (refs.length > 1) {
      final band = Path();
      band.moveTo(xOf(refs.first.day), yOf(refs.first.value));
      for (var i = 1; i < refs.length; i++) {
        band.lineTo(xOf(refs[i].day), yOf(refs[i].value));
      }
      for (var i = refs.length - 1; i >= 0; i--) {
        band.lineTo(xOf(refs[i].day), yOf(refs[i].p97));
      }
      band.close();
      canvas.drawPath(band, Paint()..color = bandColor);

      final refPaint = Paint()
        ..color = refColor
        ..strokeWidth = 1.1
        ..style = PaintingStyle.stroke;
      final p50Paint = Paint()
        ..color = midColor
        ..strokeWidth = 1.4
        ..style = PaintingStyle.stroke;
      final low = Path()
        ..moveTo(xOf(refs.first.day), yOf(refs.first.value));
      final high = Path()
        ..moveTo(xOf(refs.first.day), yOf(refs.first.p97));
      final mid = Path()
        ..moveTo(xOf(refs.first.day), yOf(refs.first.p50));
      for (var i = 1; i < refs.length; i++) {
        low.lineTo(xOf(refs[i].day), yOf(refs[i].value));
        high.lineTo(xOf(refs[i].day), yOf(refs[i].p97));
        mid.lineTo(xOf(refs[i].day), yOf(refs[i].p50));
      }
      canvas.drawPath(low, refPaint);
      canvas.drawPath(high, refPaint);
      canvas.drawPath(mid, p50Paint);

      // P15 / P85：更细的内层参考线，帮助判断「是否在常见范围内」。
      final innerPaint = Paint()
        ..color = refColor.withValues(alpha: 0.28)
        ..strokeWidth = 0.9
        ..style = PaintingStyle.stroke;
      final lowInner = Path()
        ..moveTo(xOf(refs.first.day), yOf(refs.first.p15));
      final highInner = Path()
        ..moveTo(xOf(refs.first.day), yOf(refs.first.p85));
      for (var i = 1; i < refs.length; i++) {
        lowInner.lineTo(xOf(refs[i].day), yOf(refs[i].p15));
        highInner.lineTo(xOf(refs[i].day), yOf(refs[i].p85));
      }
      canvas.drawPath(lowInner, innerPaint);
      canvas.drawPath(highInner, innerPaint);
    }

    if (points.isNotEmpty) {
      final line = Paint()
        ..color = lineColor
        ..strokeWidth = 1.6
        ..style = PaintingStyle.stroke;
      final path = Path()
        ..moveTo(xOf(points.first.day), yOf(points.first.value));
      for (var i = 1; i < points.length; i++) {
        path.lineTo(xOf(points[i].day), yOf(points[i].value));
      }
      canvas.drawPath(path, line);
      final dot = Paint()..color = dotColor;
      for (final p in points) {
        canvas.drawCircle(Offset(xOf(p.day), yOf(p.value)), 2.6, dot);
      }
      final last = points.last;
      canvas.drawCircle(
        Offset(xOf(last.day), yOf(last.value)),
        4.2,
        Paint()
          ..color = dotColor
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.6,
      );
    }

    void label(String text, Offset at, {bool alignRight = false}) {
      final tp = TextPainter(
        text: TextSpan(
          text: text,
          style: TextStyle(
            fontSize: 9,
            color: textColor,
            fontFamily: 'monospace',
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(
        canvas,
        Offset(alignRight ? at.dx - tp.width : at.dx, at.dy),
      );
    }

    label(trimNumber(maxV, decimals: 0), const Offset(2, top), alignRight: true);
    label(
      trimNumber(minV, decimals: 0),
      Offset(2, top + h - 9),
      alignRight: true,
    );
    label('0', Offset(left - 3, top + h + 5));
    label(
      tr('{n} 月', {'n': endMonths.round()}),
      Offset(left + w, top + h + 5),
      alignRight: true,
    );
    label(unit, Offset(left + w / 2, top + h + 5));
  }

  @override
  bool shouldRepaint(covariant _GrowthPainter old) => true;
}

class _ChartLegend extends StatelessWidget {
  const _ChartLegend({
    required this.color,
    required this.text,
    this.dot = false,
  });

  final Color color;
  final String text;
  final bool dot;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: dot ? 6 : 14,
          height: dot ? 6 : 3,
          decoration: BoxDecoration(
            color: color,
            shape: dot ? BoxShape.circle : BoxShape.rectangle,
            borderRadius: dot ? null : BorderRadius.circular(2),
          ),
        ),
        const SizedBox(width: 5),
        Text(text, style: YayaText.body(t, 10.5, color: t.muted)),
      ],
    );
  }
}

class _GrowthChip extends StatelessWidget {
  const _GrowthChip({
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
      borderRadius: BorderRadius.circular(8),
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minHeight: 34),
        padding: const EdgeInsets.symmetric(horizontal: 13),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected ? t.accentSoft : t.surface,
          border: Border.all(color: selected ? t.accent : t.border),
          borderRadius: BorderRadius.circular(8),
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

class _MilestoneRow extends StatelessWidget {
  const _MilestoneRow({required this.milestone, required this.first});

  final Milestone milestone;
  final bool first;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final stage = developmentStageOf(milestone.name);
    final title = stage != null && stage.name == milestone.name
        ? stage.displayName
        : tr(milestone.name);
    return Container(
      padding: EdgeInsets.only(top: first ? 0 : 8, bottom: 8),
      decoration: BoxDecoration(
        border: first ? null : Border(top: BorderSide(color: t.border)),
      ),
      child: Row(
        children: [
          Icon(
            milestone.done
                ? Icons.check_circle
                : Icons.radio_button_unchecked,
            size: 16,
            color: milestone.done ? t.accent : t.border,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              title,
              style: YayaText.body(
                t,
                12.5,
                color: milestone.done ? t.fg : t.muted,
              ),
            ),
          ),
          Text(
            milestone.done ? _dateOf(milestone.date) : tr('待记录'),
            style: YayaText.mono(t, 11, color: t.muted),
          ),
        ],
      ),
    );
  }

  String _dateOf(String raw) {
    final d = parseDayKey(raw);
    return d == null ? raw : fmtMonthDay(d);
  }
}
