import '../../core/time/day_window.dart';
import '../../data/categories.dart';
import '../../data/dao/last_used_dao.dart';
import '../../data/models/entry.dart';
import '../../l10n/tr.dart';

/// 时段记录的校验结果。规则照搬 Web 版 spanInfoOf：
/// 结束日期早于开始日期 → 报错；同一天结束 ≤ 开始 → 自动顺延到第二天；
/// 单段超过 24 小时、结束晚于现在 → 报错。
class SpanCheck {
  const SpanCheck({
    required this.ok,
    this.reason = '',
    this.startTs,
    this.endTs,
    this.minutes = 0,
    this.cross = false,
  });

  final bool ok;
  final String reason;
  final int? startTs;
  final int? endTs;
  final int minutes;
  final bool cross;
}

const _dayMs = 86400000;

SpanCheck checkSpan({
  required DateTime start,
  required DateTime end,
  required DateTime now,
}) {
  final startDay = DateTime(start.year, start.month, start.day);
  final endDay = DateTime(end.year, end.month, end.day);
  if (endDay.isBefore(startDay)) {
    return const SpanCheck(ok: false, reason: 'order');
  }
  var endTs = end.millisecondsSinceEpoch;
  if (endTs <= start.millisecondsSinceEpoch) endTs += _dayMs;
  final minutes = ((endTs - start.millisecondsSinceEpoch) / 60000).round();
  if (minutes > 1440) {
    return const SpanCheck(ok: false, reason: 'max');
  }
  if (endTs > now.millisecondsSinceEpoch + 60000) {
    return const SpanCheck(ok: false, reason: 'future');
  }
  final startDate = DateTime.fromMillisecondsSinceEpoch(start.millisecondsSinceEpoch);
  final endDate = DateTime.fromMillisecondsSinceEpoch(endTs);
  final cross = startDate.year != endDate.year ||
      startDate.month != endDate.month ||
      startDate.day != endDate.day;
  return SpanCheck(
    ok: true,
    startTs: start.millisecondsSinceEpoch,
    endTs: endTs,
    minutes: minutes,
    cross: cross,
  );
}

String spanErrorText(String reason) {
  switch (reason) {
    case 'empty':
      return tr('请填写完整的开始/结束日期与时刻');
    case 'order':
      return tr('结束时间早于开始时间，请检查日期');
    case 'max':
      return tr('单段时长不能超过 24 小时，请检查起止日期');
    case 'future':
      return tr('结束时间不能晚于现在');
  }
  return tr('时间填写有误');
}

/// 是否按英制展示这个类型：只有允许换算的 ml 才走 fl oz。
/// 辅食这类只按数值聚合的类型必须保持原样，不能换成英制。
bool qtyImperial(EntryType t, bool imperial) =>
    t.convertImperial && t.unit == 'ml' && imperial;

/// 数量输入单位：ml 在英制下显示为 fl oz，落库仍按 ml。
String qtyUnitOf(EntryType t, bool imperial) =>
    qtyImperial(t, imperial) ? 'fl oz' : t.unit;

double qtyDisplay(EntryType t, double metric, bool imperial) =>
    qtyImperial(t, imperial) ? metric / mlPerFlOz : metric;

double qtyToMetric(EntryType t, double shown, bool imperial) =>
    qtyImperial(t, imperial) ? shown * mlPerFlOz : shown;

double qtyMinDisplay(EntryType t, bool imperial) =>
    qtyImperial(t, imperial) ? t.min / mlPerFlOz : t.min;

double qtyMaxDisplay(EntryType t, bool imperial) =>
    qtyImperial(t, imperial) ? t.max / mlPerFlOz : t.max;

double qtyStepDisplay(EntryType t, bool imperial) =>
    qtyImperial(t, imperial) ? 0.5 : t.step;

/// 用量输入框的小数位：英制 ml 固定 1 位，其余按类型定义。
int qtyDecimals(EntryType t, bool imperial) =>
    qtyImperial(t, imperial) ? 1 : t.decimals;

