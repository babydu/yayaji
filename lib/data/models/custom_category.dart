import 'dart:math' as math;

import '../categories.dart';
import 'entry.dart';

/// 自定义类别的上限与旧版一致：12 个；首页快捷区最多 3 个。
const int kMaxCustomCategories = 12;
const int kMaxHomeCustomCategories = 3;
const int kMaxCustomPresets = 6;

/// 预设图标全部是 emoji，不依赖图标字体。
const List<String> kCustomIcons = [
  '⭐',
  '🍼',
  '💊',
  '🌡️',
  '🧴',
  '🛁',
  '🍚',
  '🎈',
  '🧸',
  '📝',
];

/// 颜色只在既有类别色板里选，时间线色块与图标底色直接复用这些令牌。
const List<String> kCustomColors = [
  'milk',
  'dry',
  'sleep',
  'water',
  'sun',
  'temp',
  'measure',
  'med',
  'care',
];

class CustomMeasure {
  const CustomMeasure({
    required this.id,
    required this.label,
    required this.unit,
    required this.step,
    required this.amount,
    required this.max,
  });

  final String id;
  final String label;
  final String unit;
  final double step;
  final double amount;
  final double max;
}

const List<CustomMeasure> kCustomMeasures = [
  CustomMeasure(
    id: 'count',
    label: '次数',
    unit: '次',
    step: 1,
    amount: 1,
    max: 99,
  ),
  CustomMeasure(
    id: 'volume',
    label: '容量',
    unit: 'ml',
    step: 10,
    amount: 60,
    max: 1000,
  ),
  CustomMeasure(
    id: 'duration',
    label: '时长',
    unit: '分',
    step: 5,
    amount: 15,
    max: 720,
  ),
  CustomMeasure(
    id: 'number',
    label: '数值',
    unit: '',
    step: 0.1,
    amount: 1,
    max: 9999,
  ),
];

CustomMeasure customMeasureOf(String id) => kCustomMeasures.firstWhere(
  (m) => m.id == id,
  orElse: () => kCustomMeasures.last,
);

/// 新建类别时的一键模板：填好名称、图标、颜色、按什么记与常用数量。
class CustomTemplate {
  const CustomTemplate({
    required this.id,
    required this.label,
    required this.icon,
    required this.color,
    required this.measure,
    required this.unit,
    required this.step,
    required this.amount,
    required this.presets,
    required this.span,
  });

  final String id;
  final String label;
  final String icon;
  final String color;
  final String measure;
  final String unit;
  final double step;
  final double amount;
  final List<double> presets;
  final bool span;
}

const List<CustomTemplate> kCustomTemplates = [
  CustomTemplate(
    id: 'burp',
    label: '拍嗝',
    icon: '🍼',
    color: 'milk',
    measure: 'count',
    unit: '次',
    step: 1,
    amount: 1,
    presets: [1],
    span: false,
  ),
  CustomTemplate(
    id: 'jaundice',
    label: '黄疸观察',
    icon: '📝',
    color: 'temp',
    measure: 'number',
    unit: 'mg/dL',
    step: 0.1,
    amount: 1,
    presets: [1, 2, 3],
    span: false,
  ),
  CustomTemplate(
    id: 'cry',
    label: '哭闹',
    icon: '🎈',
    color: 'sleep',
    measure: 'duration',
    unit: '分',
    step: 5,
    amount: 15,
    presets: [5, 10, 15],
    span: true,
  ),
];

