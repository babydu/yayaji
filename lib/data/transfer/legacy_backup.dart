/// 旧版 WebView 0.7.2（store.js v5）备份的读取与转换。
///
/// 这一层只做「校验 + 迁移 + 字段映射」，不碰数据库、不碰文件系统，
/// 因此可以单独测试：给一份旧版导出的 JSON，拿到可直接写入的模型列表。
///
/// 与旧版一致的取舍：
/// - `bases` 是示例数据的天级基数，统计里不再叠加，读取后直接忽略；
/// - 非法条目按旧版 `isEntryValid` 的口径过滤，不把坏数据带进新库；
/// - 低版本（v1–v4）缺少的字段在这里补默认值，旧字段不改写。
library;

import '../../core/health/health_rules.dart';
import '../../core/time/day_window.dart';
import '../../l10n/tr.dart';
import '../categories.dart';
import '../dao/last_used_dao.dart';
import '../models/baby.dart';
import '../models/custom_category.dart';
import '../models/entry.dart';
import '../models/family_member.dart';
import '../models/milestone.dart';

/// 旧版当前数据版本（store.js `VERSION`）。
const int kLegacyVersion = 5;

const Set<String> _builtinKeys = {
  'milk',
  'diaper',
  'water',
  'sun',
  'sleep',
  'vax',
  'temp',
  'measure',
  'med',
  'care',
};

final RegExp _customKeyRe = RegExp(r'^custom:[A-Za-z0-9_-]{2,24}$');
final RegExp _customIdRe = RegExp(r'^[A-Za-z0-9_-]{2,24}$');
final RegExp _dateRe = RegExp(r'^\d{4}-\d{2}-\d{2}$');
final RegExp _clockRe = RegExp(r'^\d{2}:\d{2}$');
final RegExp _idRe = RegExp(r'^[A-Za-z0-9_-]{2,24}$');

bool _isDateKey(String value) {
  if (!_dateRe.hasMatch(value)) return false;
  final parts = value.split('-').map(int.tryParse).toList();
  if (parts.length != 3 || parts.any((p) => p == null)) return false;
  final d = DateTime(parts[0]!, parts[1]!, parts[2]!);
  return d.year == parts[0] && d.month == parts[1] && d.day == parts[2];
}

String? _text(Object? value, {int max = 0}) {
  if (value is! String) return null;
  final trimmed = value.trim();
  if (trimmed.isEmpty) return null;
  return max > 0 && trimmed.length > max ? trimmed.substring(0, max) : trimmed;
}

int? _intOf(Object? value) {
  if (value is int) return value;
  if (value is double && value.isFinite) return value.round();
  if (value is String) return int.tryParse(value.trim());
  return null;
}

double? _numOf(Object? value) {
  if (value is num && value.isFinite) return value.toDouble();
  if (value is String) return double.tryParse(value.trim());
  return null;
}

bool _flagOf(Object? value) =>
    value == true || value == 1 || value == '1' || value == 'true';

/// 旧版备份解析结果：模型已经可以直接落库。
class LegacyBackup {
  LegacyBackup({
    required this.babies,
    required this.currentBabyId,
    required this.entries,
    required this.milestones,
    required this.customCategories,
    required this.familyMembers,
    required this.lastUsed,
    required this.settings,
    required this.avatarDataUrls,
    required this.sourceVersion,
    required this.skippedEntries,
    required this.skippedMilestones,
    required this.ignoredAttachmentRefs,
    required this.warnings,
  });

  final List<Baby> babies;
  final String currentBabyId;
  final List<Entry> entries;
  final List<Milestone> milestones;
  final List<CustomCategory> customCategories;
  final List<FamilyMember> familyMembers;

  /// babyId → bucket（如 `milk:breast`）→ 上次用量。
  final Map<String, Map<String, LastUsed>> lastUsed;

  /// 已映射成新库 settings 键值；只收本版认识的键。
  final Map<String, String> settings;

  /// babyId → `data:image/...;base64,...`，由调用方决定是否落成文件。
  final Map<String, String> avatarDataUrls;

  final int sourceVersion;
  final int skippedEntries;
  final int skippedMilestones;
  final int ignoredAttachmentRefs;
  final List<String> warnings;

  int get entryCount => entries.length;
}

