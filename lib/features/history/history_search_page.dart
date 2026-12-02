import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/format/entry_text.dart';
import '../../core/theme/tokens.dart';
import '../../core/theme/yaya_theme.dart';
import '../../core/time/day_window.dart';
import '../../data/dao/entry_dao.dart';
import '../../data/models/entry.dart';
import '../../l10n/formats.dart';
import '../../l10n/names.dart';
import '../../l10n/tr.dart';
import '../../state/app_scope.dart';
import '../../state/app_state.dart';
import '../../widgets/m_card.dart';
import '../record/entry_brief_sheet.dart';
import '../record/record_sheet.dart';

/// 打开全库检索。新路由不在 AppScope 子树里，先把状态注入进去，
/// 这样检索页里的记录表单仍能读写同一份 AppState。
Future<void> openHistorySearch(BuildContext context) {
  final state = AppScope.of(context);
  final reminders = AppScope.remindersOf(context);
  return Navigator.of(context, rootNavigator: true).push(
    MaterialPageRoute<void>(
      builder: (_) => AppScope(
        state: state,
        reminders: reminders,
        child: const HistorySearchPage(),
      ),
    ),
  );
}

enum _DatePreset { all, week, month, year, custom }

class HistorySearchPage extends StatefulWidget {
  const HistorySearchPage({super.key});

  @override
  State<HistorySearchPage> createState() => _HistorySearchPageState();
}

class _HistorySearchPageState extends State<HistorySearchPage> {
  final TextEditingController _keyword = TextEditingController();
  final Set<String> _categories = <String>{};
  _DatePreset _preset = _DatePreset.all;
  DateTimeRange? _customRange;
  bool _onlyAttachment = false;
  String _operator = '';
  Timer? _debounce;
  int _seq = 0;
  bool _loading = false;
  List<Entry> _results = const [];

  @override
  void initState() {
    super.initState();
    _keyword.addListener(_onKeywordChanged);
    WidgetsBinding.instance.addPostFrameCallback((_) => _search());
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _keyword.dispose();
    super.dispose();
  }

