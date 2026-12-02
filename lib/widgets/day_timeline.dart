import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/format/entry_text.dart';
import '../core/theme/tokens.dart';
import '../core/theme/yaya_theme.dart';
import '../core/time/day_window.dart';
import '../data/models/entry.dart';
import '../l10n/tr.dart';

/// 首页时间轴：从换日时刻起算的 24 小时单轴，所有类别共用一个坐标。
///
/// 视觉沿用「一条轴」的思路：顶部是 2 小时刻度与昼夜标记，轴上方放点记录
/// （喂养、尿裤、饮水、体温…），轴下方放时长色带（睡眠、亲喂、日晒…）。
/// 密集时点记录向上错层、色带向下错层，互不遮挡。
class DayTimeline extends StatelessWidget {
  const DayTimeline({
    super.key,
    required this.dayKey,
    required this.entries,
    required this.isToday,
    required this.now,
    required this.categoryOf,
    this.imperial = false,
    this.selectedId,
    this.onTap,
    this.onEdit,
  });

  final String dayKey;
  final List<Entry> entries;
  final bool isToday;
  final DateTime now;
  final String Function(Entry) categoryOf;
  final bool imperial;
  final String? selectedId;
  final ValueChanged<Entry>? onTap;
  final void Function(String category, Entry entry)? onEdit;

  // 再收一档：点位行 22→20、时长行 14→13，圆点仍是 18、色带仍是 12，
  // 只压行距与轴上下留白，图标与色带保持清楚可点。
  static const double _pointRow = 20;
  static const double _spanRow = 13;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final start = dayStartOf(dayKey);
    final dayStartMs = start.millisecondsSinceEpoch;
    final spanMs = const Duration(hours: 24).inMilliseconds;
    final dayEndMs = dayStartMs + spanMs;

