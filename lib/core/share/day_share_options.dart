import '../../data/models/entry.dart';
import 'day_share_stats.dart';

/// 分享长图里可勾选的内容分区。
enum ShareBlock {
  /// 关键数字：瓶喂、喂奶、睡眠、尿裤。
  overview,

  /// 分类统计：每类主数字 + 记录条数条形图，睡眠另带条带。
  charts,

  /// 当日的逐类小结。
  summary,

  /// 完整记录明细。
  details,
}

/// 一次分享的内容选择。
///
/// [categories] 只对 [ShareBlock.charts] 生效：用户可只分享睡眠与喂养，
/// 也可以连图表一起带走；[graph] 控制是否画条形图与睡眠条带。
/// 至少保留一项才能发起分享。
class DayShareOptions {
  const DayShareOptions({
    this.blocks = const {
      ShareBlock.overview,
      ShareBlock.charts,
      ShareBlock.summary,
      ShareBlock.details,
    },
    this.categories = const <String>{},
    this.graph = true,
  });

  final Set<ShareBlock> blocks;
  final Set<String> categories;

  /// 分类数据是否附带图表（条形图 / 睡眠条带）。
  final bool graph;

  bool has(ShareBlock block) => blocks.contains(block);

  bool get showsCategories => has(ShareBlock.charts) && categories.isNotEmpty;

  /// 是否绘制统计图表；关掉后仍保留分类数字。
  bool get showsGraph => showsCategories && graph;

  /// 什么都没选（或只选了分类数据但没有类别）时为 true，用于禁用分享按钮。
  bool get isEmpty =>
      !has(ShareBlock.overview) &&
      !has(ShareBlock.summary) &&
      !has(ShareBlock.details) &&
      !showsCategories;

  /// 默认全选，类别取当天真实出现过的类别。
  factory DayShareOptions.defaultsFor(Iterable<Entry> entries) {
    return DayShareOptions(categories: shareCategoryKeysOf(entries).toSet());
  }

  DayShareOptions copyWith({
    Set<ShareBlock>? blocks,
    Set<String>? categories,
    bool? graph,
  }) {
    return DayShareOptions(
      blocks: Set<ShareBlock>.unmodifiable(blocks ?? this.blocks),
      categories: Set<String>.unmodifiable(categories ?? this.categories),
      graph: graph ?? this.graph,
    );
  }

  DayShareOptions toggleBlock(ShareBlock block) {
    final next = Set<ShareBlock>.of(blocks);
    if (!next.remove(block)) next.add(block);
    return copyWith(blocks: next);
  }

  DayShareOptions toggleCategory(String key) {
    final next = Set<String>.of(categories);
    if (!next.remove(key)) next.add(key);
    return copyWith(categories: next);
  }

  DayShareOptions toggleGraph() => copyWith(graph: !graph);
}