/// 读取旧版备份。格式不对时抛 [FormatException]，不会留下半份数据。
LegacyBackup parseLegacyBackup(
  Map<String, Object?> raw, {
  DateTime? now,
}) {
  final clock = now ?? DateTime.now();
  final version = _intOf(raw['version']) ?? 1;
  if (version < 1) {
    throw FormatException(tr('文件版本号无法识别'));
  }
  if (version > kLegacyVersion) {
    throw FormatException(
      tr('文件来自更高版本（v{version}），请先升级应用', {'version': version}),
    );
  }
  final rawEntries = raw['entries'];
  if (rawEntries is! List) {
    throw FormatException(tr('文件缺少 entries 记录列表'));
  }

  final warnings = <String>[];
  final avatarDataUrls = <String, String>{};

  // ---- 宝宝档案：v4 之前只有单个 baby 对象 ----
  final rawBabies = <Map<Object?, Object?>>[];
  final listValue = raw['babies'];
  if (listValue is List) {
    for (final item in listValue) {
      if (item is Map) rawBabies.add(item);
    }
  }
  if (rawBabies.isEmpty && raw['baby'] is Map) {
    rawBabies.add(raw['baby'] as Map);
  }
  final babies = <Baby>[];
  final seenBabyIds = <String>{};
  // 与首页一致：最多 6 个宝宝档案。
  for (var i = 0; i < rawBabies.length && babies.length < 6; i++) {
    final item = rawBabies[i];
    var id = _text(item['id'], max: 24) ?? 'baby-${i + 1}';
    if (!_idRe.hasMatch(id) || seenBabyIds.contains(id)) {
      id = 'baby-${i + 1}';
    }
    if (seenBabyIds.contains(id)) continue;
    seenBabyIds.add(id);
    var birth = _text(item['birth']) ?? '';
    if (birth.isNotEmpty && !_isDateKey(birth)) birth = '';
    final color = _text(item['color']) ?? '';
    final avatar = item['avatar'];
    if (avatar is String &&
        avatar.startsWith('data:image/') &&
        avatar.contains(';base64,') &&
        avatar.length <= 200000) {
      avatarDataUrls[id] = avatar;
    }
    babies.add(
      Baby(
        id: id,
        name: _text(item['name'], max: 12) ?? tr('宝宝'),
        gender: item['gender'] == '男宝' ? '男宝' : '女宝',
        birth: birth,
        color: kBabyColors.contains(color) ? color : kBabyColors[0],
        sortOrder: babies.length,
      ),
    );
  }
  if (babies.isEmpty) {
    babies.add(
      Baby(
        id: 'baby-1',
        name: tr('宝宝'),
        gender: '女宝',
        birth: '',
        color: kBabyColors[0],
      ),
    );
  }
  final babyIds = {for (final b in babies) b.id};
  var currentBabyId = _text(raw['currentBabyId']) ?? '';
  if (!babyIds.contains(currentBabyId)) currentBabyId = babies.first.id;

  // ---- 自定义类别：先解析，记录校验要用 ----
  final customCategories = <CustomCategory>[];
  final customById = <String, CustomCategory>{};
  final rawCustom = raw['customCats'];
  if (rawCustom is List) {
    for (final item in rawCustom) {
      if (customCategories.length >= kMaxCustomCategories) break;
      if (item is! Map) continue;
      final id = _text(item['id'], max: 24) ?? '';
      if (!_customIdRe.hasMatch(id) || customById.containsKey(id)) continue;
      final label = _text(item['label'], max: 8) ?? '';
      if (label.isEmpty) continue;
      final measure = _measureOf(item);
      final md = customMeasureOf(measure);
      final unit = _text(item['unit'], max: 4) ?? md.unit;
      final step = _numOf(item['step']);
      final safeStep = (step != null && step > 0)
          ? (step > 100 ? 100.0 : step)
          : md.step;
      final rawMin = _numOf(item['min']);
      final minValue = rawMin != null && rawMin >= 0
          ? (rawMin > 9999 ? 9999.0 : rawMin)
          : 0.0;
      final rawMax = _numOf(item['max']);
      final maxValue = rawMax != null && rawMax > minValue
          ? (rawMax > 9999 ? 9999.0 : rawMax)
          : (md.max > minValue + 10 ? md.max : minValue + 10);
      final rawAmount = _numOf(item['amount']);
      final amount = rawAmount != null
          ? rawAmount.clamp(minValue, maxValue).toDouble()
          : (md.amount > maxValue ? maxValue : md.amount);
      final icon = _text(item['icon']) ?? '⭐';
      final color = _text(item['color']) ?? 'care';
      final custom = CustomCategory(
        id: id,
        label: label,
        icon: kCustomIcons.contains(icon) ? icon : '⭐',
        color: kCustomColors.contains(color) ? color : 'care',
        measure: measure,
        unit: unit,
        amount: amount,
        step: safeStep,
        minValue: minValue,
        maxValue: maxValue,
        decimals: _decimalsOf(item['decimals'], safeStep),
        span: _flagOf(item['span']) && measure == 'duration',
        home: _flagOf(item['home']),
        sortOrder: customCategories.length,
        presets: _presetsOf(
          item['presets'],
          amount,
          safeStep,
          minValue,
          maxValue,
        ),
        createdAt: clock.millisecondsSinceEpoch,
        updatedAt: clock.millisecondsSinceEpoch,
      );
      customCategories.add(custom);
      customById[id] = custom;
    }
  }

  // ---- 记录 ----
  final entries = <Entry>[];
  final seenEntryIds = <String>{};
  var skippedEntries = 0;
  var ignoredAttachmentRefs = 0;
  for (final item in rawEntries) {
    if (item is! Map) {
      skippedEntries++;
      continue;
    }
    final entry = _entryOf(
      item,
      babyIds: babyIds,
      fallbackBabyId: babies.first.id,
      customById: customById,
    );
    if (entry == null || seenEntryIds.contains(entry.id)) {
      skippedEntries++;
      continue;
    }
    final rawAttachments = item['attachments'];
    if (rawAttachments is List) ignoredAttachmentRefs += rawAttachments.length;
    seenEntryIds.add(entry.id);
    entries.add(entry);
  }

  // ---- 里程碑 ----
  final milestones = <Milestone>[];
  final rawMilestones = raw['milestones'];
  var skippedMilestones = 0;
  if (rawMilestones is List) {
    for (final item in rawMilestones) {
      if (item is! Map) {
        skippedMilestones++;
        continue;
      }
      final name = _text(item['name'], max: 20);
      if (name == null) {
        skippedMilestones++;
        continue;
      }
      var babyId = _text(item['babyId']) ?? '';
      if (!babyIds.contains(babyId)) babyId = babies.first.id;
      final date = _text(item['date']) ?? '';
      milestones.add(
        Milestone(
          id: 'ms-${milestones.length}-${babyId.hashCode.abs()}',
          babyId: babyId,
          name: name,
          done: _flagOf(item['done']),
          date: _isDateKey(date) ? date : '',
        ),
      );
    }
  }

  // ---- 家庭成员 ----
  final familyMembers = <FamilyMember>[];
  final rawFamily = raw['family'];
  final seenNames = <String>{};
  if (rawFamily is List) {
    for (final item in rawFamily) {
      if (item is! Map) continue;
      final name = _text(item['name'], max: 12);
      if (name == null || seenNames.contains(name)) continue;
      seenNames.add(name);
      final share = (_intOf(item['share']) ?? 0).clamp(0, 100).toInt();
      familyMembers.add(
        FamilyMember(
          id: 'fam-${familyMembers.length}',
          name: name,
          role: _text(item['role'], max: 12) ?? '',
          share: share,
          sortOrder: familyMembers.length,
        ),
      );
    }
  }

  // ---- 进行中的计时 ----
  // 本版已移除计时功能，旧备份里的 running 不再导入。
  if (raw['running'] is Map) {
    warnings.add(tr('旧版进行中的计时已忽略：请在记录里补填起止时间。'));
  }

  // ---- 上次用量 ----
  final lastUsed = _lastUsedOf(raw['lastUsed'], babyIds);

  // ---- 设置：只收本版认识的键，并做范围收敛 ----
  final settings = <String, String>{};
  final rawSettings = raw['settings'];
  if (rawSettings is Map) {
    void putBool(String key) {
      if (rawSettings.containsKey(key)) {
        settings[key] = _flagOf(rawSettings[key]) ? '1' : '0';
      }
    }

    void putChoice(String key, List<String> allowed) {
      final v = _text(rawSettings[key]);
      if (v != null && allowed.contains(v)) settings[key] = v;
    }

    putChoice('theme', ['light', 'cool', 'night', 'forest', 'auto']);
    putChoice('units', ['metric', 'imperial']);
    putBool('quietOn');
    putBool('vaxNotify');
    putBool('summaryOn');
    final operator = _text(rawSettings['defaultOperator'], max: 12);
    if (operator != null) settings['defaultOperator'] = operator;
    final leadDays = _intOf(rawSettings['leadDays']);
    if (leadDays != null) {
      settings['leadDays'] = vaxLeadDaysOf('$leadDays').toString();
    }
    final overdue = _intOf(rawSettings['vaxOverdueDays']);
    if (overdue != null) {
      settings['vaxOverdueDays'] = vaxOverdueDaysOf('$overdue').toString();
    }
    final quietStart = _intOf(rawSettings['quietStart']);
    if (quietStart != null && quietStart >= 0 && quietStart <= 23) {
      settings['quietStart'] = '$quietStart';
    }
    final quietEnd = _intOf(rawSettings['quietEnd']);
    if (quietEnd != null && quietEnd >= 0 && quietEnd <= 23) {
      settings['quietEnd'] = '$quietEnd';
    }
  }
  if (raw.containsKey('bases')) {
    warnings.add(tr('旧版示例基数（bases）已忽略：新版本只统计真实记录。'));
  }

  return LegacyBackup(
    babies: babies,
    currentBabyId: currentBabyId,
    entries: entries,
    milestones: milestones,
    customCategories: customCategories,
    familyMembers: familyMembers,
    lastUsed: lastUsed,
    settings: settings,
    avatarDataUrls: avatarDataUrls,
    sourceVersion: version,
    skippedEntries: skippedEntries,
    skippedMilestones: skippedMilestones,
    ignoredAttachmentRefs: ignoredAttachmentRefs,
    warnings: warnings,
  );
}