/// 亲喂的 side / leftSec / rightSec：按类型拆分分钟数。
/// 编辑时若原秒数与新时长相差 ≤60 秒，保留原秒数（与旧版 applyBreastMeta 一致）。
({String side, int leftSec, int rightSec}) breastMeta({
  required String typeValue,
  required int minutes,
  Entry? old,
}) {
  final secs = (minutes < 1 ? 1 : minutes) * 60;
  if (old != null &&
      old.side.isNotEmpty &&
      ((old.leftSec + old.rightSec) - secs).abs() <= 60) {
    return (side: old.side, leftSec: old.leftSec, rightSec: old.rightSec);
  }
  switch (typeValue) {
    case '母乳左':
      return (side: '左', leftSec: secs, rightSec: 0);
    case '母乳右':
      return (side: '右', leftSec: 0, rightSec: secs);
  }
  final half = secs ~/ 2;
  return (side: '双侧', leftSec: half, rightSec: secs - half);
}

/// 快记：按上次用量 / 类型默认值直接生成一条待写库的记录。
/// 时段类（日晒、亲喂、抚触）以「刚刚结束的一段」处理：结束=现在，时长沿用上次。
Entry buildQuickEntry({
  required CategoryDef def,
  required EntryType type,
  required String babyId,
  required String id,
  required DateTime now,
  required LastUsed? last,
  required String operator,
  Map<String, List<String>> customOptions = const {},
}) {
  final sameType = last != null && last.type == type.value;
  final amount = sameType && last.amount >= type.min && last.amount <= type.max
      ? last.amount
      : type.amount;

  final isSpan = def.isSpanType(type);
  final nowMs = now.millisecondsSinceEpoch;
  final spanMin = amount.round().clamp(1, 1440);
  final startMs = nowMs - spanMin * 60000;

  // 快记沿用上次的属性（与旧版一致：上次选中过的、当前类型可见的都带上）。
  final carried = <String, String>{};
  if (last != null && last.type == type.value && last.attrs.isNotEmpty) {
    final allowed = <String>{};
    for (final group in attrDefsOf(def)) {
      if (!group.visibleFor(type)) continue;
      allowed.addAll(group.options);
      if (group.exclusive.isNotEmpty) allowed.add(group.exclusive);
      allowed.addAll(customOptions[group.id] ?? const []);
    }
    last.attrs.forEach((key, value) {
      if (allowed.contains(key)) carried[key] = value;
    });
  }

  return Entry(
    id: id,
    babyId: babyId,
    category: def.customId.isEmpty ? def.key : 'custom',
    customCategoryId: def.customId,
    type: def.customId.isEmpty ? type.value : def.label,
    typeKind: def.customId.isEmpty ? type.kind : 'custom',
    amount: isSpan ? spanMin.toDouble() : (type.hasQty ? amount : 0),
    unit: type.unit,
    ts: nowMs,
    dayKey: parentingDayKey(now),
    startTs: isSpan ? startMs : null,
    endTs: isSpan ? nowMs : null,
    durationMin: isSpan ? spanMin : null,
    heightCm: null,
    weightKg: null,
    headCm: null,
    note: '',
    operator: operator,
    createdAt: nowMs,
    updatedAt: nowMs,
    attrs: carried,
  );
}

/// 时段起止的默认值：上次时长，没有历史时退回类型默认（不短于 5 分钟）。
({DateTime start, DateTime end}) defaultSpan(
  EntryType type,
  DateTime now,
  LastUsed? last,
) {
  final remembered = last != null && last.type == type.value ? last.amount : 0;
  final minutes = remembered > 0
      ? remembered.round().clamp(1, 1440)
      : (type.amount > 0 ? type.amount.round().clamp(5, 1440) : 60);
  return (
    start: now.subtract(Duration(minutes: minutes)),
    end: now,
  );
}