/// 一条自定义类别。字段与 custom_categories / custom_category_presets 两张表一致。
class CustomCategory {
  const CustomCategory({
    required this.id,
    required this.label,
    required this.icon,
    required this.color,
    required this.measure,
    required this.unit,
    required this.amount,
    required this.step,
    required this.minValue,
    required this.maxValue,
    required this.decimals,
    required this.span,
    required this.home,
    required this.sortOrder,
    required this.presets,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String label;
  final String icon;
  final String color;
  final String measure;
  final String unit;
  final double amount;
  final double step;
  final double minValue;
  final double maxValue;
  final int decimals;
  final bool span;
  final bool home;
  final int sortOrder;
  final List<double> presets;
  final int createdAt;
  final int updatedAt;

  String get key => 'custom:$id';

  String get measureLabel => customMeasureOf(measure).label;

  /// 只有「时长」可以记起止时间，避免出现「容量 + 起止时间」这种矛盾数据。
  bool get canSpan => measure == 'duration';

  factory CustomCategory.fromMap(
    Map<String, Object?> row, {
    List<double> presets = const [],
  }) {
    return CustomCategory(
      id: row['id'] as String,
      label: (row['label'] as String?) ?? '',
      icon: (row['icon'] as String?) ?? '⭐',
      color: (row['color'] as String?) ?? 'care',
      measure: (row['measure'] as String?) ?? 'number',
      unit: (row['unit'] as String?) ?? '',
      amount: ((row['amount'] as num?) ?? 1).toDouble(),
      step: ((row['step'] as num?) ?? 1).toDouble(),
      minValue: ((row['min_value'] as num?) ?? 0).toDouble(),
      maxValue: ((row['max_value'] as num?) ?? 999).toDouble(),
      decimals: (row['decimals'] as int?) ?? 0,
      span: ((row['span'] as int?) ?? 0) == 1,
      home: ((row['home'] as int?) ?? 0) == 1,
      sortOrder: (row['sort_order'] as int?) ?? 0,
      presets: presets,
      createdAt: (row['created_at'] as int?) ?? 0,
      updatedAt: (row['updated_at'] as int?) ?? 0,
    );
  }

  Map<String, Object?> toMap() => {
    'id': id,
    'label': label,
    'icon': icon,
    'color': color,
    'measure': measure,
    'unit': unit,
    'amount': amount,
    'step': step,
    'min_value': minValue,
    'max_value': maxValue,
    'decimals': decimals,
    'span': span ? 1 : 0,
    'home': home ? 1 : 0,
    'sort_order': sortOrder,
    'created_at': createdAt,
    'updated_at': updatedAt,
  };

  /// 转成与内置类别同构的表单定义，记录表单因此不用为自定义类别写分支。
  CategoryDef toDef() {
    final effectiveAmount = amount > 0 ? amount : 1.0;
    final ps = presets.isNotEmpty
        ? presets.take(kMaxCustomPresets).toList()
        : <double>[
            effectiveAmount,
            math.min(maxValue, math.max(step, effectiveAmount + step)),
          ];
    return CategoryDef(
      key: key,
      customId: id,
      title: '记录$label',
      label: label,
      types: [
        EntryType(
          value: '记录',
          kind: 'custom',
          unit: unit,
          amount: effectiveAmount,
          step: step,
          min: minValue,
          max: maxValue,
          presets: ps,
          hasQty: true,
          quick: true,
          decimals: decimals,
        ),
      ],
      span: span && canSpan,
    );
  }
}

/// 类别被删掉后，用记录里留下的快照拼一个只读定义，保证历史记录还能打开编辑。
CategoryDef customDefFromEntry(Entry entry) {
  final label = entry.type.isEmpty ? '自定义记录' : entry.type;
  return CategoryDef(
    key: 'custom:${entry.customCategoryId}',
    customId: entry.customCategoryId,
    title: '编辑$label',
    label: label,
    types: [
      EntryType(
        value: '记录',
        kind: 'custom',
        unit: entry.unit,
        amount: entry.amount > 0 ? entry.amount : 1,
        step: 1,
        min: 0,
        max: math.max(99, entry.amount * 3),
        hasQty: entry.unit.isNotEmpty,
        quick: true,
      ),
    ],
    span: entry.isSpan,
  );
}

/// 常用数量去重、按范围过滤，最多留 6 个；一个都没有时给两个默认值。
List<double> normalizeCustomPresets(
  Iterable<double> values, {
  required double amount,
  required double step,
  required double min,
  required double max,
}) {
  final out = <double>[];
  for (final raw in values) {
    if (!raw.isFinite || raw < min || raw > max || out.contains(raw)) continue;
    if (out.length >= kMaxCustomPresets) break;
    out.add(raw);
  }
  if (out.isNotEmpty) return out;
  return [amount, math.min(max, math.max(min + step, amount + step))];
}
