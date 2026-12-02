import 'package:flutter/material.dart';

import '../core/format/entry_text.dart';
import '../core/theme/tokens.dart';
import '../core/theme/yaya_theme.dart';
import '../core/time/day_window.dart';
import '../data/models/entry.dart';
import '../l10n/tr.dart';

/// 今日时间线。行结构对齐 css 的 .m-log：
/// 时间 42 宽 · 标题/副标题 · 右侧数值。
/// 传入 onTap 后可点选（选中行换底色），传入 onLongPress 可直接进编辑表单。
class MLogList extends StatelessWidget {
  const MLogList({
    super.key,
    required this.entries,
    this.imperial = false,
    this.emptyText = '今天还没有记录',
    this.selectedId,
    this.onTap,
    this.onLongPress,
  });

  final List<Entry> entries;
  final bool imperial;
  final String emptyText;
  final String? selectedId;
  final ValueChanged<Entry>? onTap;
  final ValueChanged<Entry>? onLongPress;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    if (entries.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Text(
          tr(emptyText),
          style: YayaText.body(t, 12.5, color: t.muted),
        ),
      );
    }
    return Column(
      children: [
        for (var i = 0; i < entries.length; i++)
          Container(
            padding: EdgeInsets.only(top: i == 0 ? 0 : 8, bottom: 8),
            decoration: BoxDecoration(
              border: i == 0
                  ? null
                  : Border(
                      top: BorderSide(
                        color: t.border.withValues(alpha: 0.45),
                      ),
                    ),
            ),
            child: InkWell(
              borderRadius: BorderRadius.circular(8),
              onTap: onTap == null ? null : () => onTap!(entries[i]),
              onLongPress:
                  onLongPress == null ? null : () => onLongPress!(entries[i]),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 140),
                curve: Curves.easeOut,
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 3),
                decoration: BoxDecoration(
                  color: selectedId == entries[i].id ? t.accentSoft : null,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: _LogRow(entry: entries[i], imperial: imperial),
              ),
            ),
          ),
      ],
    );
  }
}

class _LogRow extends StatelessWidget {
  const _LogRow({required this.entry, required this.imperial});

  final Entry entry;
  final bool imperial;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final meta = entryMeta(entry);
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 28),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.baseline,
        textBaseline: TextBaseline.alphabetic,
        children: [
          SizedBox(
            width: 42,
            child: Text(
              clockOf(entry.dateTime),
              style: YayaText.mono(t, 12.5, color: t.muted),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  entryTitle(entry),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: YayaText.body(t, 12.5),
                ),
                if (meta.isNotEmpty)
                  Text(
                    meta,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: YayaText.body(t, 11, color: t.muted, height: 1.4),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Text(
            entryValue(entry, imperial: imperial),
            style: YayaText.mono(t, 12.5, color: t.muted),
          ),
        ],
      ),
    );
  }
}