  void _onKeywordChanged() {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 250), _search);
  }

  EntrySearchFilter _buildFilter(AppState state) {
    var from = '';
    var to = '';
    switch (_preset) {
      case _DatePreset.all:
        break;
      case _DatePreset.week:
        from = state.dayKeysOf(7).first;
        break;
      case _DatePreset.month:
        from = state.dayKeysOf(30).first;
        break;
      case _DatePreset.year:
        from = calendarKey(DateTime(state.now.year, 1, 1));
        break;
      case _DatePreset.custom:
        final range = _customRange;
        if (range != null) {
          from = calendarKey(range.start);
          to = calendarKey(range.end);
        }
        break;
    }
    return EntrySearchFilter(
      keyword: _keyword.text,
      categoryKeys: _categories,
      fromDayKey: from,
      toDayKey: to,
      onlyWithAttachment: _onlyAttachment,
      operator: _operator,
    );
  }

  Future<void> _search() async {
    final state = AppScope.of(context);
    final seq = ++_seq;
    setState(() => _loading = true);
    final list = await state.searchEntries(_buildFilter(state));
    if (!mounted || seq != _seq) return;
    setState(() {
      _results = list;
      _loading = false;
    });
  }

  Future<void> _pickRange() async {
    final now = AppScope.of(context).now;
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(now.year - 12),
      lastDate: DateTime(now.year + 1, 12, 31),
      initialDateRange: _customRange,
    );
    if (picked == null) return;
    setState(() {
      _customRange = picked;
      _preset = _DatePreset.custom;
    });
    await _search();
  }

  void _setPreset(_DatePreset preset) {
    if (preset == _DatePreset.custom) {
      unawaited(_pickRange());
      return;
    }
    setState(() {
      _preset = preset;
      _customRange = null;
    });
    unawaited(_search());
  }

  void _toggleCategory(String key) {
    setState(() {
      if (!_categories.remove(key)) _categories.add(key);
    });
    unawaited(_search());
  }

  Future<void> _openEntry(Entry entry) async {
    final state = AppScope.of(context);
    final edit = await showEntryBriefSheet(
      context,
      category: state.categoryKeyOf(entry),
      entry: entry,
      imperial: state.isImperial,
    );
    if (edit != true || !mounted) return;
    await openRecordSheet(
      context,
      category: state.categoryKeyOf(entry),
      entry: entry,
    );
    if (mounted) await _search();
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final t = context.tokens;
    final items = _flatten(_results);

    return Scaffold(
      backgroundColor: t.bg,
      appBar: AppBar(
        backgroundColor: t.bg,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        title: Text(tr('记录检索'), style: YayaText.display(t, 17)),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(13, 4, 13, 0),
            child: _filters(t, state),
          ),
          if (_loading) const LinearProgressIndicator(minHeight: 2),
          Expanded(
            child: items.isEmpty
                ? _empty(t)
                : ListView.builder(
                    padding: const EdgeInsets.fromLTRB(13, 9, 13, 32),
                    itemCount: items.length + (_results.length >= 300 ? 1 : 0),
                    itemBuilder: (context, i) {
                      if (i == items.length) {
                        return Padding(
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          child: Text(
                            tr('最多显示 300 条，请加关键词缩小范围。'),
                            textAlign: TextAlign.center,
                            style: YayaText.body(t, 11.5, color: t.muted),
                          ),
                        );
                      }
                      final item = items[i];
                      if (item is String) return _dayHeader(t, item);
                      return _entryTile(t, state, item as Entry);
                    },
                  ),
          ),
        ],
      ),
    );
  }

  Widget _filters(AppTokens t, AppState state) {
    final categories = [
      ...state.allCategoryKeys,
      if (!state.allCategoryKeys.contains('journal')) 'journal',
    ];
    return MCard(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            controller: _keyword,
            style: YayaText.body(t, 13.5),
            decoration: InputDecoration(
              isDense: true,
              hintText: tr('搜索备注、药品、疫苗或属性'),
              hintStyle: YayaText.body(t, 12.5, color: t.muted),
              prefixIcon: const Icon(Icons.search, size: 18),
              suffixIcon: _keyword.text.isEmpty
                  ? null
                  : IconButton(
                      icon: const Icon(Icons.close, size: 16),
                      onPressed: () => _keyword.clear(),
                    ),
              filled: true,
              fillColor: t.bg,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: BorderSide(color: t.border),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: BorderSide(color: t.border),
              ),
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 10,
                vertical: 10,
              ),
            ),
          ),
          const SizedBox(height: 9),
          Wrap(
            spacing: 6,
            runSpacing: 4,
            children: [
              for (final preset in _DatePreset.values)
                ChoiceChip(
                  label: Text(_presetLabel(preset)),
                  selected: _preset == preset,
                  onSelected: (_) => _setPreset(preset),
                  visualDensity: VisualDensity.compact,
                  labelStyle: YayaText.body(t, 11.5),
                ),
            ],
          ),
          const SizedBox(height: 4),
          Wrap(
            spacing: 6,
            runSpacing: 2,
            children: [
              for (final key in categories)
                FilterChip(
                  label: Text(_categoryLabel(state, key)),
                  selected: _categories.contains(key),
                  onSelected: (_) => _toggleCategory(key),
                  visualDensity: VisualDensity.compact,
                  labelStyle: YayaText.body(t, 11.5),
                ),
            ],
          ),
          const SizedBox(height: 2),
          Row(
            children: [
              Expanded(
                child: SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  dense: true,
                  title: Text(
                    tr('仅含有附件的记录'),
                    style: YayaText.body(t, 12),
                  ),
                  value: _onlyAttachment,
                  onChanged: (v) {
                    setState(() => _onlyAttachment = v);
                    unawaited(_search());
                  },
                ),
              ),
              if (state.operatorOptions.length > 1)
                DropdownButton<String>(
                  value: _operator,
                  underline: const SizedBox.shrink(),
                  style: YayaText.body(t, 12, color: t.fg),
                  items: [
                    DropdownMenuItem(value: '', child: Text(tr('全部记录人'))),
                    for (final name in state.operatorOptions)
                      DropdownMenuItem(
                        value: name,
                        child: Text(displayOperator(name)),
                      ),
                  ],
                  onChanged: (v) {
                    setState(() => _operator = v ?? '');
                    unawaited(_search());
                  },
                ),
            ],
          ),
        ],
      ),
    );
  }

  String _presetLabel(_DatePreset preset) {
    switch (preset) {
      case _DatePreset.all:
        return tr('全部时间');
      case _DatePreset.week:
        return tr('近 7 天');
      case _DatePreset.month:
        return tr('近 30 天');
      case _DatePreset.year:
        return tr('今年');
      case _DatePreset.custom:
        final r = _customRange;
        return r == null
            ? tr('自定义')
            : '${fmtMonthDayCompact(r.start)} – ${fmtMonthDayCompact(r.end)}';
    }
  }

  String _categoryLabel(AppState state, String key) {
    if (!key.startsWith('custom:')) return displayCategoryLabel(key);
    final cat = state.customCategoryById(key.substring(7));
    return cat?.label ?? tr('自定义记录');
  }

  List<Object> _flatten(List<Entry> entries) {
    final out = <Object>[];
    String? lastDay;
    for (final e in entries) {
      if (e.dayKey != lastDay) {
        lastDay = e.dayKey;
        out.add(e.dayKey);
      }
      out.add(e);
    }
    return out;
  }

  Widget _dayHeader(AppTokens t, String dayKey) {
    final date = DateTime.tryParse(dayKey);
    final label = date == null
        ? dayKey
        : '${fmtMonthDay(date)} · ${fmtWeekday(date)}';
    final count = _results.where((e) => e.dayKey == dayKey).length;
    return Padding(
      padding: const EdgeInsets.fromLTRB(2, 14, 2, 6),
      child: Row(
        children: [
          Text(label, style: YayaText.body(t, 12.5, weight: FontWeight.w600)),
          const SizedBox(width: 6),
          Text(
            tr('共 {n} 条', {'n': count}),
            style: YayaText.mono(t, 10.5, color: t.muted),
          ),
        ],
      ),
    );
  }

  Widget _entryTile(AppTokens t, AppState state, Entry entry) {
    final key = state.categoryKeyOf(entry);
    final color = t.category(key.startsWith('custom:') ? 'custom' : key);
    final at = DateTime.fromMillisecondsSinceEpoch(
      entry.isSpan ? entry.endTs! : entry.ts,
    );
    final kw = _keyword.text.trim();
    final meta = entryMeta(entry);

    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      decoration: BoxDecoration(
        color: t.surface,
        border: Border.all(color: t.border.withValues(alpha: 0.5)),
        borderRadius: BorderRadius.circular(12),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => _openEntry(entry),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 9),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                margin: const EdgeInsets.only(top: 5),
                width: 7,
                height: 7,
                decoration: BoxDecoration(color: color, shape: BoxShape.circle),
              ),
              const SizedBox(width: 8),
              Text(
                clockOf(at),
                style: YayaText.mono(t, 11, color: t.muted),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _highlight(t, entryTitle(entry), kw, 12.5),
                    if (meta.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      _highlight(t, meta, kw, 11.5, muted: true),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 6),
              Text(
                entryValue(entry, imperial: state.isImperial),
                style: YayaText.mono(t, 11.5, color: t.fg),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _highlight(
    AppTokens t,
    String text,
    String keyword,
    double size, {
    bool muted = false,
  }) {
    final base = YayaText.body(
      t,
      size,
      color: muted ? t.muted : t.fg,
      height: 1.35,
    );
    if (keyword.isEmpty || text.isEmpty) return Text(text, style: base);
    final lower = text.toLowerCase();
    final kw = keyword.toLowerCase();
    final spans = <TextSpan>[];
    var start = 0;
    while (true) {
      final idx = lower.indexOf(kw, start);
      if (idx < 0) {
        spans.add(TextSpan(text: text.substring(start)));
        break;
      }
      if (idx > start) spans.add(TextSpan(text: text.substring(start, idx)));
      spans.add(
        TextSpan(
          text: text.substring(idx, idx + kw.length),
          style: TextStyle(
            color: t.fg,
            fontWeight: FontWeight.w600,
            backgroundColor: t.sun.withValues(alpha: 0.35),
          ),
        ),
      );
      start = idx + kw.length;
    }
    return Text.rich(TextSpan(children: spans), style: base);
  }

  Widget _empty(AppTokens t) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.search_off, size: 30, color: t.muted),
            const SizedBox(height: 10),
            Text(
              tr('没有找到相关记录'),
              style: YayaText.body(t, 13, weight: FontWeight.w600),
            ),
            const SizedBox(height: 4),
            Text(
              tr('换个关键词，或放宽类别与日期范围。'),
              textAlign: TextAlign.center,
              style: YayaText.body(t, 12, color: t.muted, height: 1.4),
            ),
          ],
        ),
      ),
    );
  }
}