    final events = <_TimelineEvent>[];
    for (final e in entries) {
      final event = _TimelineEvent.from(e, categoryOf(e), dayStartMs, dayEndMs);
      if (event != null) events.add(event);
    }
    if (events.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Text(
          tr('这一天还没有记录。记下第一笔后，这里会按时间出现图标和时长色带。'),
          style: YayaText.body(t, 12, color: t.muted, height: 1.5),
        ),
      );
    }
    events.sort((a, b) => a.startMs.compareTo(b.startMs));

    final points = [
      for (final e in events)
        if (!e.isSpan) e,
    ];
    final spans = [
      for (final e in events)
        if (e.isSpan) e,
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        if (width <= 0) return const SizedBox.shrink();

        final pointLanes = _assignLanes(
          points,
          (26 / width * spanMs).round(),
          maxLanes: 8,
        );
        final spanLanes = _assignLanes(
          spans,
          (30 / width * spanMs).round(),
          maxLanes: 4,
        );
        final axisY = pointLanes * _pointRow + 4;
        final plotH = axisY + 4 + spanLanes * _spanRow + 2;

        final nowMs = now.millisecondsSinceEpoch;
        final showNow = isToday && nowMs > dayStartMs && nowMs < dayEndMs;
        final nowX = width * (nowMs - dayStartMs) / spanMs;
        final nights = _nightSpans(start, dayStartMs, dayEndMs);
        final nightPaint = t.fg.withValues(alpha: t.isDark ? 0.12 : 0.055);

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _hourHeader(t, width, start),
            SizedBox(
              height: plotH,
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  for (final night in nights)
                    Positioned(
                      left:
                          width * (night.$1 - dayStartMs) / spanMs,
                      width:
                          width * (night.$2 - night.$1) / spanMs,
                      top: 0,
                      bottom: 0,
                      child: Container(color: nightPaint),
                    ),
                  for (var i = 0; i <= 12; i++)
                    Positioned(
                      left: width * i / 12,
                      top: 0,
                      bottom: 0,
                      child: Container(
                        width: 1,
                        color: t.border.withValues(alpha: 0.16),
                      ),
                    ),
                  Positioned(
                    left: 0,
                    right: 0,
                    top: axisY - 0.5,
                    height: 1,
                    child: Container(color: t.border.withValues(alpha: 0.5)),
                  ),
                  if (showNow)
                    Positioned(
                      left: nowX - 0.75,
                      top: 0,
                      bottom: 0,
                      child: Container(
                        width: 1.5,
                        color: t.accent.withValues(alpha: 0.55),
                      ),
                    ),
                  if (showNow)
                    Positioned(
                      left: nowX - 3,
                      top: axisY - 3,
                      child: Container(
                        width: 6,
                        height: 6,
                        decoration: BoxDecoration(
                          color: t.accent,
                          shape: BoxShape.circle,
                        ),
                      ),
                    ),
                  for (final event in spans)
                    _positionedSpan(context, event, width, axisY, spanMs,
                        dayStartMs),
                  for (final event in points)
                    _positionedPoint(context, event, width, axisY, spanMs,
                        dayStartMs),
                ],
              ),
            ),
            const SizedBox(height: 3),
            Text(
              tr('点图标选中，长按直接编辑；上方图标是点记录，下方色带是持续时段，竖线是现在。'),
              style: YayaText.body(t, 10.5, color: t.muted, height: 1.4),
            ),
          ],
        );
      },
    );
  }

  Widget _positionedPoint(
    BuildContext context,
    _TimelineEvent event,
    double width,
    double axisY,
    int spanMs,
    int dayStartMs,
  ) {
    final t = context.tokens;
    final color = t.category(event.category);
    final selected = selectedId == event.entry.id;
    final left =
        ((event.startMs - dayStartMs) / spanMs * width - 12)
            .clamp(0.0, math.max(0.0, width - 24))
            .toDouble();
    final top = axisY - 5 - _pointRow * (event.lane + 1);

    final dot = Container(
      width: 18,
      height: 18,
      decoration: BoxDecoration(
        color: Color.alphaBlend(
          selected ? t.accentSoft : color.withValues(alpha: 0.14),
          t.surface,
        ),
        shape: BoxShape.circle,
        border: Border.all(
          color: selected ? t.accent : color.withValues(alpha: 0.55),
          width: selected ? 1.4 : 1,
        ),
      ),
      child: Icon(_iconOf(event.category), size: 11, color: color),
    );

    return Positioned(
      left: left,
      top: top,
      width: 24,
      height: _pointRow,
      child: _tapTarget(
        event,
        _labelOf(event),
        selected,
        Center(child: dot),
      ),
    );
  }

  Widget _positionedSpan(
    BuildContext context,
    _TimelineEvent event,
    double width,
    double axisY,
    int spanMs,
    int dayStartMs,
  ) {
    final t = context.tokens;
    final color = t.category(event.category);
    final selected = selectedId == event.entry.id;
    final startF = (event.startMs - dayStartMs) / spanMs;
    final endF = (event.endMs - dayStartMs) / spanMs;
    final left = (startF * width)
        .clamp(0.0, math.max(0.0, width - 30))
        .toDouble();
    final spanWidth = ((endF - startF) * width)
        .clamp(30.0, math.max(30.0, width - left))
        .toDouble();
    final top = axisY + 5 + event.lane * _spanRow;

    final band = Container(
      height: 12,
      decoration: BoxDecoration(
        color: color.withValues(alpha: selected ? 0.50 : 0.30),
        borderRadius: BorderRadius.circular(6),
        border: selected ? Border.all(color: color, width: 1.2) : null,
      ),
      child: Align(
        alignment: Alignment.centerLeft,
        child: Padding(
          padding: const EdgeInsets.only(left: 3),
          child: Icon(_iconOf(event.category), size: 10, color: color),
        ),
      ),
    );

    return Positioned(
      left: left,
      top: top,
      width: spanWidth,
      height: _spanRow,
      child: _tapTarget(
        event,
        _labelOf(event),
        selected,
        Center(child: band),
      ),
    );
  }

  String _labelOf(_TimelineEvent event) {
    final at = DateTime.fromMillisecondsSinceEpoch(
      event.isSpan ? event.startMs : event.entry.ts,
    );
    return '${clockOf(at)} ${entryTitle(event.entry)} '
        '${entryValue(event.entry, imperial: imperial)}';
  }

  Widget _tapTarget(
    _TimelineEvent event,
    String label,
    bool selected,
    Widget child,
  ) {
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap == null ? null : () => onTap!(event.entry),
        onLongPress: onEdit == null
            ? null
            : () => onEdit!(event.category, event.entry),
        child: child,
      ),
    );
  }

  /// 夜间 = 18:00–次日 06:00，按 24 小时窗口裁出所有落在其中的夜段。
  List<(int, int)> _nightSpans(
    DateTime start,
    int dayStartMs,
    int dayEndMs,
  ) {
    final midnight = DateTime(start.year, start.month, start.day);
    final out = <(int, int)>[];
    for (var off = -1; off <= 1; off++) {
      final nightStart = midnight
          .add(Duration(days: off, hours: 18))
          .millisecondsSinceEpoch;
      final nightEnd = nightStart + const Duration(hours: 12).inMilliseconds;
      final s = math.max(nightStart, dayStartMs);
      final e = math.min(nightEnd, dayEndMs);
      if (e > s) out.add((s, e));
    }
    return out;
  }

  Widget _hourHeader(AppTokens t, double width, DateTime start) {
    const labelWidth = 24.0;
    const height = 22.0;
    String hourText(int hour) => hour.toString().padLeft(2, '0');
    int indexOf(int hour) {
      var diff = (hour - start.hour) % 24;
      if (diff < 0) diff += 24;
      return diff ~/ 2;
    }

    return SizedBox(
      height: height,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          for (var i = 0; i < 12; i++)
            Positioned(
              left: (width * i / 12 - labelWidth / 2)
                  .clamp(0.0, math.max(0.0, width - labelWidth))
                  .toDouble(),
              top: 10,
              child: SizedBox(
                width: labelWidth,
                child: Text(
                  hourText((start.hour + 2 * i) % 24),
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  softWrap: false,
                  style: YayaText.mono(t, 9, color: t.muted),
                ),
              ),
            ),
          _marker(t, width, indexOf(12), Icons.light_mode, t.sun),
          _marker(t, width, indexOf(22), Icons.nightlight_round, t.sleep),
        ],
      ),
    );
  }

  Widget _marker(
    AppTokens t,
    double width,
    int index,
    IconData icon,
    Color color,
  ) {
    final x = width * index / 12;
    return Positioned(
      left: (x - 4.5).clamp(0.0, math.max(0.0, width - 9)).toDouble(),
      top: 0,
      child: Icon(icon, size: 9, color: color.withValues(alpha: 0.85)),
    );
  }
}

