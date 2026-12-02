import 'package:flutter/material.dart';

import '../../core/format/entry_text.dart';
import '../../core/theme/tokens.dart';
import '../../core/theme/yaya_theme.dart';
import '../../core/time/day_window.dart';
import '../../data/models/entry.dart';
import '../../l10n/formats.dart';
import '../../l10n/tr.dart';

/// 点时间轴上的记录后，从底部弹出一条记录的简要面板。
/// 返回 true 表示用户点了「编辑」，false 表示关闭，null 表示点了遮罩。
Future<bool?> showEntryBriefSheet(
  BuildContext context, {
  required String category,
  required Entry entry,
  bool imperial = false,
}) {
  final t = context.tokens;
  return showModalBottomSheet<bool>(
    context: context,
    showDragHandle: true,
    backgroundColor: t.surface,
    builder: (ctx) => _EntryBriefSheet(
      category: category,
      entry: entry,
      imperial: imperial,
    ),
  );
}

class _EntryBriefSheet extends StatelessWidget {
  const _EntryBriefSheet({
    required this.category,
    required this.entry,
    required this.imperial,
  });

  final String category;
  final Entry entry;
  final bool imperial;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final color = t.category(category);
    final at = DateTime.fromMillisecondsSinceEpoch(
      entry.isSpan ? entry.endTs! : entry.ts,
    );
    final time = entry.isSpan
        ? '${clockOf(DateTime.fromMillisecondsSinceEpoch(entry.startTs!))}'
              ' – ${clockOf(DateTime.fromMillisecondsSinceEpoch(entry.endTs!))}'
        : clockOf(DateTime.fromMillisecondsSinceEpoch(entry.ts));
    final meta = entryMeta(entry);

    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Container(
                  width: 10,
                  height: 10,
                  decoration: BoxDecoration(
                    color: color,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    entryTitle(entry),
                    style: YayaText.body(
                      t,
                      15,
                      color: t.fg,
                      weight: FontWeight.w600,
                    ),
                  ),
                ),
                Text(
                  fmtMonthDay(at),
                  style: YayaText.mono(t, 11, color: t.muted),
                ),
              ],
            ),
            const SizedBox(height: 7),
            Text(
              '$time · ${entryValue(entry, imperial: imperial)}',
              style: YayaText.mono(t, 12, color: t.fg),
            ),
            if (meta.isNotEmpty) ...[
              const SizedBox(height: 5),
              Text(
                meta,
                style: YayaText.body(t, 11.5, color: t.muted, height: 1.5),
              ),
            ],
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    key: const ValueKey('entry-brief-close'),
                    onPressed: () => Navigator.pop(context, false),
                    child: Text(tr('关闭')),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: FilledButton(
                    key: const ValueKey('entry-brief-edit'),
                    onPressed: () => Navigator.pop(context, true),
                    child: Text(tr('编辑')),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
