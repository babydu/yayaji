import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/format/entry_text.dart';
import '../../core/share/day_share_options.dart';
import '../../core/share/day_share_stats.dart';
import '../../core/stats/day_stats.dart';
import '../../core/stats/day_summary.dart';
import '../../core/theme/tokens.dart';
import '../../core/theme/yaya_theme.dart';
import '../../core/time/day_window.dart';
import '../../data/models/baby.dart';
import '../../data/models/entry.dart';
import '../../l10n/app_lang.dart';
import '../../l10n/formats.dart';
import '../../l10n/names.dart';
import '../../l10n/tr.dart';
import '../../widgets/baby_avatar.dart';

/// 分享卡固定用暖砂色：截图会离开应用，浅底更耐看也更省墨。
const AppTokens _shareTokens = AppTokens.sand;
const double kShareCardWidth = 720;

/// 底部品牌位的稳定 key，测试据此确认 logo 占位没有被裁掉。
const Key kShareLogoSlotKey = Key('share-logo-slot');

/// 一天的可分享长图：按 [options] 纵向展开。
///
/// 明细不设条数上限，内容多时图片自然变长；只负责排版，
/// 截图与分享由 `day_share_service.dart` 处理。
class DayShareCard extends StatelessWidget {
  const DayShareCard({
    super.key,
    required this.baby,
    required this.dayKey,
    required this.entries,
    this.isToday = false,
    this.imperial = false,
    this.customLabels = const {},
    this.options,
    this.width = kShareCardWidth,
  });

  final Baby? baby;
  final String dayKey;
  final List<Entry> entries;
  final bool isToday;
  final bool imperial;
  final Map<String, String> customLabels;
  final DayShareOptions? options;
  final double width;

  @override
  Widget build(BuildContext context) {
    // 固定字号缩放，避免用户把系统字体调大后长图排版被撑坏。
    return MediaQuery.withNoTextScaling(
      child: Theme(
        data: buildYayaTheme(_shareTokens),
        child: Builder(builder: _buildBody),
      ),
    );
  }

