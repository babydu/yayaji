import '../../data/categories.dart';
import '../../data/models/entry.dart';
import '../../l10n/formats.dart';
import '../../l10n/names.dart';
import '../../l10n/tr.dart';
import '../stats/day_stats.dart';
import '../time/day_window.dart';

/// 分享里的一行分类统计：类别、主数字、补充说明与记录条数。
///
/// 主数字只取该类别最有信息量的一项（瓶喂量 / 睡眠时长 / 尿裤次数…），
/// 不重复小结里的长句；条形图按 [count] 对比，避免不同单位混排。
class ShareCategoryStat {
  const ShareCategoryStat({
    required this.key,
    required this.label,
    required this.value,
    required this.detail,
    required this.count,
  });

  final String key;
  final String label;
  final String value;
  final String detail;
  final int count;
}

/// 自定义类别用 `custom:<id>` 作为 key，与小结、趋势页保持一致。
String shareCategoryKeyOf(Entry e) =>
    e.category == 'custom' ? 'custom:${e.customCategoryId}' : e.category;

/// 当天出现过的类别，按内置顺序排列，自定义类别排在后面。
List<String> shareCategoryKeysOf(Iterable<Entry> entries) {
  final found = <String>{};
  for (final e in entries) {
    found.add(shareCategoryKeyOf(e));
  }
  final ordered = <String>[];
  for (final key in kCategoryOrder) {
    if (found.remove(key)) ordered.add(key);
  }
  final customs = found.where((k) => k.startsWith('custom:')).toList()..sort();
  ordered.addAll(customs);
  found.removeWhere((k) => k.startsWith('custom:'));
  ordered.addAll(found.toList()..sort());
  return ordered;
}

/// 类别展示名。自定义类别优先用用户当前定义，其次用记录自身的类型名。
String shareCategoryLabelOf(
  String key,
  List<Entry> entries,
  Map<String, String> customLabels,
) {
  if (key.startsWith('custom:')) {
    final id = key.substring(7);
    final given = (customLabels[id] ?? '').trim();
    if (given.isNotEmpty) return given;
    for (final e in entries) {
      if (shareCategoryKeyOf(e) == key && e.type.trim().isNotEmpty) {
        return e.type.trim();
      }
    }
    return tr('自定义记录');
  }
  return displayCategoryLabel(key);
}

/// 按勾选的类别生成统计数据。口径与今日概览 / 趋势页共用 [DayStats]。
List<ShareCategoryStat> shareCategoryStats({
  required List<Entry> entries,
  required Set<String> categories,
  bool imperial = false,
  Map<String, String> customLabels = const {},
}) {
  if (categories.isEmpty || entries.isEmpty) return const [];
  final stats = DayStats.of(entries);
  final counts = <String, int>{};
  for (final e in entries) {
    final key = shareCategoryKeyOf(e);
    counts[key] = (counts[key] ?? 0) + 1;
  }

  String volume(double ml) => imperial
      ? '${trimNumber(ml / mlPerFlOz, decimals: 1)} fl oz'
      : '${trimNumber(ml, decimals: 0)} ml';

  final out = <ShareCategoryStat>[];
  for (final key in shareCategoryKeysOf(entries)) {
    if (!categories.contains(key)) continue;
    final count = counts[key] ?? 0;
    final label = shareCategoryLabelOf(key, entries, customLabels);
    String value;
    String detail = '';

    switch (key) {
      case 'milk':
        if (stats.base.bottleMl > 0) {
          value = volume(stats.base.bottleMl);
        } else if (stats.base.breastMin > 0) {
          value = tr('{n} 分', {'n': stats.base.breastMin});
        } else if (stats.solidAmount > 0) {
          value = '${trimNumber(stats.solidAmount, decimals: 0)} g/ml';
        } else {
          value = fmtCount(count);
        }
        final bits = <String>[
          tr('喂奶 {n} 次', {'n': stats.base.feedCount}),
        ];
        if (stats.base.breastMin > 0) {
          bits.add(tr('亲喂 {n} 分', {'n': stats.base.breastMin}));
        }
        if (stats.solidAmount > 0) {
          bits.add(
            tr('辅食 {v}（g/ml 合计）', {
              'v': trimNumber(stats.solidAmount, decimals: 0),
            }),
          );
        }
        detail = bits.join(' · ');
        break;
      case 'sleep':
        value = durationText(stats.base.sleepMin);
        final bits = <String>[
          tr('{n} 段', {'n': stats.sleepSegments}),
        ];
        if (stats.wakeCount > 0) {
          bits.add(tr('夜醒 {n} 次', {'n': stats.wakeCount}));
        }
        detail = bits.join(' · ');
        break;
      case 'diaper':
        value = fmtCount(stats.base.diaperCount);
        final bits = <String>[];
        if (stats.peeCount > 0) bits.add(tr('尿 {n}', {'n': stats.peeCount}));
        if (stats.poopCount > 0) bits.add(tr('便 {n}', {'n': stats.poopCount}));
        if (stats.mixedCount > 0) {
          bits.add(tr('混合 {n}', {'n': stats.mixedCount}));
        }
        if (stats.dryCount > 0) bits.add(tr('干爽 {n}', {'n': stats.dryCount}));
        detail = bits.join(' · ');
        break;
      case 'water':
        value = volume(stats.base.waterMl);
        detail = fmtCount(count);
        break;
      case 'pump':
        value = volume(stats.pumpMl);
        detail = fmtCount(count);
        break;
      case 'sun':
        value = tr('{n} 分', {'n': stats.base.sunMin});
        var outdoor = 0;
        for (final e in entries) {
          if (e.category == 'sun' && e.typeKind == 'outdoor') outdoor++;
        }
        detail = outdoor > 0
            ? tr('户外 {n} 次 · 仅户外计入', {'n': outdoor})
            : tr('仅户外计入');
        break;
      case 'temp':
        value = '${trimNumber(stats.tempMax, decimals: 1)} °C';
        detail = tr('当天最高 · 共 {n} 次', {'n': stats.tempCount});
        break;
      case 'tooth':
        value = tr('{n} 颗', {'n': count});
        break;
      case 'vax':
      case 'med':
      case 'care':
      case 'measure':
        value = fmtCount(count);
        break;
      case 'journal':
        value = tr('{n} 条', {'n': count});
        break;
      default:
        if (key.startsWith('custom:')) {
          final amount = stats.customAmounts[key] ?? 0;
          final unit = (stats.customUnits[key] ?? '').trim();
          if (unit.isEmpty || unit == '次') {
            value = fmtCount(count);
          } else if (imperial && unit == 'ml') {
            // 自定义「容量」类别与内置 ml 一样跟随英制，避免汇总 ml、明细 fl oz。
            value = '${trimNumber(amount / mlPerFlOz, decimals: 1)} fl oz';
            detail = fmtCount(count);
          } else {
            value =
                '${trimNumber(amount, decimals: 2)} ${displayUnit(unit)}';
            detail = fmtCount(count);
          }
        } else {
          value = fmtCount(count);
        }
        break;
    }

    out.add(
      ShareCategoryStat(
        key: key,
        label: label,
        value: value,
        detail: detail,
        count: count,
      ),
    );
  }
  return out;
}