String _measureOf(Map<Object?, Object?> item) {
  final measure = _text(item['measure']) ?? '';
  if (kCustomMeasures.any((m) => m.id == measure)) return measure;
  final unit = _text(item['unit']) ?? '';
  if (unit == '次' || unit == '个' || unit == '片') return 'count';
  if (unit == 'ml' || unit == '毫升') return 'volume';
  if (unit == '分' || unit == '分钟') return 'duration';
  return 'number';
}

int _decimalsOf(Object? raw, double step) {
  final value = _intOf(raw);
  if (value != null && value >= 0 && value <= 2) return value;
  return step < 1 ? 1 : 0;
}

List<double> _presetsOf(
  Object? raw,
  double amount,
  double step,
  double min,
  double max,
) {
  final out = <double>[];
  if (raw is List) {
    for (final v in raw) {
      final n = _numOf(v);
      if (n == null || n < min || n > max || out.contains(n)) continue;
      out.add(n);
      if (out.length >= kMaxCustomPresets) break;
    }
  }
  if (out.isNotEmpty) return out;
  return [amount, (amount + step) > max ? max : (amount + step)];
}

Entry? _entryOf(
  Map<Object?, Object?> item, {
  required Set<String> babyIds,
  required String fallbackBabyId,
  required Map<String, CustomCategory> customById,
}) {
  final id = _text(item['id'], max: 64);
  if (id == null) return null;

  final key = _text(item['key']) ?? '';
  final isBuiltin = _builtinKeys.contains(key);
  final isCustom = _customKeyRe.hasMatch(key);
  if (!isBuiltin && !isCustom) return null;
  final customId = isCustom ? key.substring(7) : '';

  final date = _text(item['date']) ?? '';
  final dateValid = _isDateKey(date);
  final time = _text(item['time']) ?? '';
  final startTime = _text(item['startTime']) ?? '';
  final endTime = _text(item['endTime']) ?? '';
  final rawTs = _intOf(item['ts']);
  final hasTs = rawTs != null && rawTs > 0;
  var ts = hasTs ? rawTs : 0;
  if (!hasTs) {
    if (!dateValid) return null;
    final clock = (startTime.isNotEmpty && endTime.isNotEmpty)
        ? endTime
        : time;
    if (!_clockRe.hasMatch(clock)) return null;
    ts = _tsOf(date, clock) ?? 0;
    if (ts <= 0) return null;
  }

  final amount = _numOf(item['amount']);
  if (amount != null && amount < 0) return null;

  var babyId = _text(item['babyId']) ?? '';
  if (!babyIds.contains(babyId)) babyId = fallbackBabyId;

  final typeText = _text(item['type'], max: 20) ?? '';
  final def = isBuiltin ? kCategories[key] : null;
  final typeDef = def?.byValue(typeText);
  var type = typeDef?.value ?? typeText;
  var typeKind = typeDef?.kind ?? '';
  if (type.isEmpty) {
    if (isCustom) {
      type = '记录';
      typeKind = 'custom';
    } else {
      type = def?.types.first.value ?? '';
      typeKind = def?.types.first.kind ?? '';
    }
  } else if (typeKind.isEmpty) {
    typeKind = _inferKind(key, type);
  }

  final attrs = <String, String>{};
  final rawAttrs = item['attrs'];
  if (rawAttrs is Map) {
    rawAttrs.forEach((k, v) {
      if (k is! String || k.trim().isEmpty) return;
      if (v == false || v == null || v == '') return;
      attrs[k] = v is String && v.trim().isNotEmpty ? v : k;
    });
  }
  final colorAttr = _text(item['colorAttr'], max: 12);
  if (colorAttr != null) attrs.putIfAbsent(colorAttr, () => colorAttr);

  final unit = _unitOf(key, typeDef, customById[customId]?.unit);
  final durationMin = _intOf(item['durationMin']);
  final startTs = _intOf(item['startTs']);
  final endTs = _intOf(item['endTs']);

  final metrics = item['metrics'];
  double? height;
  double? weight;
  double? head;
  if (metrics is Map) {
    height = _metricOf(metrics['height'], 30, 120);
    weight = _metricOf(metrics['weight'], 0.5, 30);
    head = _metricOf(metrics['head'], 20, 60);
  }

  final doseText = _text(item['doseNo'], max: 12);
  final dose = doseText == null ? null : _firstDigit(doseText);

  return Entry(
    id: id,
    babyId: babyId,
    category: isBuiltin ? key : 'custom',
    customCategoryId: customId,
    type: type,
    typeKind: typeKind,
    amount: amount ?? 0,
    unit: unit,
    ts: ts,
    // 与旧版 dayKeyOfEntry 一致：有 ts 按 06:00 育儿日回推，没有则用记录自带日期。
    dayKey: hasTs || !dateValid
        ? parentingDayKey(DateTime.fromMillisecondsSinceEpoch(ts))
        : date,
    startTs: startTs != null && startTs > 0 ? startTs : null,
    endTs: endTs != null && endTs > 0 ? endTs : null,
    durationMin: durationMin != null && durationMin >= 0 ? durationMin : null,
    side: _sideOf(item['side'], type),
    leftSec: (_intOf(item['leftSec']) ?? 0).clamp(0, 1 << 31).toInt(),
    rightSec: (_intOf(item['rightSec']) ?? 0).clamp(0, 1 << 31).toInt(),
    heightCm: height,
    weightKg: weight,
    headCm: head,
    vaxName: _text(item['vaxName'], max: 20) ?? '',
    doseNo: dose,
    clinic: _text(item['clinic'], max: 20) ?? '',
    batch: _text(item['batch'], max: 20) ?? '',
    medName: _text(item['medName'], max: 24) ?? '',
    routine: _flagOf(item['routine']),
    note: _text(item['note'], max: 80) ?? '',
    operator: _text(item['operator'], max: 12) ?? '',
    createdAt: ts,
    updatedAt: ts,
    attrs: attrs,
  );
}

