import 'dart:convert';

/// 自定义提醒的触发方式。
enum ReminderTrigger {
  /// 距上次同类记录 N 分钟后提醒。
  interval,

  /// 每天固定时刻提醒；当天已有同类记录则跳过。
  daily,
}

/// 一条自定义提醒。只存在 settings 的 JSON 里，不新建表。
class CustomReminder {
  const CustomReminder({
    required this.id,
    required this.category,
    this.type = '',
    this.trigger = ReminderTrigger.interval,
    this.intervalMinutes = 150,
    this.hour = 20,
    this.minute = 0,
    this.weekdays = const <int>{},
    this.enabled = true,
  });

  final String id;

  /// 内置类别 key，或 `custom:<自定义类别 id>`。
  final String category;

  /// 只提醒某个类型；空串表示该类别全部类型。
  final String type;

  final ReminderTrigger trigger;
  final int intervalMinutes;
  final int hour;
  final int minute;

  /// 重复的星期（DateTime.weekday，1=周一…7=周日）；空集表示每天。
  final Set<int> weekdays;

  final bool enabled;

  bool get isCustomCategory => category.startsWith('custom:');
  String get builtinCategory => isCustomCategory ? 'custom' : category;
  String get customCategoryId =>
      isCustomCategory ? category.substring(7) : '';

  /// 这一天是否允许触发。
  bool activeOn(DateTime day) =>
      weekdays.isEmpty || weekdays.contains(day.weekday);

  CustomReminder copyWith({
    String? category,
    String? type,
    ReminderTrigger? trigger,
    int? intervalMinutes,
    int? hour,
    int? minute,
    Set<int>? weekdays,
    bool? enabled,
  }) {
    return CustomReminder(
      id: id,
      category: category ?? this.category,
      type: type ?? this.type,
      trigger: trigger ?? this.trigger,
      intervalMinutes: intervalMinutes ?? this.intervalMinutes,
      hour: hour ?? this.hour,
      minute: minute ?? this.minute,
      weekdays: weekdays ?? this.weekdays,
      enabled: enabled ?? this.enabled,
    );
  }

  Map<String, Object?> toJson() => {
    'id': id,
    'category': category,
    'type': type,
    'trigger': trigger.name,
    'intervalMinutes': intervalMinutes,
    'hour': hour,
    'minute': minute,
    'weekdays': (weekdays.toList()..sort()),
    'enabled': enabled,
  };

  factory CustomReminder.fromJson(Map<String, Object?> json) {
    final rawWeekdays = json['weekdays'];
    final days = <int>{};
    if (rawWeekdays is List) {
      for (final v in rawWeekdays) {
        final day = v is int ? v : int.tryParse('$v');
        if (day != null && day >= 1 && day <= 7) days.add(day);
      }
    }
    final hour = (json['hour'] as num?)?.toInt() ?? 20;
    final minute = (json['minute'] as num?)?.toInt() ?? 0;
    final interval = (json['intervalMinutes'] as num?)?.toInt() ?? 150;
    return CustomReminder(
      id: '${json['id'] ?? ''}',
      category: '${json['category'] ?? 'milk'}',
      type: '${json['type'] ?? ''}',
      trigger: json['trigger'] == ReminderTrigger.daily.name
          ? ReminderTrigger.daily
          : ReminderTrigger.interval,
      intervalMinutes: interval < 15 ? 15 : interval,
      hour: hour.clamp(0, 23),
      minute: minute.clamp(0, 59),
      weekdays: days,
      enabled: json['enabled'] != false,
    );
  }

  /// 读取设置里的 JSON 数组；坏数据整段忽略，不让设置页打不开。
  static List<CustomReminder> decodeList(String raw) {
    if (raw.trim().isEmpty) return const [];
    try {
      final data = jsonDecode(raw);
      if (data is! List) return const [];
      final out = <CustomReminder>[];
      for (final item in data) {
        if (item is! Map) continue;
        final reminder = CustomReminder.fromJson(
          item.map((k, v) => MapEntry('$k', v)),
        );
        if (reminder.id.isEmpty) continue;
        out.add(reminder);
      }
      return out;
    } catch (_) {
      return const [];
    }
  }

  static String encodeList(List<CustomReminder> rules) =>
      jsonEncode([for (final r in rules) r.toJson()]);
}
