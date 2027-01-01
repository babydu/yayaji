/// 桌面「年龄 / 纪念节点」小部件的纯日期计算。
///
/// 口径：
/// - 满月按自然月对日（1月31日 → 2月28/29日，月末自动收敛）；
/// - 百天按出生第 100 天（出生日为第 1 天）；
/// - 周岁按公历生日对日；节点当天显示「就在今天」（daysLeft = 0）。
library;

import '../time/day_window.dart';

class WidgetMilestone {
  const WidgetMilestone({
    required this.labelKey,
    required this.date,
    required this.daysLeft,
    this.labelArgs = const {},
  });

  /// 简体中文词典键（如「满月」「{n} 周岁」）。
  final String labelKey;
  final Map<String, Object?> labelArgs;
  final DateTime date;

  /// 距节点还有多少天；0 表示今天就是节点。
  final int daysLeft;
}

DateTime _addCalendarMonths(DateTime base, int months) {
  final totalMonths = (base.month - 1) + months;
  final year = base.year + (totalMonths ~/ 12);
  final month = (totalMonths % 12) + 1;
  // 次月 0 号即当月最后一天，避免 1/31 + 1 月溢出成 3/2。
  final lastDay = DateTime(year, month + 1, 0).day;
  final day = base.day > lastDay ? lastDay : base.day;
  return DateTime(year, month, day);
}

/// 计算 [now] 当天及之后最近的一个纪念节点；生日为空或非法时返回 null。
WidgetMilestone? nextWidgetMilestone(String birthKey, DateTime now) {
  final birth = parseDayKey(birthKey);
  if (birth == null) return null;
  final b = DateTime(birth.year, birth.month, birth.day);
  final today = DateTime(now.year, now.month, now.day);

  final candidates =
      <({String labelKey, Map<String, Object?> args, DateTime date})>[
        (labelKey: '满月', args: const {}, date: _addCalendarMonths(b, 1)),
        (labelKey: '百天', args: const {}, date: b.add(const Duration(days: 99))),
        (
          labelKey: '周岁',
          args: const {},
          date: DateTime(b.year + 1, b.month, b.day),
        ),
        for (var n = 2; n <= 18; n++)
          (
            labelKey: '{n} 周岁',
            args: {'n': n},
            date: DateTime(b.year + n, b.month, b.day),
          ),
      ];

  ({String labelKey, Map<String, Object?> args, DateTime date})? best;
  var bestDays = 1 << 30;
  for (final item in candidates) {
    final days = DateTime(
      item.date.year,
      item.date.month,
      item.date.day,
    ).difference(today).inDays;
    if (days < 0 || days >= bestDays) continue;
    best = item;
    bestDays = days;
  }
  if (best == null) return null;
  return WidgetMilestone(
    labelKey: best.labelKey,
    labelArgs: best.args,
    date: best.date,
    daysLeft: bestDays,
  );
}
