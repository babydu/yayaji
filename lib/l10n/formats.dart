/// 日期、时间、数字与单位的本地化格式。
///
/// 简体中文的每一处输出都与改造前逐字一致，避免既有 golden 与文案回归；
/// 繁体中文只在用字上做转换；英文使用 intl 的英文格式（月名、星期、
/// 12 小时制）。数值本身不做千分位改写，避免与历史分享图、备份文本产生
/// 不必要的差异。
library;

import '../core/time/day_window.dart';
import 'app_lang.dart';
import 'tr.dart';

bool get _en => kAppLang == AppLang.en;
bool get _tw => kAppLang == AppLang.zhTw;

const _monthsShort = [
  'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
  'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
];

const _monthsFull = [
  'January', 'February', 'March', 'April', 'May', 'June',
  'July', 'August', 'September', 'October', 'November', 'December',
];

/// 3 月 18 日 / Mar 18
String fmtMonthDay(DateTime d) =>
    _en ? '${_monthsShort[d.month - 1]} ${d.day}' : '${d.month} 月 ${d.day} 日';

/// 3月18日（表单按钮的紧凑写法）/ Mar 18
String fmtMonthDayCompact(DateTime d) =>
    _en ? '${_monthsShort[d.month - 1]} ${d.day}' : '${d.month}月${d.day}日';

/// 2026 年 11 月 30 日 / November 30, 2026
String fmtFullDate(DateTime d) => _en
    ? '${_monthsFull[d.month - 1]} ${d.day}, ${d.year}'
    : '${d.year} 年 ${d.month} 月 ${d.day} 日';

/// 周一 / Mon
String fmtWeekday(DateTime d) {
  if (_en) {
    const en = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    return en[d.weekday - 1];
  }
  const zh = ['周一', '周二', '周三', '周四', '周五', '周六', '周日'];
  const tw = ['週一', '週二', '週三', '週四', '週五', '週六', '週日'];
  final names = _tw ? tw : zh;
  return names[d.weekday - 1];
}

String fmtClock(DateTime d) => clockOf(d);

/// 时长：2 小时 5 分 / 2 hr 5 min / 2 小時 5 分
String fmtDuration(int? minutes) => durationText(minutes);

/// 次数：3 次 / 3 times
String fmtCount(int n) => trn(n, '1 次', '{n} 次');

/// 剂次：第 2 剂 / Dose 2
String fmtDose(int n) => tr('第 {n} 剂', {'n': n});

/// 测量项数：2 项 / 2 items
String fmtItemCount(int n) => trn(n, '1 项', '{n} 项');

/// 第 123 天 / Day 123
String fmtAgeDays(int n) => tr('第 {n} 天', {'n': n});

/// 6–12 月龄 / 6–12 months
String fmtMonthRange(num from, num to) =>
    tr('{from}–{to} 月龄', {'from': from, 'to': to});

/// 8 月龄 / 8 months
String fmtMonths(num n) => tr('{n} 月龄', {'n': n});

/// 单位名。中文单位原样，英文换成对应缩写 / 单词。
String fmtUnit(String unit) {
  if (!_en) return unit;
  switch (unit) {
    case '分':
      return 'min';
    case '次':
      return 'times';
    case '袋':
      return 'sachet';
    case '天':
      return 'd';
    case '小时':
      return 'hr';
  }
  return unit;
}

/// 亲喂侧别：左 / 右 / 双侧
String fmtSide(String side) {
  if (!_en) {
    return _tw && side == '双侧' ? '雙側' : side;
  }
  switch (side) {
    case '左':
      return 'L';
    case '右':
      return 'R';
    case '双侧':
      return 'both';
  }
  return side;
}