int? _tsOf(String date, String clock) {
  final d = date.split('-').map(int.tryParse).toList();
  final c = clock.split(':').map(int.tryParse).toList();
  if (d.length != 3 || c.length != 2 || d.contains(null) || c.contains(null)) {
    return null;
  }
  return DateTime(d[0]!, d[1]!, d[2]!, c[0]!, c[1]!).millisecondsSinceEpoch;
}

double? _metricOf(Object? value, double min, double max) {
  final n = _numOf(value);
  if (n == null || n < min || n > max) return null;
  return n;
}

int? _firstDigit(String text) {
  final match = RegExp(r'\d{1,2}').firstMatch(text);
  if (match == null) return null;
  final v = int.tryParse(match.group(0)!);
  return v != null && v > 0 && v <= 20 ? v : null;
}

String _unitOf(String key, EntryType? type, String? customUnit) {
  if (type != null && type.unit.isNotEmpty) return type.unit;
  if (customUnit != null) return customUnit;
  switch (key) {
    case 'measure':
    case 'temp':
      return key == 'measure' ? 'cm' : '°C';
    case 'milk':
    case 'sleep':
    case 'sun':
      return '分';
    case 'water':
      return 'ml';
    case 'diaper':
    case 'vax':
      return '';
  }
  return '';
}

