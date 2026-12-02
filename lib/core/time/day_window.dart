/// 育儿日规则：默认每天 06:00 换日，可在设置里改（如 05:00）。
///
/// 与 Web 版 `js/time.js` 一致：把时间戳往前推「换日偏移」再取日历日，
/// 跨夜时段记录按结束时刻归属，统计只用绝对时间戳。
library;

import '../../l10n/app_lang.dart';
import '../../l10n/tr.dart';

/// 默认换日时间：06:00。
const int kDefaultDayStartMinutes = 6 * 60;

/// 当前换日偏移（分钟，0–1439）。由 AppState 在加载设置后写入。
int _dayStartMinutes = kDefaultDayStartMinutes;

int get dayStartMinutes => _dayStartMinutes;

/// 从 settings 字符串解析换日时间，非法值回落到 06:00。
int dayStartMinutesOf(String? raw) {
  final v = int.tryParse(raw ?? '');
  if (v == null || v < 0 || v >= 24 * 60) return kDefaultDayStartMinutes;
  return v;
}

void setDayStartMinutes(int minutes) {
  _dayStartMinutes = (minutes < 0 || minutes >= 24 * 60)
      ? kDefaultDayStartMinutes
      : minutes;
}

String _pad2(int n) => n.toString().padLeft(2, '0');

/// 日历日 key：yyyy-MM-dd
String calendarKey(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${_pad2(d.month)}-${_pad2(d.day)}';

/// 育儿日 key：把时间戳前移换日偏移后取日历日。
String parentingDayKey(DateTime ts) =>
    calendarKey(ts.subtract(Duration(minutes: _dayStartMinutes)));

DateTime? parseDayKey(String? key) {
  if (key == null || key.length != 10) return null;
  final parts = key.split('-');
  if (parts.length != 3) return null;
  final y = int.tryParse(parts[0]);
  final m = int.tryParse(parts[1]);
  final d = int.tryParse(parts[2]);
  if (y == null || m == null || d == null) return null;
  return DateTime(y, m, d);
}

/// 某个育儿日的起点（当天换日时刻）。
DateTime dayStartOf(String dayKey) {
  final d = parseDayKey(dayKey);
  if (d == null) throw ArgumentError('非法育儿日 key: $dayKey');
  return DateTime(d.year, d.month, d.day).add(
    Duration(minutes: _dayStartMinutes),
  );
}

String shiftDayKey(String dayKey, int days) {
  final start = dayStartOf(dayKey).add(Duration(days: days));
  return calendarKey(start);
}

/// 最近 [count] 个育儿日（含今天），从旧到新。
List<String> recentDayKeys(int count, {DateTime? now}) {
  final today = parentingDayKey(now ?? DateTime.now());
  return List<String>.generate(count, (i) => shiftDayKey(today, i - (count - 1)));
}

/// 时刻。简体 / 繁体用 24 小时制，英文用 12 小时制 + AM/PM。
String clockOf(DateTime ts) {
  if (kAppLang == AppLang.en) {
    final h12 = ts.hour % 12 == 0 ? 12 : ts.hour % 12;
    final suffix = ts.hour < 12 ? 'AM' : 'PM';
    return '$h12:${_pad2(ts.minute)} $suffix';
  }
  return '${_pad2(ts.hour)}:${_pad2(ts.minute)}';
}

int ageDaysOf(String birth, {DateTime? now}) {
  final b = parseDayKey(birth);
  if (b == null) return 0;
  final n = now ?? DateTime.now();
  final today = DateTime(n.year, n.month, n.day);
  final diff = today.difference(b).inDays;
  return diff < 0 ? 0 : diff;
}

String durationText(int? minutes) {
  if (minutes == null) return '—';
  final en = kAppLang == AppLang.en;
  final tw = kAppLang == AppLang.zhTw;
  final total = minutes < 0 ? 0 : minutes;
  final days = total ~/ 1440;
  final rest = total % 1440;
  final h = rest ~/ 60;
  final m = rest % 60;
  final parts = <String>[];
  if (days > 0) parts.add(en ? '$days d' : '$days 天');
  if (h > 0) parts.add(en ? '$h hr' : (tw ? '$h 小時' : '$h 小时'));
  if (m > 0 && days == 0) parts.add(en ? '$m min' : '$m 分');
  if (parts.isEmpty) parts.add(en ? '0 min' : '0 分');
  return parts.join(' ');
}

/// 去掉多余小数位：18.0 -> 18，37.60 -> 37.6
String trimNumber(num value, {int decimals = 1}) {
  var text = value.toStringAsFixed(decimals);
  if (text.contains('.')) {
    text = text.replaceFirst(RegExp(r'0+$'), '');
    text = text.replaceFirst(RegExp(r'\.$'), '');
  }
  return text;
}

const double mlPerFlOz = 29.5735;
