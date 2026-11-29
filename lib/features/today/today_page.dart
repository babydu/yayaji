import 'package:flutter/material.dart';

import '../../core/format/entry_text.dart';
import '../../core/stats/day_summary.dart';
import '../../core/theme/tokens.dart';
import '../../core/theme/yaya_theme.dart';
import '../../core/time/day_window.dart';
import '../../data/models/entry.dart';
import '../../state/app_scope.dart';
import '../../state/app_state.dart';
import '../../widgets/baby_avatar.dart';
import '../../widgets/day_timeline.dart';
import '../../widgets/m_card.dart';
import '../../widgets/m_log_list.dart';
import '../../widgets/m_note.dart';
import '../../widgets/m_stat_grid.dart';
import '../../widgets/m_toast.dart';
import '../../widgets/yaya_logo.dart';
import '../record/entry_brief_sheet.dart';
import '../record/record_sheet.dart';
import '../share/day_share_options_sheet.dart';
import '../share/day_share_service.dart';

/// 今日 / 历史某一天共用一套「当天」视图。
/// 左右滑动切换相邻日期，日期条可跳到任意一天。
class TodayPage extends StatefulWidget {
  const TodayPage({
    super.key,
    this.onOpenProfile,
    this.onLogoTap,
    this.onLogoLongPress,
  });

  /// 合并顶栏里的宝宝信息点按后跳到「我的」。
  final VoidCallback? onOpenProfile;

  /// 点 logo 回今日页顶部。
  final VoidCallback? onLogoTap;

  /// 长按 logo 的隐藏玩法：成长一瞥。
  final VoidCallback? onLogoLongPress;

  @override
  State<TodayPage> createState() => _TodayPageState();
}

class _TodayPageState extends State<TodayPage> {
  /// 索引 0 是今天，往后依次是昨天、前天…；最多往回翻 10 年。
  static const int _maxBack = 3650;

  late final PageController _pages = PageController(initialPage: 0);

  int _index = 0;
  String _todayKey = '';
  String _dayKey = '';
  String? _cacheBabyId;

  bool _opening = false;
  bool _sharing = false;
  String? _selectedId;
  int _visible = 12;

  /// 历史日按需加载后缓存，滑动来回不重复查库。
  final Map<String, List<Entry>> _dayCache = {};
  final Set<String> _loadingDays = {};

  /// 时间轴要前后各多一天，才能画出跨夜时段在本窗口的那一段。
  final Map<String, List<Entry>> _aroundCache = {};
  final Set<String> _loadingAround = {};

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  String _keyOf(int index) => shiftDayKey(_todayKey, -index);

