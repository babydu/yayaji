import '../../data/categories.dart';
import '../../data/models/entry.dart';
import '../format/entry_text.dart';
import '../time/day_window.dart';

/// 一条「每日小结」行：类别名 + 白话摘要。
class SummaryRow {
  const SummaryRow(this.key, this.label, this.text);

  final String key;
  final String label;
  final String text;
}

/// 按当天真实出现过的类别逐类汇总，逐句对齐旧版 `summaryLineOf`。
/// 没记的类别不出现，不是只挑睡眠 / 喂养 / 尿裤。
List<SummaryRow> daySummaryRows(
  Iterable<Entry> entries, {
  bool imperial = false,
  Map<String, String> customLabels = const {},
}) {
  final groups = <String, List<Entry>>{};
  for (final e in entries) {
    final key = e.category == 'custom'
        ? 'custom:${e.customCategoryId}'
        : e.category;
    groups.putIfAbsent(key, () => <Entry>[]).add(e);
  }
  final customOrder = customLabels.keys.toList();
  final keys = groups.keys.toList()
    ..sort((a, b) {
      int rank(String key) {
        final builtin = kCategoryOrder.indexOf(key);
        if (builtin >= 0) return builtin;
        if (key.startsWith('custom:')) {
          final i = customOrder.indexOf(key.substring(7));
          if (i >= 0) return kCategoryOrder.length + i;
        }
        return 999;
      }

      return rank(a).compareTo(rank(b));
    });
  return [
    for (final key in keys)
      SummaryRow(
        key,
        key.startsWith('custom:')
            ? (customLabels[key.substring(7)] ??
                  (groups[key]!.first.type.isEmpty
                      ? '自定义记录'
                      : groups[key]!.first.type))
            : (kCategoryLabels[key] ??
                  (groups[key]!.first.type.isEmpty
                      ? key
                      : groups[key]!.first.type)),
        _lineOf(
          groups[key]!,
          key,
          imperial: imperial,
          isCustom: key.startsWith('custom:'),
        ),
      ),
  ];
}

String _lineOf(
  List<Entry> items,
  String key, {
  required bool imperial,
  bool isCustom = false,
}) {
  final count = '${items.length} 次';
  if (key == 'milk') {
    var bottle = 0.0;
    var breast = 0.0;
    var solid = 0.0;
    for (final e in items) {
      if (e.typeKind == 'bottle') {
        bottle += e.amount;
      } else if (e.typeKind == 'breast') {
        breast += e.amount;
      } else if (e.typeKind == 'solid') {
        solid += e.amount;
      }
    }
    final bits = <String>[count];
    if (bottle > 0) {
      bits.add('瓶喂 ${_fmtMilk(bottle, imperial)} ${imperial ? 'fl oz' : 'ml'}');
    }
    if (breast > 0) bits.add('亲喂 ${trimNumber(breast, decimals: 0)} 分');
    if (solid > 0) bits.add('辅食 ${trimNumber(solid, decimals: 0)}（g/ml 合计）');
    return bits.join(' · ');
  }
  if (key == 'sleep') {
    var min = 0;
    for (final e in items) {
      if (e.typeKind == 'wake' || e.typeKind == 'awake') continue;
      min += (e.durationMin != null && e.durationMin! > 0)
          ? e.durationMin!
          : e.amount.round();
    }
    return min > 0 ? '共 ${durationText(min)} · $count' : count;
  }
  if (key == 'temp') {
    final vals = items.map((e) => e.amount).where((v) => v.isFinite).toList();
    if (vals.isEmpty) return count;
    vals.sort();
    return '$count · 最高 ${vals.last.toStringAsFixed(1)} °C';
  }
  if (key == 'measure') {
    // 记录列表可能按时间倒序传入，取最新一条要看时间戳而不是位置。
    final last = items.reduce((a, b) => a.ts >= b.ts ? a : b);
    final bits = <String>[];
    if (last.heightCm != null) {
      bits.add('身长 ${trimNumber(last.heightCm!, decimals: 1)} cm');
    }
    if (last.weightKg != null) {
      bits.add('体重 ${trimNumber(last.weightKg!, decimals: 2)} kg');
    }
    if (last.headCm != null) {
      bits.add('头围 ${trimNumber(last.headCm!, decimals: 1)} cm');
    }
    return bits.isEmpty ? count : bits.join(' · ');
  }
  if (key == 'journal') {
    // 随手记不按次数堆叠，直接把写下的那几句话放进小结。
    final notes = items
        .map((e) => e.note.trim())
        .where((s) => s.isNotEmpty)
        .toList();
    if (notes.isEmpty) return '${items.length} 条';
    if (notes.length == 1) return notes.first;
    return '${notes.first} 等 ${notes.length} 条';
  }

  final def = kCategories[key];
  final byType = <String, _TypeGroup>{};
  for (final e in items) {
    final name = e.type.isEmpty ? '记录' : e.type;
    final group = byType.putIfAbsent(name, () => _TypeGroup());
    group.items.add(e);
    final t = def?.byValue(e.type);
    final unit = (t != null && t.unit.isNotEmpty) ? t.unit : e.unit;
    if (unit.isNotEmpty) group.unit = unit;
    group.amount += e.amount;
  }
  final single = byType.length == 1;
  final bits = <String>[count];
  byType.forEach((name, g) {
    final skipName = single && (key == 'water' || key == 'sun' || isCustom);
    final label = skipName ? '' : '$name ';
    if (g.unit.isNotEmpty && g.unit != '次' && g.amount > 0) {
      bits.add('$label${trimNumber(g.amount, decimals: 2)} ${g.unit}');
    } else if (!skipName) {
      bits.add('$name ×${g.items.length}');
    }
  });
  return bits.join(' · ');
}

String _fmtMilk(double ml, bool imperial) => imperial
    ? trimNumber(ml / mlPerFlOz, decimals: 1)
    : trimNumber(ml, decimals: 0);

class _TypeGroup {
  final List<Entry> items = [];
  double amount = 0;
  String unit = '';
}
