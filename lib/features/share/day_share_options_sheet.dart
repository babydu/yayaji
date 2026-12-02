import 'package:flutter/material.dart';

import '../../core/share/day_share_options.dart';
import '../../core/share/day_share_stats.dart';
import '../../core/theme/tokens.dart';
import '../../core/theme/yaya_theme.dart';
import '../../core/time/day_window.dart';
import '../../data/models/entry.dart';
import '../../l10n/formats.dart';
import '../../l10n/tr.dart';

/// 分享前的内容选择面板。返回 null 表示取消。
Future<DayShareOptions?> showDayShareOptions(
  BuildContext context, {
  required String dayKey,
  required List<Entry> entries,
  required bool isToday,
  required Map<String, String> customLabels,
}) {
  return showModalBottomSheet<DayShareOptions>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: context.tokens.surface,
    builder: (_) => _DayShareOptionsSheet(
      dayKey: dayKey,
      entries: entries,
      isToday: isToday,
      customLabels: customLabels,
    ),
  );
}

class _DayShareOptionsSheet extends StatefulWidget {
  const _DayShareOptionsSheet({
    required this.dayKey,
    required this.entries,
    required this.isToday,
    required this.customLabels,
  });

  final String dayKey;
  final List<Entry> entries;
  final bool isToday;
  final Map<String, String> customLabels;

  @override
  State<_DayShareOptionsSheet> createState() => _DayShareOptionsSheetState();
}

class _DayShareOptionsSheetState extends State<_DayShareOptionsSheet> {
  late DayShareOptions _options =
      DayShareOptions.defaultsFor(widget.entries);
  late final List<String> _categories = shareCategoryKeysOf(widget.entries);

  bool get _chartsReady => _categories.isNotEmpty;

  void _toggleBlock(ShareBlock block) {
    setState(() => _options = _options.toggleBlock(block));
  }

