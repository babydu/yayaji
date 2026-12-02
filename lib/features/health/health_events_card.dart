import 'package:flutter/material.dart';

import '../../core/format/entry_text.dart';
import '../../core/theme/tokens.dart';
import '../../core/theme/yaya_theme.dart';
import '../../core/time/day_window.dart';
import '../../data/categories.dart';
import '../../data/models/entry.dart';
import '../../l10n/formats.dart';
import '../../l10n/names.dart';
import '../../l10n/tr.dart';
import '../../state/app_scope.dart';
import '../../widgets/m_card.dart';
import '../../widgets/m_note.dart';
import '../../widgets/m_toast.dart';
import '../../widgets/tooth_chart.dart';
import '../record/record_sheet.dart';

/// 健康事项：出牙、测量、用药、疫苗按时间倒序罗列。
///
/// 这类记录稀疏、周期长，不跟随趋势页的 7 天 / 30 天窗口；数据由 AppState
/// 预加载，趋势页不再出它们的区间图，避免同一份数据两套口径。
class HealthEventsCard extends StatefulWidget {
  const HealthEventsCard({super.key});

  @override
  State<HealthEventsCard> createState() => _HealthEventsCardState();
}

class _HealthEventsCardState extends State<HealthEventsCard> {
  String? _filter;

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final t = context.tokens;
    final all = state.healthEntries;
    final items = _filter == null
        ? all
        : [
            for (final e in all)
              if (e.category == _filter) e,
          ];

    return MCard(
      title: tr('健康事项'),
      meta: tr('不受统计区间限制 · {n} 条', {'n': all.length}),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: 7,
            runSpacing: 6,
            children: [
              _chip(
                t,
                key: 'all',
                label: tr('全部'),
                count: all.length,
                selected: _filter == null,
                onTap: () => setState(() => _filter = null),
              ),
              for (final category in kHealthEventCategories)
                _chip(
                  t,
                  key: category,
                  label: displayCategoryLabel(category),
                  count: all.where((e) => e.category == category).length,
                  selected: _filter == category,
                  onTap: () => setState(() => _filter = category),
                ),
            ],
          ),
          const SizedBox(height: 9),
          if (all.isEmpty)
            MNote(
              tr(
                '还没有健康事项。出牙、测量、用药、疫苗、就诊会在这里按时间排好，'
                '不受 7 天窗口限制。',
              ),
            )
          else if (items.isEmpty)
            MNote(tr('这个类别还没有记录。'))
          else
            for (var i = 0; i < items.length; i++) ...[
              if (i > 0) Divider(height: 1, color: t.border.withValues(alpha: 0.6)),
              _row(context, t, items[i], state.isImperial),
            ],
        ],
      ),
    );
  }

  Widget _chip(
    AppTokens t, {
    required String key,
    required String label,
    required int count,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return InkWell(
      key: ValueKey('health-filter-$key'),
      borderRadius: BorderRadius.circular(20),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: selected ? t.accentSoft : Colors.transparent,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: selected ? t.accent.withValues(alpha: 0.45) : t.border,
          ),
        ),
        child: Text(
          '$label $count',
          style: YayaText.mono(
            t,
            10.5,
            color: selected ? t.accent : t.muted,
          ),
        ),
      ),
    );
  }

  Widget _row(
    BuildContext context,
    AppTokens t,
    Entry entry,
    bool imperial,
  ) {
    final date = parseDayKey(entry.dayKey) ??
        DateTime.fromMillisecondsSinceEpoch(entry.ts);
    final color = t.category(entry.category);
    final meta = entry.category == 'tooth' ? entry.note : entryMeta(entry);

    return InkWell(
      key: ValueKey('health-item-${entry.id}'),
      onTap: () => _edit(context, entry),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 7),
        child: Row(
          children: [
            SizedBox(
              width: 46,
              child: Text(
                fmtMonthDay(date),
                style: YayaText.mono(t, 10, color: t.muted),
              ),
            ),
            Container(
              width: 6,
              height: 6,
              decoration: BoxDecoration(color: color, shape: BoxShape.circle),
            ),
            const SizedBox(width: 7),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _titleOf(entry),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: YayaText.body(
                      t,
                      12.5,
                      color: t.fg,
                      weight: FontWeight.w600,
                    ),
                  ),
                  if (meta.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(
                      meta,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: YayaText.body(
                        t,
                        10.5,
                        color: t.muted,
                        height: 1.35,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 6),
            Text(
              entryValue(entry, imperial: imperial),
              style: YayaText.mono(t, 10.5, color: t.muted),
            ),
            Icon(Icons.chevron_right, size: 14, color: t.muted),
          ],
        ),
      ),
    );
  }

  /// 出牙一条记录可能同时含多颗牙位，标题用牙位名而不是笼统的「出牙」。
  String _titleOf(Entry entry) {
    if (entry.category != 'tooth') return entryTitle(entry);
    final names = [
      for (final key in entry.attrs.keys)
        if (toothPositionOf(key) != null) key,
    ];
    if (names.isEmpty) return entryTitle(entry);
    return names.length == 1
        ? tr('出牙 · {name}', {'name': displayAttr(names.first)})
        : tr('出牙 · {name} 等 {n} 颗', {
            'name': displayAttr(names.first),
            'n': names.length,
          });
  }

  Future<void> _edit(BuildContext context, Entry entry) async {
    final saved = await openRecordSheet(
      context,
      category: entry.category,
      entry: entry,
    );
    if (saved == true && context.mounted) showToast(context, tr('已更新记录'));
  }
}
