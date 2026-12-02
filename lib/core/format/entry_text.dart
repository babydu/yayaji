import '../../core/time/day_window.dart';
import '../../data/models/entry.dart';
import '../../l10n/formats.dart';
import '../../l10n/names.dart';
import '../../l10n/tr.dart';

/// 内置类别显示名。保留给只拿到类别 key 的地方用。
const Map<String, String> kCategoryLabels = kBuiltinCategoryLabels;

String categoryLabel(Entry e) {
  if (e.category == 'custom') {
    return e.type.isEmpty ? tr('自定义记录') : e.type;
  }
  return displayCategoryLabel(e.category);
}

/// 时间线标题：喂奶 · 母乳右 / 疫苗 · 乙肝疫苗 / 用药 · 布洛芬
String entryTitle(Entry e) {
  if (e.category == 'custom') return categoryLabel(e);
  // 随手记只有一个固定类型，标题不必重复成「随手记 · 随手记」。
  if (e.category == 'journal') return categoryLabel(e);
  // 就诊的默认类型与类别同名，不重复成「就诊 · 就诊」。
  if (e.category == 'visit' && e.type == '就诊') return categoryLabel(e);
  final type = displayType(e.type);
  if (e.category == 'vax') {
    final name = e.vaxName.isEmpty
        ? type
        : '$type · ${displayVax(e.vaxName)}';
    if (name.isEmpty) return categoryLabel(e);
    return '${categoryLabel(e)} · $name';
  }
  if (e.category == 'med' && e.medName.isNotEmpty) {
    return '${categoryLabel(e)} · $type · ${e.medName}';
  }
  return type.isEmpty ? categoryLabel(e) : '${categoryLabel(e)} · $type';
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
  if (shownUnit.isEmpty) return text;
  return '$text ${fmtUnit(shownUnit)}';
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
    case 'visit':
      return '—';
    case 'vax':
      return e.doseNo == null ? '—' : fmtDose(e.doseNo!);
    case 'measure':
      final n = [e.heightCm, e.weightKg, e.headCm].whereType<double>().length;
      return fmtItemCount(n);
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
  if (e.operator.isNotEmpty) parts.add(displayOperator(e.operator));
  if (e.isSpan) {
    final start = DateTime.fromMillisecondsSinceEpoch(e.startTs!);
    final end = DateTime.fromMillisecondsSinceEpoch(e.endTs!);
    parts.add('${clockOf(start)}–${clockOf(end)}');
  }
  if (e.category == 'visit') {
    if (e.clinic.isNotEmpty) parts.add(e.clinic);
    if (e.visitDiagnosis.isNotEmpty) {
      parts.add(tr('诊断 {v}', {'v': e.visitDiagnosis}));
    }
    if (e.visitAdvice.isNotEmpty) {
      parts.add(tr('医嘱 {v}', {'v': e.visitAdvice}));
    }
    if (e.followUp.isNotEmpty) {
      parts.add(tr('复诊 {date}', {'date': e.followUp}));
    }
    if (e.note.isNotEmpty) parts.add(e.note);
    return parts.join(' · ');
  }
  if (e.category == 'measure') {
    final metrics = <String>[];
    if (e.heightCm != null) {
      metrics.add(
        tr('身长 {v} cm', {'v': trimNumber(e.heightCm!)}),
      );
    }
    if (e.weightKg != null) {
      metrics.add(
        tr('体重 {v} kg', {'v': trimNumber(e.weightKg!, decimals: 2)}),
      );
    }
    if (e.headCm != null) {
      metrics.add(
        tr('头围 {v} cm', {'v': trimNumber(e.headCm!)}),
      );
    }
    if (metrics.isNotEmpty) parts.add(metrics.join(' · '));
  } else if (e.attrs.isNotEmpty) {
    final builtin = e.category != 'custom';
    parts.add(
      e.attrs.values
          .map((v) => displayAttr(v, builtin: builtin))
          .join(' · '),
    );
  }
  if (e.note.isNotEmpty) parts.add(e.note);
  return parts.join(' · ');
}
