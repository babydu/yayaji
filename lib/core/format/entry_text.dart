import '../../core/time/day_window.dart';
import '../../data/models/entry.dart';

const Map<String, String> kCategoryLabels = {
  'milk': '喂奶',
  'diaper': '换尿裤',
  'water': '喝水',
  'sun': '晒太阳',
  'sleep': '睡眠',
  'vax': '疫苗',
  'temp': '体温',
  'measure': '测量',
  'med': '用药',
  'care': '洗护',
  'tooth': '出牙',
  'journal': '随手记',
};

String categoryLabel(Entry e) {
  if (e.category == 'custom') {
    return e.type.isEmpty ? '自定义记录' : e.type;
  }
  return kCategoryLabels[e.category] ?? '记录';
}

/// 时间线标题：喂奶 · 母乳右 / 疫苗 · 乙肝疫苗 / 用药 · 布洛芬
String entryTitle(Entry e) {
  if (e.category == 'custom') return categoryLabel(e);
  // 随手记只有一个固定类型，标题不必重复成「随手记 · 随手记」。
  if (e.category == 'journal') return categoryLabel(e);
  if (e.category == 'vax') {
    final name = e.vaxName.isEmpty ? e.type : '${e.type} · ${e.vaxName}';
    return '${categoryLabel(e)} · $name';
  }
  if (e.category == 'med' && e.medName.isNotEmpty) {
    return '${categoryLabel(e)} · ${e.type} · ${e.medName}';
  }
  return e.type.isEmpty ? categoryLabel(e) : '${categoryLabel(e)} · ${e.type}';
}

String quantityText(double amount, String unit, {bool imperial = false}) {
  if (amount <= 0 && unit.isEmpty) return '—';
  // 老记录存的是「克」，统一显示为现在的 g。
  final shownUnit = unit == '克' ? 'g' : unit;
  if (shownUnit == 'ml' && imperial) {
    return '${trimNumber(amount / mlPerFlOz, decimals: 1)} fl oz';
  }
  final decimals = amount == amount.roundToDouble() ? 0 : 1;
  final text = trimNumber(amount, decimals: decimals);
  return shownUnit.isEmpty ? text : '$text $shownUnit';
}

/// 时间线右侧数值。
String entryValue(Entry e, {bool imperial = false}) {
  // 辅食按数值聚合，g / ml 都不换算成英制。
  final imp =
      imperial && !(e.category == 'milk' && e.typeKind == 'solid');
  switch (e.category) {
    case 'sleep':
      return durationText(e.durationMin ?? e.amount.round());
    case 'sun':
      return durationText(e.durationMin ?? e.amount.round());
    case 'diaper':
    case 'tooth':
      return '—';
    case 'vax':
      return e.doseNo == null ? '—' : '第 ${e.doseNo} 剂';
    case 'measure':
      final n = [e.heightCm, e.weightKg, e.headCm].whereType<double>().length;
      return '$n 项';
    case 'milk':
    case 'water':
    case 'temp':
    case 'med':
    case 'care':
      return quantityText(e.amount, e.unit, imperial: imp);
  }
  return quantityText(e.amount, e.unit, imperial: imp);
}

/// 时间线副标题：记录人 + 属性 + 备注 + 起止时间。
String entryMeta(Entry e) {
  final parts = <String>[];
  if (e.operator.isNotEmpty) parts.add(e.operator);
  if (e.isSpan) {
    final start = DateTime.fromMillisecondsSinceEpoch(e.startTs!);
    final end = DateTime.fromMillisecondsSinceEpoch(e.endTs!);
    parts.add('${clockOf(start)}–${clockOf(end)}');
  }
  if (e.category == 'measure') {
    final metrics = <String>[];
    if (e.heightCm != null) metrics.add('身长 ${trimNumber(e.heightCm!)} cm');
    if (e.weightKg != null) {
      metrics.add('体重 ${trimNumber(e.weightKg!, decimals: 2)} kg');
    }
    if (e.headCm != null) metrics.add('头围 ${trimNumber(e.headCm!)} cm');
    if (metrics.isNotEmpty) parts.add(metrics.join(' · '));
  } else if (e.attrs.isNotEmpty) {
    parts.add(e.attrs.values.join(' · '));
  }
  if (e.note.isNotEmpty) parts.add(e.note);
  return parts.join(' · ');
}