class _TimelineEvent {
  _TimelineEvent({
    required this.entry,
    required this.category,
    required this.startMs,
    required this.endMs,
    required this.isSpan,
  });

  final Entry entry;
  final String category;
  final int startMs;
  final int endMs;
  final bool isSpan;
  int lane = 0;

  /// 把一条记录换算到当天窗口内。跨窗口的时段裁到窗口边界，完全在窗口外的丢弃。
  static _TimelineEvent? from(
    Entry e,
    String category,
    int dayStartMs,
    int dayEndMs,
  ) {
    var start = e.startTs;
    var end = e.endTs;
    final minutes = _minutesOf(e, category);

    if (start == null && end == null) {
      if (minutes >= 3) {
        end = e.ts;
        start = e.ts - (minutes * 60000).round();
      } else {
        start = e.ts;
        end = e.ts;
      }
    }
    start ??= e.ts - (minutes > 0 ? (minutes * 60000).round() : 0);
    end ??= e.ts;
    var s = start;
    var en = end;
    if (en < s) {
      final swap = s;
      s = en;
      en = swap;
    }
    final span = en - s >= 3 * 60000;
    if (!span) en = s + 1;

    if (en <= dayStartMs || s >= dayEndMs) return null;
    final clampedStart = math.max(s, dayStartMs);
    final clampedEnd = math.min(en, dayEndMs);
    if (clampedEnd <= clampedStart) return null;

    return _TimelineEvent(
      entry: e,
      category: category,
      startMs: clampedStart,
      endMs: clampedEnd,
      isSpan: span && clampedEnd > clampedStart,
    );
  }

  static int _minutesOf(Entry e, String category) {
    final duration = e.durationMin;
    if (duration != null && duration > 0) return duration;
    if (category == 'sleep' ||
        category == 'sun' ||
        (category == 'milk' && e.typeKind == 'breast')) {
      return e.amount.round();
    }
    return 0;
  }
}

/// 贪心分道：每条记录占一个最短可见宽度，重叠的往上/往下错层。
/// 超过 [maxLanes] 时压到最早空出来的一层，宁可轻微重叠也不无限长高。
int _assignLanes(
  List<_TimelineEvent> events,
  int minSpanMs, {
  int maxLanes = 8,
}) {
  final ends = <int>[];
  for (final e in events) {
    final visualEnd = math.max(e.endMs, e.startMs + minSpanMs);
    var lane = -1;
    for (var i = 0; i < ends.length; i++) {
      if (ends[i] <= e.startMs) {
        lane = i;
        break;
      }
    }
    if (lane < 0) {
      if (ends.length < maxLanes) {
        lane = ends.length;
        ends.add(visualEnd);
      } else {
        var best = 0;
        for (var i = 1; i < ends.length; i++) {
          if (ends[i] < ends[best]) best = i;
        }
        lane = best;
        ends[best] = math.max(ends[best], visualEnd);
      }
    } else {
      ends[lane] = math.max(ends[lane], visualEnd);
    }
    e.lane = lane;
  }
  return ends.length;
}

IconData _iconOf(String category) => switch (category) {
  'milk' => Icons.local_drink,
  'diaper' => Icons.water_drop,
  'water' => Icons.emoji_food_beverage,
  'sun' => Icons.wb_sunny,
  'sleep' => Icons.bedtime,
  'vax' => Icons.vaccines,
  'temp' => Icons.thermostat,
  'measure' => Icons.straighten,
  'med' => Icons.medication,
  'care' => Icons.bathtub,
  'tooth' => Icons.sentiment_satisfied_alt,
  _ => Icons.edit_note,
};