String _inferKind(String key, String type) {
  switch (key) {
    case 'milk':
      if (type.contains('母乳') && !type.contains('瓶')) return 'breast';
      if (type.contains('配方') || type.contains('瓶')) return 'bottle';
      if (type.contains('辅食')) return 'solid';
      return 'bottle';
    case 'diaper':
      if (type == '拉屎') return 'poop';
      if (type == '混合') return 'mixed';
      if (type == '干爽') return 'dry';
      return 'pee';
    case 'sleep':
      if (type == '夜醒') return 'wake';
      if (type == '醒着') return 'awake';
      return 'asleep';
    case 'sun':
      return type == '户外' ? 'outdoor' : 'indoor';
    case 'vax':
      if (type == '已预约') return 'booked';
      if (type == '已推迟') return 'delayed';
      if (type == '待接种') return 'plan';
      return 'done';
    case 'measure':
      return 'body';
  }
  return '';
}

String _sideOf(Object? raw, String type) {
  final value = _text(raw) ?? '';
  if (value == '左' || value == '右' || value == '双' || value == '双侧') {
    return value == '双侧' ? '双' : value;
  }
  if (type == '母乳左') return '左';
  if (type == '母乳右') return '右';
  if (type == '母乳双侧') return '双';
  return '';
}

Map<String, Map<String, LastUsed>> _lastUsedOf(
  Object? raw,
  Set<String> babyIds,
) {
  final out = <String, Map<String, LastUsed>>{};
  if (raw is! Map) return out;
  final babyKeyed = raw.keys.any((k) => k is String && babyIds.contains(k));
  if (!babyKeyed) {
    final only = _lastUsedFlatOf(raw);
    if (only.isNotEmpty) out[babyIds.first] = only;
    return out;
  }
  for (final babyId in babyIds) {
    final value = raw[babyId];
    if (value is Map) out[babyId] = _lastUsedFlatOf(value);
  }
  return out;
}