  void _toggleCategory(String key) {
    setState(() => _options = _options.toggleCategory(key));
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final date = parseDayKey(widget.dayKey);
    final dateText = date == null ? widget.dayKey : fmtFullDate(date);
    final ready = !_options.isEmpty;

    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.88,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SizedBox(height: 10),
          Container(
            width: 40,
            height: 4,
            decoration: BoxDecoration(
              color: t.border,
              borderRadius: BorderRadius.circular(99),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 12, 4),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        widget.isToday ? tr('分享今天') : tr('分享这一天'),
                        style: YayaText.display(t, 21),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        tr('{date} · {n} 条记录', {
                          'date': dateText,
                          'n': widget.entries.length,
                        }),
                        style: YayaText.body(t, 12.5, color: t.muted),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.close, size: 20),
                  tooltip: tr('关闭'),
                ),
              ],
            ),
          ),
          Flexible(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _OptionTile(
                    title: tr('数字概览'),
                    subtitle: tr('瓶喂、喂奶次数、睡眠、尿裤，另附亲喂 / 饮水 / 日晒'),
                    selected: _options.has(ShareBlock.overview),
                    onTap: () => _toggleBlock(ShareBlock.overview),
                  ),
                  const SizedBox(height: 9),
                  _OptionTile(
                    title: tr('分类数据'),
                    subtitle: _chartsReady
                        ? tr('只选你愿意分享的类别，数字与小结同步裁剪')
                        : tr('这一天还没有可统计的分类'),
                    selected: _options.has(ShareBlock.charts),
                    enabled: _chartsReady,
                    onTap: _chartsReady
                        ? () => _toggleBlock(ShareBlock.charts)
                        : null,
                  ),
                  if (_options.has(ShareBlock.charts) && _chartsReady) ...[
                    const SizedBox(height: 9),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final key in _categories)
                          _CategoryChip(
                            label: shareCategoryLabelOf(
                              key,
                              widget.entries,
                              widget.customLabels,
                            ),
                            color: t.category(
                              key.startsWith('custom:') ? 'custom' : key,
                            ),
                            selected: _options.categories.contains(key),
                            onTap: () => _toggleCategory(key),
                          ),
                      ],
                    ),
                    const SizedBox(height: 9),
                    Padding(
                      padding: const EdgeInsets.only(left: 12),
                      child: _OptionTile(
                        title: tr('附统计图表'),
                        subtitle: tr('记录条数条形图，睡眠另附条带'),
                        selected: _options.graph,
                        onTap: () => setState(
                          () => _options = _options.toggleGraph(),
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 9),
                  _OptionTile(
                    title: widget.isToday ? tr('今日小结') : tr('当日小结'),
                    subtitle: tr('每个类别一句话摘要'),
                    selected: _options.has(ShareBlock.summary),
                    onTap: () => _toggleBlock(ShareBlock.summary),
                  ),
                  const SizedBox(height: 9),
                  _OptionTile(
                    title: tr('记录明细'),
                    subtitle: tr('按时间完整列出，长图不截断'),
                    selected: _options.has(ShareBlock.details),
                    onTap: () => _toggleBlock(ShareBlock.details),
                  ),
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
                    decoration: BoxDecoration(
                      color: t.bg,
                      border: Border.all(color: t.border),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(
                          Icons.auto_awesome_outlined,
                          size: 16,
                          color: t.accent,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            tr(
                              '分享会生成一张纵向长图，内容多时自动加长；'
                              '文字版同时带上勾选的数据。',
                            ),
                            style: YayaText.body(
                              t,
                              11.5,
                              color: t.muted,
                              height: 1.5,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 14),
              child: Column(
                children: [
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: ready
                          ? () => Navigator.pop(context, _options)
                          : null,
                      icon: const Icon(Icons.ios_share, size: 18),
                      label: Text(tr('生成分享图')),
                      style: FilledButton.styleFrom(
                        minimumSize: const Size.fromHeight(46),
                      ),
                    ),
                  ),
                  if (!ready) ...[
                    const SizedBox(height: 7),
                    Text(
                      tr('至少勾选一项内容才能分享'),
                      style: YayaText.body(t, 11.5, color: t.muted),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _OptionTile extends StatelessWidget {
  const _OptionTile({
    required this.title,
    required this.subtitle,
    required this.selected,
    required this.onTap,
    this.enabled = true,
  });

  final String title;
  final String subtitle;
  final bool selected;
  final VoidCallback? onTap;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: enabled ? onTap : null,
      child: Container(
        padding: const EdgeInsets.fromLTRB(14, 10, 8, 10),
        decoration: BoxDecoration(
          color: selected && enabled ? t.accentSoft : t.surface,
          border: Border.all(
            color: selected && enabled ? t.accent : t.border,
          ),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: YayaText.body(
                      t,
                      14.5,
                      weight: FontWeight.w600,
                      color: enabled ? t.fg : t.muted,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: YayaText.body(t, 11.5, color: t.muted, height: 1.4),
                  ),
                ],
              ),
            ),
            Checkbox(
              value: enabled && selected,
              onChanged: enabled ? (_) => onTap?.call() : null,
              visualDensity: VisualDensity.compact,
            ),
          ],
        ),
      ),
    );
  }
}

class _CategoryChip extends StatelessWidget {
  const _CategoryChip({
    required this.label,
    required this.color,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final Color color;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return InkWell(
      borderRadius: BorderRadius.circular(999),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          color: selected ? t.accentSoft : t.surface,
          border: Border.all(color: selected ? t.accent : t.border),
          borderRadius: BorderRadius.circular(999),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(color: color, shape: BoxShape.circle),
            ),
            const SizedBox(width: 6),
            Text(
              label,
              style: YayaText.body(
                t,
                12.5,
                color: selected ? t.accentStrong : t.fg,
                weight: selected ? FontWeight.w600 : FontWeight.w400,
              ),
            ),
            if (selected) ...[
              const SizedBox(width: 5),
              Icon(Icons.check, size: 13, color: t.accentStrong),
            ],
          ],
        ),
      ),
    );
  }
}
