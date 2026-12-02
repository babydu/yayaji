import '../../l10n/app_lang.dart';
import '../../l10n/formats.dart';
import '../../l10n/tr.dart';
import '../time/day_window.dart';

/// 统计区间：固定预设 + 自定义，统一按育儿日 key 计算。
enum StatRangeKind { d7, d30, thisMonth, lastMonth, custom }

class StatRange {
  const StatRange({
    required this.kind,
    required this.fromKey,
    required this.toKey,
  });

  final StatRangeKind kind;
  final String fromKey;
  final String toKey;

  /// 区间跨度上限：一年，避免自定义区间把整库都拉进内存。
  static const int maxSpanDays = 366;

  /// 超过这个天数就不按天画图，改按周汇总。
  static const int weeklyThreshold = 45;

  String get key => '$fromKey|$toKey';

  int get days =>
      (parseDayKey(toKey)!.difference(parseDayKey(fromKey)!).inDays) + 1;

  bool get weekly => days > weeklyThreshold;

  String get label => switch (kind) {
    StatRangeKind.d7 => tr('近 7 天'),
    StatRangeKind.d30 => tr('近 30 天'),
    StatRangeKind.thisMonth => tr('本月'),
    StatRangeKind.lastMonth => tr('上月'),
    StatRangeKind.custom => tr('自定义区间'),
  };

  String get spanText => tr('{from} – {to}', {
    'from': _spanDay(fromKey),
    'to': _spanDay(toKey),
  });

  static String _spanDay(String key) {
    if (kAppLang == AppLang.en) {
      final d = parseDayKey(key);
      if (d != null) return fmtMonthDayCompact(d);
    }
    return shortDay(key);
  }

  /// 从旧到新的每一天。
  List<String> dayKeys() => [
    for (var i = 0; i < days; i++) shiftDayKey(fromKey, i),
  ];

  /// 区间是否已经被近 30 天缓存覆盖，覆盖时不必再查库。
  bool withinRecentMonth(String todayKey) =>
      fromKey.compareTo(shiftDayKey(todayKey, -29)) >= 0 &&
      toKey.compareTo(todayKey) <= 0;

  factory StatRange.preset(StatRangeKind kind, {required String todayKey}) {
    final today = parseDayKey(todayKey)!;
    switch (kind) {
      case StatRangeKind.d7:
        return StatRange(
          kind: kind,
          fromKey: shiftDayKey(todayKey, -6),
          toKey: todayKey,
        );
      case StatRangeKind.d30:
        return StatRange(
          kind: kind,
          fromKey: shiftDayKey(todayKey, -29),
          toKey: todayKey,
        );
      case StatRangeKind.thisMonth:
        return StatRange(
          kind: kind,
          fromKey: calendarKey(DateTime(today.year, today.month, 1)),
          toKey: todayKey,
        );
      case StatRangeKind.lastMonth:
        final firstThisMonth = DateTime(today.year, today.month, 1);
        final lastPrev = firstThisMonth.subtract(const Duration(days: 1));
        return StatRange(
          kind: kind,
          fromKey: calendarKey(DateTime(lastPrev.year, lastPrev.month, 1)),
          toKey: calendarKey(lastPrev),
        );
      case StatRangeKind.custom:
        return StatRange(
          kind: kind,
          fromKey: shiftDayKey(todayKey, -6),
          toKey: todayKey,
        );
    }
  }

  /// 自定义区间：不能晚于今天；跨度最多 [maxSpanDays]，超出时截取最近一段。
  factory StatRange.custom(
    String fromKey,
    String toKey, {
    required String todayKey,
  }) {
    var from = fromKey;
    var to = toKey;
    if (from.compareTo(to) > 0) {
      final swap = from;
      from = to;
      to = swap;
    }
    if (to.compareTo(todayKey) > 0) to = todayKey;
    if (from.compareTo(to) > 0) from = to;
    final span =
        (parseDayKey(to)!.difference(parseDayKey(from)!).inDays) + 1;
    if (span > maxSpanDays) from = shiftDayKey(to, -(maxSpanDays - 1));
    return StatRange(
      kind: StatRangeKind.custom,
      fromKey: from,
      toKey: to,
    );
  }
}

/// 周汇总的一格：7 天合计（最后不足 7 天也单独成格）。
class WeekBucket {
  const WeekBucket({
    required this.label,
    required this.value,
    required this.dayCount,
  });

  final String label;
  final double value;
  final int dayCount;
}

/// 把按日数值按 7 天分组求和，自定义长区间画图用。
List<WeekBucket> weeklySumBuckets(List<String> days, List<double> values) {
  assert(days.length == values.length);
  final out = <WeekBucket>[];
  for (var i = 0; i < days.length; i += 7) {
    final end = i + 7 > days.length ? days.length : i + 7;
    var sum = 0.0;
    for (var j = i; j < end; j++) {
      sum += values[j];
    }
    out.add(
      WeekBucket(
        label: '${shortDay(days[i])}–${shortDay(days[end - 1])}',
        value: sum,
        dayCount: end - i,
      ),
    );
  }
  return out;
}

String shortDay(String key) {
  final d = parseDayKey(key);
  return d == null ? key : '${d.month}/${d.day}';
}