Map<String, LastUsed> _lastUsedFlatOf(Map<Object?, Object?> raw) {
  final out = <String, LastUsed>{};
  raw.forEach((key, value) {
    if (key is! String || value is! Map) return;
    final bucket = key;
    final colon = bucket.indexOf(':');
    final base = colon > 0 ? bucket.substring(0, colon) : bucket;
    if (!_builtinKeys.contains(base) && !_customKeyRe.hasMatch(bucket)) return;
    final type = _text(value['type'], max: 20) ?? '';
    final amount = _numOf(value['amount']) ?? 0;
    final attrs = <String, String>{};
    final rawAttrs = value['attrs'];
    if (rawAttrs is Map) {
      rawAttrs.forEach((k, v) {
        if (k is! String || k.isEmpty) return;
        if (v == false || v == null || v == '') return;
        attrs[k] = v is String && v.isNotEmpty ? v : k;
      });
    }
    final colorAttr = _text(value['colorAttr'], max: 12);
    if (colorAttr != null) attrs.putIfAbsent(colorAttr, () => colorAttr);
    final def = kCategories[base];
    final typeDef = def?.byValue(type);
    out[bucket] = LastUsed(
      type: type,
      amount: amount < 0 ? 0 : amount,
      unit: _unitOf(base, typeDef, null),
      attrs: attrs,
    );
  });
  return out;
}