  /// 宝宝切换或跨天时重置到「今天」，并清掉上一个宝宝的历史缓存。
  void _syncContext(AppState state) {
    final babyId = state.baby?.id;
    // 还没有宝宝时 babyId 与 _cacheBabyId 都是 null，必须靠首帧标记兜住。
    final firstBuild = _todayKey.isEmpty;
    final dayChanged = !firstBuild && _todayKey != state.todayKey;
    if (!firstBuild && babyId == _cacheBabyId && !dayChanged) return;
    _cacheBabyId = babyId;
    _todayKey = state.todayKey;
    _dayCache.clear();
    _loadingDays.clear();
    _aroundCache.clear();
    _loadingAround.clear();
    _index = 0;
    _dayKey = _todayKey;
    _selectedId = null;
    _visible = 12;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _pages.hasClients) _pages.jumpToPage(0);
    });
  }

  void _jumpTo(int index) {
    final target = index.clamp(0, _maxBack);
    if (!_pages.hasClients) return;
    _pages.animateToPage(
      target,
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOutCubic,
    );
  }

  void _onPageChanged(int index) {
    setState(() {
      _index = index;
      _dayKey = _keyOf(index);
      _selectedId = null;
      _visible = 12;
    });
  }

  void _ensureDay(String key) {
    if (key == _todayKey ||
        _dayCache.containsKey(key) ||
        _loadingDays.contains(key)) {
      return;
    }
    _loadingDays.add(key);
    AppScope.of(context)
        .entriesOn(key)
        .then((list) {
          if (!mounted) return;
          setState(() {
            _dayCache[key] = list;
            _loadingDays.remove(key);
          });
        })
        .catchError((_) {
          if (mounted) setState(() => _loadingDays.remove(key));
        });
  }

  void _ensureAround(String key) {
    if (_aroundCache.containsKey(key) || _loadingAround.contains(key)) return;
    _loadingAround.add(key);
    AppScope.of(context)
        .entriesAround(key)
        .then((list) {
          if (!mounted) return;
          setState(() {
            _aroundCache[key] = list;
            _loadingAround.remove(key);
          });
        })
        .catchError((_) {
          if (mounted) setState(() => _loadingAround.remove(key));
        });
  }

  Future<void> _refreshCurrent() async {
    final state = AppScope.of(context);
    final key = _dayKey;
    // 今日数据由 AppState 在写操作后统一刷新（含相邻日），这里不重复查库。
    if (key == state.todayKey) return;
    final list = await state.entriesOn(key);
    if (!mounted) return;
    setState(() {
      _dayCache[key] = list;
      _aroundCache.remove(key);
    });
  }

  /// 时间轴数据 = 当天记录 + 相邻两天里跨进当天窗口的时段（按 id 去重）。
  List<Entry> _mergeEntries(List<Entry> base, List<Entry> around) {
    if (around.isEmpty) return base;
    final seen = {for (final e in base) e.id};
    return [
      ...base,
      for (final e in around)
        if (seen.add(e.id)) e,
    ];
  }

  /// 快捷格只有一个动作：打开该类别的新建表单。
  /// 表单会按上一次同类记录预填类型/用量/性状，时间默认现在，确认后才写库。
  Future<void> _openForm(String category, {Entry? entry}) async {
    if (_opening) return;
    _opening = true;
    try {
      final saved = await openRecordSheet(
        context,
        category: category,
        entry: entry,
      );
      if (saved != true || !mounted) return;
      // 改写或换日之后，历史缓存可能过期，直接清掉再补当前页。
      _dayCache.clear();
      _aroundCache.clear();
      await _refreshCurrent();
      if (!mounted) return;
      showToast(context, entry == null ? '已保存记录' : '已更新记录');
    } finally {
      _opening = false;
    }
  }

  /// 点时间轴上的记录：底部弹出这条记录的简要面板，可直接查看并编辑。
  Future<void> _openEntryBrief(String category, Entry entry) async {
    final state = AppScope.of(context);
    setState(() => _selectedId = entry.id);
    final edit = await showEntryBriefSheet(
      context,
      category: category,
      entry: entry,
      imperial: state.isImperial,
    );
    if (!mounted) return;
    if (edit == true) await _openForm(category, entry: entry);
    if (mounted) setState(() => _selectedId = null);
  }

  Future<void> _deleteSelected(Entry entry) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('删除这条记录？'),
        content: Text('${entryTitle(entry)} 删除后无法恢复。'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(
              '删除',
              style: TextStyle(color: Theme.of(ctx).colorScheme.error),
            ),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    final state = AppScope.of(context);
    try {
      await state.deleteEntry(entry.id);
      if (!mounted) return;
      _dayCache.clear();
      _aroundCache.clear();
      setState(() => _selectedId = null);
      await _refreshCurrent();
      if (!mounted) return;
      showToast(context, '已删除：${entryTitle(entry)}');
    } catch (_) {
      if (mounted) showToast(context, '删除失败，记录还在', error: true);
    }
  }

  /// 分享当前查看的那一天：先勾选内容，再生成文字 + 长图，只带当前宝宝。
  Future<void> _shareDay(
    String dayKey,
    List<Entry> entries,
    bool isToday,
  ) async {
    if (_sharing) return;
    final state = AppScope.of(context);
    if (state.baby == null) return;
    final customLabels = {
      for (final c in state.customCategories) c.id: c.label,
    };
    final options = await showDayShareOptions(
      context,
      dayKey: dayKey,
      entries: entries,
      isToday: isToday,
      customLabels: customLabels,
    );
    if (options == null || !mounted) return;
    _sharing = true;
    try {
      await shareDayReport(
        context: context,
        baby: state.baby,
        dayKey: dayKey,
        entries: entries,
        isToday: isToday,
        imperial: state.isImperial,
        customLabels: customLabels,
        options: options,
      );
    } catch (_) {
      if (mounted) showToast(context, '分享失败，请稍后再试', error: true);
    } finally {
      _sharing = false;
    }
  }

  Future<void> _pickDate() async {
    final today = parseDayKey(_todayKey);
    final current = parseDayKey(_dayKey);
    if (today == null || current == null) return;
    final picked = await showDatePicker(
      context: context,
      initialDate: current.isAfter(today) ? today : current,
      firstDate: DateTime(2018, 1, 1),
      lastDate: today,
      helpText: '选择要查看的日期',
    );
    if (picked == null || !mounted) return;
    final diff = today
        .difference(DateTime(picked.year, picked.month, picked.day))
        .inDays;
    _jumpTo(diff);
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    _syncContext(state);
    final t = context.tokens;

    return Column(
      children: [
        _header(context, state),
        Expanded(
          child: PageView.builder(
            controller: _pages,
            // 默认右滑看前一天：反向排布后，索引 1（昨天）落在左侧。
            reverse: state.dateSwipeRightForPrev,
            itemCount: _maxBack + 1,
            onPageChanged: _onPageChanged,
            itemBuilder: (context, index) {
              final key = _keyOf(index);
              final isToday = index == 0;
              final entries = isToday ? state.todayEntries : _dayCache[key];
              if (!isToday && entries == null) {
                _ensureDay(key);
                return Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text(
                      '正在读取这一天的记录…',
                      style: YayaText.body(t, 12, color: t.muted),
                    ),
                  ),
                );
              }
              if (!isToday) _ensureAround(key);
              final around = isToday ? state.todayAroundEntries : _aroundCache[key];
              return _DayView(
                key: ValueKey(key),
                dayKey: key,
                isToday: isToday,
                entries: entries ?? const [],
                timelineEntries: _mergeEntries(entries ?? const [],
                    around ?? const []),
                state: state,
                selectedId: _selectedId,
                visible: _visible,
                onTap: (e) => setState(
                  () => _selectedId = _selectedId == e.id ? null : e.id,
                ),
                onTimelineTap: (e) =>
                    _openEntryBrief(state.categoryKeyOf(e), e),
                onEdit: (category, entry) =>
                    _openForm(category, entry: entry),
                onDelete: _deleteSelected,
                onMore: () => setState(() => _visible += 12),
                onShare: () => _shareDay(key, entries ?? const [], isToday),
              );
            },
          ),
        ),
      ],
    );
  }

  /// 合并顶栏：左边宝宝信息（点按进「我的」），右边日期切换。
  /// 左右两栏等宽（都是 Expanded），中间的 logo 才会精确落在屏幕中线，
  /// 不会因两侧内容宽窄不同被挤偏。
  Widget _header(BuildContext context, AppState state) {
    final t = context.tokens;
    final baby = state.baby;
    final date = parseDayKey(_dayKey) ?? DateTime.now();
    final prefix = switch (_index) {
      0 => '今天',
      1 => '昨天',
      2 => '前天',
      _ => _weekdayOf(date),
    };

    return Container(
      color: t.surface,
      child: SafeArea(
        bottom: false,
        child: LayoutBuilder(
          builder: (context, box) {
            // 窄屏 / 大字号时收掉龄期与「今天」前缀，优先保证日期可读。
            final hideAge = box.maxWidth < 420;
            final hidePrefix = box.maxWidth < 360;
            return SizedBox(
              height: 52,
              child: Row(
                children: [
                  // 左右两侧留白对称（各 4），加上两侧都是等宽的 Expanded，
                  // 中间 44 宽的 logo 槽才能正对屏幕中线。
                  const SizedBox(width: 4),
                  Expanded(
                    child: InkWell(
                      key: const ValueKey('header-profile'),
                      borderRadius: BorderRadius.circular(10),
                      onTap: widget.onOpenProfile,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 4,
                          vertical: 6,
                        ),
                        child: Row(
                          children: [
                            BabyAvatar(baby: baby, size: 24),
                            const SizedBox(width: 8),
                            Flexible(
                              child: Text(
                                baby?.name ?? '未建档案',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: YayaText.display(t, 15, height: 1),
                              ),
                            ),
                            if (!hideAge) ...[
                              const SizedBox(width: 6),
                              Flexible(
                                child: Text(
                                  baby == null
                                      ? '建立档案'
                                      : state.ageLabel,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: YayaText.mono(
                                    t,
                                    10.5,
                                    color: t.muted,
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ),
                  // 中间固定 44 宽的 logo 槽；左右同为 Expanded，位置不随两侧内容浮动。
                  SizedBox(
                    width: 44,
                    child: Center(
                      child: YayaLogo(
                        key: const ValueKey('header-logo'),
                        size: 26,
                        onTap: widget.onLogoTap ?? () {},
                        onLongPress: widget.onLogoLongPress,
                      ),
                    ),
                  ),
                  Expanded(
                    child: Align(
                      alignment: Alignment.centerRight,
                      child: Tooltip(
                        message: '选择日期',
                        child: InkWell(
                          borderRadius: BorderRadius.circular(9),
                          onTap: _pickDate,
                          child: Container(
                            height: 28,
                            padding: const EdgeInsets.symmetric(horizontal: 5),
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: t.fgSoft,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: AnimatedSwitcher(
                              duration: const Duration(milliseconds: 180),
                              switchInCurve: Curves.easeOutCubic,
                              switchOutCurve: Curves.easeInCubic,
                              layoutBuilder: (current, previous) => Stack(
                                alignment: Alignment.center,
                                children: [
                                  for (final child in previous) child,
                                  ?current,
                                ],
                              ),
                              transitionBuilder: (child, animation) =>
                                  FadeTransition(
                                opacity: animation,
                                child: SlideTransition(
                                  position: Tween<Offset>(
                                    begin: const Offset(0, 0.28),
                                    end: Offset.zero,
                                  ).animate(animation),
                                  child: child,
                                ),
                              ),
                              child: Row(
                                key: ValueKey('date-$_dayKey'),
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  if (!hidePrefix) ...[
                                    Text(
                                      prefix,
                                      style: YayaText.display(
                                        t,
                                        11,
                                        height: 1.0,
                                      ),
                                    ),
                                    const SizedBox(width: 3),
                                  ],
                                  // 月/日写成 3/18：比「3月18日」短一截，
                                  // 斜杠分隔月日，配合前缀不会歧义。
                                  Text(
                                    '${date.month}/${date.day}',
                                    style: YayaText.mono(
                                      t,
                                      12,
                                      color: t.muted,
                                      height: 1.0,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 4),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

String _weekdayOf(DateTime date) {
  const names = ['周一', '周二', '周三', '周四', '周五', '周六', '周日'];
  return names[date.weekday - 1];
}

class _DayView extends StatelessWidget {
  const _DayView({
    super.key,
    required this.dayKey,
    required this.isToday,
    required this.entries,
    required this.timelineEntries,
    required this.state,
    required this.selectedId,
    required this.visible,
    required this.onTap,
    required this.onTimelineTap,
    required this.onEdit,
    required this.onDelete,
    required this.onMore,
    required this.onShare,
  });

  final String dayKey;
  final bool isToday;
  final List<Entry> entries;

  /// 时间轴额外包含相邻两天里跨进本窗口的时段，不参与当天的列表与统计。
  final List<Entry> timelineEntries;

  final AppState state;
  final String? selectedId;
  final int visible;
  final ValueChanged<Entry> onTap;
  final ValueChanged<Entry> onTimelineTap;
  final void Function(String category, Entry entry) onEdit;
  final ValueChanged<Entry> onDelete;
  final VoidCallback onMore;
  final VoidCallback onShare;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final totals = DayTotals.of(entries);
    final selectedIndex = selectedId == null
        ? -1
        : entries.indexWhere((e) => e.id == selectedId);
    final selected = selectedIndex < 0 ? null : entries[selectedIndex];
    final shown = entries.take(visible).toList();
    final summaryRows = daySummaryRows(
      entries,
      imperial: state.isImperial,
      customLabels: {for (final c in state.customCategories) c.id: c.label},
    );
    final date = parseDayKey(dayKey);
    final showSummary =
        state.summaryOn &&
        summaryRows.isNotEmpty &&
        (isToday ? !state.summaryDismissed : true);

    return SingleChildScrollView(
      key: PageStorageKey('day-$dayKey'),
      padding: const EdgeInsets.fromLTRB(13, 13, 13, 92),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          GestureDetector(
            key: const ValueKey('overview-share'),
            behavior: HitTestBehavior.opaque,
            onLongPress: onShare,
            child: Semantics(
              label: isToday ? '长按分享今天' : '长按分享这一天',
              child: MCard(
                title: isToday ? '今日概览' : '当日概览',
                meta: state.hasSampleData
                    ? '含示例 · ${_metaOf(date)}'
                    : _metaOf(date),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                MStatGrid(
                  stats: [
                    MStat(
                      value: state.isImperial
                          ? trimNumber(totals.bottleMl / mlPerFlOz, decimals: 1)
                          : trimNumber(totals.bottleMl, decimals: 0),
                      label: state.isImperial ? '瓶喂 fl oz' : '瓶喂 ml',
                    ),
                    MStat(value: '${totals.feedCount}', label: '喂奶次'),
                    MStat(
                      value: (totals.sleepMin / 60).toStringAsFixed(1),
                      label: '睡眠 h',
                    ),
                    MStat(value: '${totals.diaperCount}', label: '尿裤次'),
                  ],
                ),
                const SizedBox(height: 8),
                Text.rich(
                  TextSpan(
                    style: YayaText.body(t, 11.5, color: t.muted, height: 1.5),
                    children: [
                      TextSpan(
                        text:
                            '瓶喂量只算能记毫升数的奶液（配方奶 / 瓶喂母乳），母乳亲喂按分钟另算，${isToday ? '今日' : '当天'} ',
                      ),
                      TextSpan(
                        text: '${totals.breastMin}',
                        style: YayaText.mono(
                          t,
                          11.5,
                          color: t.fg,
                          weight: FontWeight.w600,
                        ),
                      ),
                      TextSpan(text: ' 分。${isToday ? '今日' : '当天'}饮水 '),
                      TextSpan(
                        text: state.isImperial
                            ? trimNumber(
                                totals.waterMl / mlPerFlOz,
                                decimals: 1,
                              )
                            : trimNumber(totals.waterMl, decimals: 0),
                        style: YayaText.mono(
                          t,
                          11.5,
                          color: t.fg,
                          weight: FontWeight.w600,
                        ),
                      ),
                      TextSpan(text: state.isImperial ? ' fl oz' : ' ml'),
                      const TextSpan(text: '，户外日晒 '),
                      TextSpan(
                        text: '${totals.sunMin}',
                        style: YayaText.mono(
                          t,
                          11.5,
                          color: t.fg,
                          weight: FontWeight.w600,
                        ),
                      ),
                      const TextSpan(text: ' 分。'),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                MNote(
                  '以上数字由${isToday ? '今日' : '这一天'}全部记录实时汇总，不设任何隐藏基数。'
                  '长按概览可分享${isToday ? '今天' : '这一天'}。',
                  plain: true,
                  hintId: 'today.overview',
                ),
              ],
            ),
            ),
            ),
          ),
          Gap.v9,
          MCard(
            title: isToday ? '今日时间轴' : '当天时间轴',
            meta: '24 小时 · ${_hhmmOf(state.dayStartMinutes)} 起',
            child: DayTimeline(
              dayKey: dayKey,
              entries: timelineEntries,
              isToday: isToday,
              now: state.now,
              categoryOf: state.categoryKeyOf,
              imperial: state.isImperial,
              selectedId: selectedId,
              onTap: onTimelineTap,
              onEdit: onEdit,
            ),
          ),
          Gap.v9,
          if (showSummary) ...[
            MCard(
              title: isToday ? '今日小结' : '当日小结',
              meta: '${date?.month ?? ''} 月 ${date?.day ?? ''} 日',
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (var i = 0; i < summaryRows.length; i++)
                    Container(
                      padding: EdgeInsets.only(top: i == 0 ? 0 : 9, bottom: 5),
                      decoration: BoxDecoration(
                        border: i == 0
                            ? null
                            : Border(top: BorderSide(color: t.border)),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          SizedBox(
                            width: 58,
                            child: Text(
                              summaryRows[i].label,
                              style: YayaText.body(t, 12, color: t.muted),
                            ),
                          ),
                          Expanded(
                            child: Text(
                              summaryRows[i].text,
                              style: YayaText.body(t, 12.5, height: 1.45),
                            ),
                          ),
                        ],
                      ),
                    ),
                  const SizedBox(height: 6),
                  if (state.hintVisible('today.summary'))
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Text(
                            '只算「${state.baby?.name ?? '宝宝'}」'
                            '${isToday ? '今天' : '${date?.month ?? ''} 月 ${date?.day ?? ''} 日'}'
                            '（每天 ${_hhmmOf(state.dayStartMinutes)} 起算）的记录；没记的类别不显示。',
                            style: YayaText.body(
                              t,
                              11,
                              color: t.muted,
                              height: 1.45,
                            ),
                          ),
                        ),
                        const SizedBox(width: 4),
                        const HintDismissButton('today.summary'),
                      ],
                    ),
                  if (isToday)
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton(
                        onPressed: state.dismissSummary,
                        child: const Text('知道了'),
                      ),
                    ),
                ],
              ),
            ),
            Gap.v9,
          ],
          MCard(
            title: isToday ? '今日记录' : '当天记录',
            meta: '${entries.length} 条',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (selected != null) _selectionBar(context, selected),
                MLogList(
                  entries: shown,
                  imperial: state.isImperial,
                  selectedId: selectedId,
                  emptyText: isToday ? '今天还没有记录' : '这一天没有记录',
                  onTap: onTap,
                  onLongPress: (e) => onEdit(state.categoryKeyOf(e), e),
                ),
                if (entries.length > shown.length)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: TextButton(
                      onPressed: onMore,
                      child: Text(
                        '显示更多（还有 ${entries.length - shown.length} 条）',
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 9),
          MNote(
            '育儿日以 ${_hhmmOf(state.dayStartMinutes)} 为界；跨夜记录按结束时刻归属。'
            '数据只保存在本机，${isToday ? '今日' : '这一天'}共 ${entries.length} 条记录。',
            hintId: 'today.footer',
          ),
        ],
      ),
    );
  }

  String _metaOf(DateTime? date) {
    if (isToday) return state.ageLabel;
    if (date == null) return '';
    final birth = state.baby?.birth ?? '';
    final age = birth.isEmpty
        ? 0
        : ageDaysOf(birth, now: date.add(const Duration(hours: 12)));
    return age > 0 ? '第 $age 天 · ${_weekdayOf(date)}' : _weekdayOf(date);
  }

  Widget _selectionBar(BuildContext context, Entry entry) {
    final t = context.tokens;
    return Container(
      margin: const EdgeInsets.only(bottom: 9),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: t.bg,
        border: Border.all(color: t.border),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              '已选中 ${clockOf(entry.dateTime)} ${entryTitle(entry)}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: YayaText.body(t, 12, color: t.fg, weight: FontWeight.w500),
            ),
          ),
          TextButton(
            onPressed: () => onEdit(state.categoryKeyOf(entry), entry),
            child: const Text('编辑'),
          ),
          TextButton(
            onPressed: () => onDelete(entry),
            child: Text(
              '删除',
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ),
          IconButton(
            onPressed: () => onTap(entry),
            icon: const Icon(Icons.close, size: 16),
            tooltip: '取消选中',
          ),
        ],
      ),
    );
  }
}

String _hhmmOf(int minutes) =>
    '${(minutes ~/ 60).toString().padLeft(2, '0')}:'
    '${(minutes % 60).toString().padLeft(2, '0')}';