  Widget _buildBody(BuildContext context) {
    final t = context.tokens;
    final opts = options ?? DayShareOptions.defaultsFor(entries);
    final sorted = [...entries]
      ..sort((a, b) {
        final byTs = a.ts.compareTo(b.ts);
        return byTs != 0 ? byTs : a.createdAt.compareTo(b.createdAt);
      });
    final stats = DayStats.of(sorted);
    final rows = daySummaryRows(
      sorted,
      imperial: imperial,
      customLabels: customLabels,
    );
    final summaryRows = opts.showsCategories
        ? rows.where((r) => opts.categories.contains(r.key)).toList()
        : rows;
    final categoryStats = opts.showsCategories
        ? shareCategoryStats(
            entries: sorted,
            categories: opts.categories,
            imperial: imperial,
            customLabels: customLabels,
          )
        : const <ShareCategoryStat>[];
    final sleepSelected =
        opts.showsGraph && categoryStats.any((s) => s.key == 'sleep');
    final date = parseDayKey(dayKey);
    final dateText = date == null
        ? dayKey
        : '${fmtFullDate(date)} · ${fmtWeekday(date)}';
    final name = (baby?.name ?? '').trim().isEmpty
        ? tr('宝宝')
        : baby!.name.trim();

    return Container(
      width: width,
      color: t.bg,
      padding: const EdgeInsets.fromLTRB(36, 34, 36, 30),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _header(t, name, dateText),
          if (opts.has(ShareBlock.overview)) ...[
            const SizedBox(height: 22),
            _overviewCard(t, stats),
          ],
          if (categoryStats.isNotEmpty || sleepSelected) ...[
            const SizedBox(height: 14),
            _categoryCard(
              t,
              categoryStats,
              sleepSelected,
              sorted,
              opts.showsGraph,
            ),
          ],
          if (opts.has(ShareBlock.summary) && summaryRows.isNotEmpty) ...[
            const SizedBox(height: 14),
            _summaryCard(t, summaryRows),
          ],
          if (opts.has(ShareBlock.details)) ...[
            const SizedBox(height: 14),
            _detailsCard(t, sorted),
          ],
          if (opts.isEmpty) ...[
            const SizedBox(height: 14),
            _box(
              t,
              title: tr('分享内容'),
              children: [
                Text(
                  tr('这一次没有勾选任何内容。'),
                  style: YayaText.body(t, 14, color: t.muted),
                ),
              ],
            ),
          ],
          const SizedBox(height: 20),
          _footer(t),
        ],
      ),
    );
  }

  Widget _header(AppTokens t, String name, String dateText) {
    return Row(
      children: [
        BabyAvatar(baby: baby, size: 62),
        const SizedBox(width: 16),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: YayaText.display(t, 27, height: 1.15),
              ),
              const SizedBox(height: 4),
              Text(
                dateText,
                style: YayaText.body(t, 14, color: t.muted),
              ),
            ],
          ),
        ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color: t.accentSoft,
            borderRadius: BorderRadius.circular(999),
          ),
          child: Text(
            '芽芽记',
            style: YayaText.display(
              t,
              14,
              color: t.accentStrong,
              weight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }

  Widget _overviewCard(AppTokens t, DayStats stats) {
    final base = stats.base;
    final bottle = _volume(base.bottleMl);
    final stats0 = [
      (bottle, tr('瓶喂 {unit}', {'unit': imperial ? 'fl oz' : 'ml'})),
      ('${base.feedCount}', tr('喂奶次')),
      ((base.sleepMin / 60).toStringAsFixed(1), tr('睡眠 h')),
      ('${base.diaperCount}', tr('尿裤次')),
    ];
    final secondary = [
      ('${base.breastMin}', tr('亲喂 {unit}', {'unit': fmtUnit('分')})),
      (
        _volume(base.waterMl),
        tr('饮水 {unit}', {'unit': imperial ? 'fl oz' : 'ml'}),
      ),
      ('${base.sunMin}', tr('日晒 {unit}', {'unit': fmtUnit('分')})),
    ];
    return Container(
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 15),
      decoration: _boxDecoration(t),
      child: Column(
        children: [
          Row(
            children: [
              for (var i = 0; i < stats0.length; i++) ...[
                if (i > 0)
                  Container(
                    width: 1,
                    height: 40,
                    margin: const EdgeInsets.symmetric(horizontal: 12),
                    color: t.border,
                  ),
                Expanded(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        stats0[i].$1,
                        maxLines: 1,
                        style: YayaText.mono(
                          t,
                          29,
                          weight: FontWeight.w600,
                          height: 1.1,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        stats0[i].$2,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: YayaText.body(t, 12, color: t.muted),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 13),
          Container(height: 1, color: t.border),
          const SizedBox(height: 11),
          Row(
            children: [
              for (var i = 0; i < secondary.length; i++) ...[
                if (i > 0) const SizedBox(width: 18),
                Expanded(
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.baseline,
                    textBaseline: TextBaseline.alphabetic,
                    children: [
                      Flexible(
                        child: Text(
                          secondary[i].$1,
                          maxLines: 1,
                          style: YayaText.mono(
                            t,
                            16,
                            weight: FontWeight.w600,
                          ),
                        ),
                      ),
                      const SizedBox(width: 5),
                      Text(
                        secondary[i].$2,
                        maxLines: 1,
                        style: YayaText.body(t, 11.5, color: t.muted),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }

  Widget _categoryCard(
    AppTokens t,
    List<ShareCategoryStat> stats,
    bool sleepSelected,
    List<Entry> entries,
    bool graph,
  ) {
    final maxCount = stats.fold<int>(1, (a, s) => math.max(a, s.count));
    return _box(
      t,
      title: tr('分类统计'),
      trailing: graph
          ? tr('{n} 类 · 按条数对比', {'n': stats.length})
          : tr('{n} 类', {'n': stats.length}),
      children: [
        for (var i = 0; i < stats.length; i++) ...[
          if (i > 0) Container(height: 1, color: t.border),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 9),
            child: _categoryRow(t, stats[i], maxCount, graph),
          ),
        ],
        if (sleepSelected) ...[
          Container(height: 1, color: t.border),
          const SizedBox(height: 12),
          _SleepStrip(dayKey: dayKey, entries: entries),
        ],
      ],
    );
  }

  Widget _categoryRow(
    AppTokens t,
    ShareCategoryStat stat,
    int maxCount,
    bool graph,
  ) {
    final color = t.category(stat.key.startsWith('custom:') ? 'custom' : stat.key);
    final ratio = maxCount <= 0 ? 0.0 : stat.count / maxCount;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Container(
              width: 9,
              height: 9,
              decoration: BoxDecoration(color: color, shape: BoxShape.circle),
            ),
            const SizedBox(width: 9),
            Expanded(
              child: Text(
                stat.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: YayaText.body(t, 15, weight: FontWeight.w500),
              ),
            ),
            const SizedBox(width: 8),
            Text(
              stat.value,
              maxLines: 1,
              style: YayaText.mono(t, 16, weight: FontWeight.w600),
            ),
            const SizedBox(width: 8),
            SizedBox(
              width: kAppLang == AppLang.en ? 66 : 46,
              child: Text(
                tr('{n} 条', {'n': stat.count}),
                maxLines: 1,
                textAlign: TextAlign.right,
                style: YayaText.mono(t, 11, color: t.muted),
              ),
            ),
          ],
        ),
        if (graph) ...[
          const SizedBox(height: 7),
          LayoutBuilder(
            builder: (context, box) => Stack(
              children: [
                Container(
                  height: 7,
                  decoration: BoxDecoration(
                    color: t.bg,
                    borderRadius: BorderRadius.circular(4),
                    border: Border.all(color: t.border, width: 0.5),
                  ),
                ),
                Container(
                  width: box.maxWidth * ratio.clamp(0.0, 1.0),
                  height: 7,
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.78),
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ],
            ),
          ),
        ],
        if (stat.detail.isNotEmpty) ...[
          const SizedBox(height: 5),
          Text(
            stat.detail,
            style: YayaText.body(t, 12.5, color: t.muted, height: 1.4),
          ),
        ],
      ],
    );
  }

  Widget _summaryCard(AppTokens t, List<SummaryRow> rows) {
    return _box(
      t,
      title: isToday ? tr('今日小结') : tr('当日小结'),
      children: [
        for (var i = 0; i < rows.length; i++)
          Container(
            padding: EdgeInsets.only(
              top: i == 0 ? 0 : 9,
              bottom: i == rows.length - 1 ? 0 : 9,
            ),
            decoration: BoxDecoration(
              border: i == 0 ? null : Border(top: BorderSide(color: t.border)),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 92,
                  child: Text(
                    rows[i].label,
                    style: YayaText.body(t, 14, color: t.muted),
                  ),
                ),
                Expanded(
                  child: Text(
                    rows[i].text,
                    style: YayaText.body(t, 14.5, height: 1.45),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _detailsCard(AppTokens t, List<Entry> sorted) {
    return _box(
      t,
      title: isToday ? tr('今日记录') : tr('当日记录'),
      trailing: tr('{n} 条 · 完整', {'n': sorted.length}),
      children: [
        if (sorted.isEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Text(
              isToday ? tr('今天还没有记录。') : tr('这一天还没有记录。'),
              style: YayaText.body(t, 14, color: t.muted),
            ),
          )
        else
          for (var i = 0; i < sorted.length; i++)
            Container(
              padding: EdgeInsets.symmetric(vertical: i == 0 ? 0 : 8),
              decoration: BoxDecoration(
                border:
                    i == 0 ? null : Border(top: BorderSide(color: t.border)),
              ),
              child: _detailRow(t, sorted[i]),
            ),
      ],
    );
  }

  Widget _detailRow(AppTokens t, Entry e) {
    final title = e.category == 'custom'
        ? (customLabels[e.customCategoryId] ?? entryTitle(e))
        : entryTitle(e);
    final value = entryValue(e, imperial: imperial);
    final builtin = e.category != 'custom';
    final attrs = e.attrs.values
        .where((v) => v.isNotEmpty)
        .map((v) => displayAttr(v, builtin: builtin))
        .where((v) => v.isNotEmpty && !title.contains(v))
        .toList();
    final extra = value == '—' || value.isEmpty
        ? attrs.join(' · ')
        : '$value${attrs.isEmpty ? '' : ' · ${attrs.join(' · ')}'}';
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 58,
          child: Text(
            clockOf(e.dateTime),
            style: YayaText.mono(t, 13.5, color: t.muted),
          ),
        ),
        Expanded(
          child: Text.rich(
            TextSpan(
              style: YayaText.body(t, 14, height: 1.4),
              children: [
                TextSpan(text: title),
                if (extra.isNotEmpty)
                  TextSpan(
                    text: '  $extra',
                    style: YayaText.body(t, 13, color: t.muted),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _footer(AppTokens t) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(height: 1, color: t.border),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [t.accentSoft, t.surface],
            ),
            border: Border.all(color: t.accent.withValues(alpha: 0.28)),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Row(
            children: [
              Container(
                key: kShareLogoSlotKey,
                width: 62,
                height: 62,
                clipBehavior: Clip.antiAlias,
                decoration: BoxDecoration(
                  color: t.surface,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: t.accent.withValues(alpha: 0.35),
                    width: 1.2,
                  ),
                ),
                child: Image.asset(
                  'assets/images/app_icon.png',
                  width: 62,
                  height: 62,
                  fit: BoxFit.cover,
                  filterQuality: FilterQuality.high,
                ),
              ),
              const SizedBox(width: 15),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text('芽芽记', style: YayaText.display(t, 20)),
                    const SizedBox(height: 3),
                    Text(
                      tr('由芽芽记 App 生成 · 记录宝宝生活'),
                      style: YayaText.body(
                        t,
                        12.5,
                        color: t.accentStrong,
                        weight: FontWeight.w600,
                        height: 1.4,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      tr('本地存储，不上传云端'),
                      style: YayaText.body(t, 12, color: t.muted),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 13),
        Text(
          tr('—— 芽芽记 · 数据只保存在本机'),
          textAlign: TextAlign.center,
          style: YayaText.body(t, 11.5, color: t.muted),
        ),
      ],
    );
  }

  Widget _box(
    AppTokens t, {
    required String title,
    String? trailing,
    required List<Widget> children,
  }) {
    return Container(
      padding: const EdgeInsets.fromLTRB(18, 15, 18, 16),
      decoration: _boxDecoration(t),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Expanded(child: Text(title, style: YayaText.display(t, 16))),
              if (trailing != null)
                Text(
                  trailing,
                  style: YayaText.mono(t, 11.5, color: t.muted),
                ),
            ],
          ),
          const SizedBox(height: 10),
          ...children,
        ],
      ),
    );
  }

  BoxDecoration _boxDecoration(AppTokens t) => BoxDecoration(
        color: t.surface,
        border: Border.all(color: t.border),
        borderRadius: BorderRadius.circular(18),
      );

  String _volume(double ml) => imperial
      ? trimNumber(ml / mlPerFlOz, decimals: 1)
      : trimNumber(ml, decimals: 0);
}

/// 单日睡眠条带：06:00 → 次日 06:00，与趋势页同一套时段口径。
class _SleepStrip extends StatelessWidget {
  const _SleepStrip({required this.dayKey, required this.entries});

  final String dayKey;
  final List<Entry> entries;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final start = dayStartOf(dayKey).millisecondsSinceEpoch;
    final end = start + const Duration(hours: 24).inMilliseconds;
    final segments = <_SleepSegment>[];
    for (final e in entries) {
      if (e.category != 'sleep') continue;
      if (e.typeKind == 'wake' || e.typeKind == 'awake') continue;
      final segEnd = e.endTs ?? e.ts;
      final dur = (e.durationMin != null && e.durationMin! > 0)
          ? e.durationMin!
          : e.amount.round();
      final segStart = e.startTs ?? segEnd - dur * 60000;
      final from = math.max(segStart, start);
      final to = math.min(segEnd, end);
      if (to <= from) continue;
      segments.add(
        _SleepSegment(
          left: (from - start) / (end - start),
          width: (to - from) / (end - start),
          short: (to - from) < const Duration(minutes: 15).inMilliseconds,
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            Expanded(
              child: Text(tr('睡眠条带'), style: YayaText.display(t, 14)),
            ),
            Text(
              tr('06:00 → 次日 06:00'),
              style: YayaText.mono(t, 10.5, color: t.muted),
            ),
          ],
        ),
        const SizedBox(height: 8),
        if (segments.isEmpty)
          Text(
            tr('这一天没有睡眠时段记录。'),
            style: YayaText.body(t, 12.5, color: t.muted),
          )
        else ...[
          LayoutBuilder(
            builder: (context, box) {
              final w = box.maxWidth;
              return ClipRRect(
                borderRadius: BorderRadius.circular(5),
                child: SizedBox(
                  height: 22,
                  child: Stack(
                    children: [
                      Positioned.fill(
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            color: t.bg,
                            border: Border.all(color: t.border, width: 0.5),
                            borderRadius: BorderRadius.circular(5),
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
                            color: t.border.withValues(alpha: 0.3),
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
                      for (final seg in segments)
                        Positioned(
                          left: w * seg.left,
                          width: math.max(3, w * seg.width),
                          top: seg.short ? 8 : 5,
                          height: seg.short ? 6 : 12,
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
          const SizedBox(height: 4),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              for (final label in const ['06', '12', '18', '00', '06'])
                Text(
                  label,
                  style: YayaText.mono(t, 9, color: t.muted),
                ),
            ],
          ),
        ],
      ],
    );
  }
}

class _SleepSegment {
  const _SleepSegment({
    required this.left,
    required this.width,
    required this.short,
  });

  final double left;
  final double width;
  final bool short;
}
