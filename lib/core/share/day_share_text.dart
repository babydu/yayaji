import '../../data/models/entry.dart';
import '../format/entry_text.dart';
import '../stats/day_summary.dart';
import '../time/day_window.dart';
import 'day_share_options.dart';
import 'day_share_stats.dart';

/// 文本分享里最多列出的明细条数，超出只写剩余数量；
/// 图片是长图，会完整展开所有记录。
const int kShareDetailLimit = 20;

/// 一天的可读分享文案：按 [options] 输出概览、统计、小结、记录与页脚。
///
/// 纯函数，不碰数据库也不读全局状态；只输出家人能直接读的文案，
/// 不含 id、JSON、附件路径等内部字段。
String buildDayShareText({
  required String dayKey,
  required String babyName,
  required List<Entry> entries,
  bool isToday = false,
  bool imperial = false,
  Map<String, String> customLabels = const {},
  DayShareOptions? options,
}) {
  final opts = options ?? DayShareOptions.defaultsFor(entries);
  final date = parseDayKey(dayKey);
  final name = babyName.trim().isEmpty ? '宝宝' : babyName.trim();
  final dateText = date == null ? dayKey : '${date.month} 月 ${date.day} 日';
  final prefix = isToday ? '今日' : '当日';

  final sorted = [...entries]
    ..sort((a, b) {
      final byTs = a.ts.compareTo(b.ts);
      return byTs != 0 ? byTs : a.createdAt.compareTo(b.createdAt);
    });

  final sections = <String>['芽芽记 · $dateText · $name'];

  if (opts.has(ShareBlock.overview)) {
    sections.add('$prefix概览\n${_overviewOf(sorted, imperial: imperial)}');
  }

  final rows = daySummaryRows(
    sorted,
    imperial: imperial,
    customLabels: customLabels,
  );
  // 勾选了具体类别时，小结也只保留这些类别，避免「只分享睡眠和喂养」
  // 却又把喝水、体温等一并带出去。
  final summaryRows = opts.showsCategories
      ? rows.where((r) => opts.categories.contains(r.key)).toList()
      : rows;
  if (opts.has(ShareBlock.summary) && summaryRows.isNotEmpty) {
    sections.add(
      '$prefix小结\n'
      '${summaryRows.map((r) => '${r.label}：${r.text}').join('\n')}',
    );
  } else if (!opts.has(ShareBlock.summary) && opts.showsCategories) {
    // 没有小结时，用勾选的类别补一段紧凑统计，保证文字里也有数据。
    final stats = shareCategoryStats(
      entries: sorted,
      categories: opts.categories,
      imperial: imperial,
      customLabels: customLabels,
    );
    if (stats.isNotEmpty) {
      sections.add(
        '$prefix统计\n'
        '${stats.map((s) => '${s.label}：${s.value}'
            '${s.detail.isEmpty ? '' : ' · ${s.detail}'}').join('\n')}',
      );
    }
  }

  if (opts.has(ShareBlock.details)) {
    final detailTitle = isToday ? '今日记录' : '当日记录';
    if (sorted.isEmpty) {
      sections.add(
        '$detailTitle\n${isToday ? '今天还没有记录。' : '这一天还没有记录。'}',
      );
    } else {
      final shown = sorted.take(kShareDetailLimit).toList();
      final lines = <String>[
        for (final e in shown)
          _detailLine(e, imperial: imperial, customLabels: customLabels),
      ];
      final rest = sorted.length - shown.length;
      if (rest > 0) lines.add('另有 $rest 条，完整明细见分享长图');
      sections.add('$detailTitle\n${lines.join('\n')}');
    }
  }

  sections.add('—— 由芽芽记生成，数据只保存在本机');
  return sections.join('\n\n');
}

/// 与今日概览同口径：瓶喂只算能记毫升的奶液，睡眠不含醒来。
String _overviewOf(List<Entry> entries, {required bool imperial}) {
  var bottleMl = 0.0;
  var feedCount = 0;
  var sleepMin = 0;
  var diaperCount = 0;
  var waterMl = 0.0;
  for (final e in entries) {
    switch (e.category) {
      case 'milk':
        feedCount++;
        if (e.typeKind == 'bottle') bottleMl += e.amount;
        break;
      case 'sleep':
        if (e.typeKind != 'wake' && e.typeKind != 'awake') {
          sleepMin += (e.durationMin != null && e.durationMin! > 0)
              ? e.durationMin!
              : e.amount.round();
        }
        break;
      case 'diaper':
        diaperCount++;
        break;
      case 'water':
        waterMl += e.amount;
        break;
    }
  }
  final bottle = imperial
      ? '${trimNumber(bottleMl / mlPerFlOz, decimals: 1)} fl oz'
      : '${trimNumber(bottleMl, decimals: 0)} ml';
  final water = imperial
      ? '${trimNumber(waterMl / mlPerFlOz, decimals: 1)} fl oz'
      : '${trimNumber(waterMl, decimals: 0)} ml';
  return '瓶喂 $bottle｜喂奶 $feedCount 次｜睡眠 ${durationText(sleepMin)}'
      '｜尿裤 $diaperCount 次｜饮水 $water';
}

/// 一条明细：`08:10 喂奶 · 瓶喂 120 ml`。
String _detailLine(
  Entry e, {
  required bool imperial,
  required Map<String, String> customLabels,
}) {
  final title = e.category == 'custom'
      ? (customLabels[e.customCategoryId] ?? entryTitle(e))
      : entryTitle(e);
  final value = entryValue(e, imperial: imperial);
  final attrs = e.attrs.values
      .where((v) => v.isNotEmpty && !title.contains(v))
      .toList();
  final line = '${clockOf(e.dateTime)} $title';
  if (value == '—' || value.isEmpty) {
    return attrs.isEmpty ? line : '$line · ${attrs.join(' · ')}';
  }
  return '$line $value${attrs.isEmpty ? '' : ' · ${attrs.join(' · ')}'}';
}
