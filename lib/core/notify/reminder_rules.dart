import 'dart:math' as math;

import '../../data/models/entry.dart';
import '../../l10n/tr.dart';
import '../health/health_rules.dart';
import '../time/day_window.dart';

/// 夜间静默：22:00–次日 06:00（可在设置里改，这里只管判断）。
bool inQuietHours(
  DateTime now, {
  required int startHour,
  required int endHour,
}) {
  final hour = now.hour;
  if (startHour == endHour) return false;
  if (startHour < endHour) return hour >= startHour && hour < endHour;
  return hour >= startHour || hour < endHour;
}

/// 静默时段展示文案，如「22:00 – 06:00」。
String quietRangeText(int startHour, int endHour) =>
    '${startHour.toString().padLeft(2, '0')}:00 – '
    '${endHour.toString().padLeft(2, '0')}:00';

/// 喂养间隔：与旧版一致，两顿奶之间 150 分钟。
const int kFeedGapMinutes = 150;

class FeedReminder {
  const FeedReminder({required this.title, required this.body, required this.dueTs});

  final String title;
  final String body;
  final int dueTs;
}

/// 到了该喂奶的时间窗才提醒：
/// 提前 [leadMinutes] 分钟开始，超过期望时间 20 分钟后不再补推。
FeedReminder? feedReminderFor({
  required Entry lastMilk,
  required DateTime now,
  int leadMinutes = 10,
}) {
  final due = lastMilk.ts + kFeedGapMinutes * 60000;
  final nowMs = now.millisecondsSinceEpoch;
  if (nowMs < due - leadMinutes * 60000) return null;
  if (nowMs > due + 20 * 60000) return null;
  final waited = math.max(0, (nowMs - lastMilk.ts) ~/ 60000);
  final lastClock = clockOf(lastMilk.dateTime);
  final dueClock = clockOf(DateTime.fromMillisecondsSinceEpoch(due));
  return FeedReminder(
    title: tr('该喂奶了'),
    body: tr('上次 {last} · 需要时 {due} · 已等 {waited}', {
      'last': lastClock,
      'due': dueClock,
      'waited': _minutesText(waited),
    }),
    dueTs: due,
  );
}

/// 用药提醒：每天 20:00 后，若「常规补剂」今天还没记，提醒一次。
bool medReminderDue({
  required DateTime now,
  required bool hasRoutineHistory,
  required bool hasRoutineToday,
  int remindHour = 20,
}) {
  return hasRoutineHistory && !hasRoutineToday && now.hour >= remindHour;
}

/// 疫苗提醒：最近一针进入提前提醒范围才推，且统一等到 08:00 之后。
bool vaxReminderDue({
  required VaxPlan plan,
  required int leadDays,
  required DateTime now,
}) {
  final item = plan.next;
  if (item == null) return false;
  if (item.dueDays > leadDays) return false;
  return now.hour >= 8;
}

String vaxReminderBody({
  required String babyName,
  required VaxItem item,
}) {
  final status = item.dueDays < 0
      ? tr('已逾期 {n} 天', {'n': -item.dueDays})
      : item.dueDays == 0
      ? tr('今天应种')
      : tr('还有 {n} 天应种', {'n': item.dueDays});
  final name = item.name.isEmpty ? tr('疫苗') : item.name;
  return tr('「{name}」{vax} 第 {dose} 剂 · {status} · 提醒日 {date}', {
    'name': babyName,
    'vax': name,
    'dose': item.dose,
    'status': status,
    'date': item.reminderDate,
  });
}

String _minutesText(int minutes) {
  if (minutes < 60) return tr('{n} 分钟', {'n': minutes});
  final h = minutes ~/ 60;
  final m = minutes % 60;
  return m == 0
      ? tr('{n} 小时', {'n': h})
      : tr('{h} 小时 {m} 分', {'h': h, 'm': m});
}
