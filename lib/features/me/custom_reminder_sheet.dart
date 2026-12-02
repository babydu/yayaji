import 'package:flutter/material.dart';

import '../../core/notify/custom_reminder.dart';
import '../../core/theme/tokens.dart';
import '../../core/theme/yaya_theme.dart';
import '../../data/categories.dart';
import '../../l10n/names.dart';
import '../../l10n/tr.dart';
import '../../state/app_state.dart';

/// 新增 / 编辑一条自定义提醒。返回 null 表示取消。
Future<CustomReminder?> showCustomReminderSheet(
  BuildContext context, {
  required AppState state,
  CustomReminder? initial,
}) {
  return showModalBottomSheet<CustomReminder>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: context.tokens.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
    ),
    builder: (_) => _CustomReminderSheet(state: state, initial: initial),
  );
}

class _CustomReminderSheet extends StatefulWidget {
  const _CustomReminderSheet({required this.state, this.initial});

  final AppState state;
  final CustomReminder? initial;

  @override
  State<_CustomReminderSheet> createState() => _CustomReminderSheetState();
}

class _CustomReminderSheetState extends State<_CustomReminderSheet> {
  late String _category = widget.initial?.category ?? 'milk';
  late String _type = widget.initial?.type ?? '';
  late ReminderTrigger _trigger =
      widget.initial?.trigger ?? ReminderTrigger.interval;
  late final TextEditingController _interval = TextEditingController(
    text: '${widget.initial?.intervalMinutes ?? 150}',
  );
  late TimeOfDay _time = TimeOfDay(
    hour: widget.initial?.hour ?? 20,
    minute: widget.initial?.minute ?? 0,
  );
  late final Set<int> _weekdays = {...?widget.initial?.weekdays};

  @override
  void dispose() {
    _interval.dispose();
    super.dispose();
  }

  CategoryDef? get _def =>
      _category.startsWith('custom:') ? null : kCategories[_category];

  List<EntryType> get _types => _def?.types ?? const [];

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final bottom = MediaQuery.viewInsetsOf(context).bottom;
    return Padding(
      padding: EdgeInsets.fromLTRB(16, 14, 16, 14 + bottom),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    widget.initial == null ? tr('新增提醒') : tr('编辑提醒'),
                    style: YayaText.display(t, 16),
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close, size: 18),
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ],
            ),
            const SizedBox(height: 4),
            _label(t, tr('类别')),
            DropdownButtonFormField<String>(
              initialValue: _category,
              decoration: _decoration(t),
              items: [
                for (final key in _categoryOptions(widget.state))
                  DropdownMenuItem(
                    value: key,
                    child: Text(
                      key.startsWith('custom:')
                          ? (widget.state
                                    .customCategoryById(key.substring(7))
                                    ?.label ??
                                tr('自定义记录'))
                          : displayCategoryLabel(key),
                      style: YayaText.body(t, 13),
                    ),
                  ),
              ],
              onChanged: (v) {
                if (v == null) return;
                setState(() {
                  _category = v;
                  _type = '';
                });
              },
            ),
            if (_types.length > 1) ...[
              const SizedBox(height: 12),
              _label(t, tr('类型')),
              DropdownButtonFormField<String>(
                initialValue: _type,
                decoration: _decoration(t),
                items: [
                  DropdownMenuItem(
                    value: '',
                    child: Text(tr('全部类型'), style: YayaText.body(t, 13)),
                  ),
                  for (final type in _types)
                    DropdownMenuItem(
                      value: type.value,
                      child: Text(
                        displayType(type.value),
                        style: YayaText.body(t, 13),
                      ),
                    ),
                ],
                onChanged: (v) => setState(() => _type = v ?? ''),
              ),
            ],
            const SizedBox(height: 14),
            _label(t, tr('触发方式')),
            Wrap(
              spacing: 8,
              children: [
                ChoiceChip(
                  label: Text(tr('距上次记录')),
                  selected: _trigger == ReminderTrigger.interval,
                  onSelected: (_) =>
                      setState(() => _trigger = ReminderTrigger.interval),
                ),
                ChoiceChip(
                  label: Text(tr('每天固定时刻')),
                  selected: _trigger == ReminderTrigger.daily,
                  onSelected: (_) =>
                      setState(() => _trigger = ReminderTrigger.daily),
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (_trigger == ReminderTrigger.interval) ...[
              _label(t, tr('间隔（分钟）')),
              TextField(
                controller: _interval,
                keyboardType: TextInputType.number,
                style: YayaText.body(t, 13),
                decoration: _decoration(t),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 4,
                children: [
                  for (final m in const [60, 90, 120, 150, 180, 240])
                    ActionChip(
                      label: Text(tr('{n} 分钟', {'n': m})),
                      onPressed: () =>
                          setState(() => _interval.text = '$m'),
                    ),
                ],
              ),
            ] else
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(tr('提醒时刻'), style: YayaText.body(t, 13)),
                trailing: Text(
                  _fmtTime(_time),
                  style: YayaText.mono(t, 14, color: t.accent),
                ),
                onTap: () async {
                  final picked = await showTimePicker(
                    context: context,
                    initialTime: _time,
                  );
                  if (picked != null) setState(() => _time = picked);
                },
              ),
            const SizedBox(height: 12),
            _label(t, tr('重复')),
            Wrap(
              spacing: 6,
              runSpacing: 4,
              children: [
                for (var day = 1; day <= 7; day++)
                  FilterChip(
                    label: Text(tr(_weekdayLabels[day]!)),
                    selected: _weekdays.contains(day),
                    onSelected: (on) => setState(() {
                      if (on) {
                        _weekdays.add(day);
                      } else {
                        _weekdays.remove(day);
                      }
                    }),
                  ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              tr('不选表示每天；提醒只在 App 运行时检查。'),
              style: YayaText.body(t, 11, color: t.muted, height: 1.5),
            ),
            const SizedBox(height: 18),
            FilledButton(
              onPressed: _save,
              child: Text(tr('保存')),
            ),
          ],
        ),
      ),
    );
  }

  List<String> _categoryOptions(AppState state) {
    final out = <String>[...kCategoryOrder];
    for (final cat in state.customCategories) {
      out.add('custom:${cat.id}');
    }
    return out;
  }

  String? _validate() {
    if (_trigger == ReminderTrigger.interval) {
      final minutes = int.tryParse(_interval.text.trim());
      if (minutes == null || minutes < 15 || minutes > 720) {
        return tr('间隔请填 15–720 分钟');
      }
    }
    return null;
  }

  void _save() {
    final error = _validate();
    if (error != null) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(error)));
      return;
    }
    final rule = CustomReminder(
      id:
          widget.initial?.id ??
          'r${DateTime.now().microsecondsSinceEpoch.toRadixString(36)}',
      category: _category,
      type: _type,
      trigger: _trigger,
      intervalMinutes:
          int.tryParse(_interval.text.trim()) ?? 150,
      hour: _time.hour,
      minute: _time.minute,
      weekdays: _weekdays,
      enabled: widget.initial?.enabled ?? true,
    );
    Navigator.of(context).pop(rule);
  }

  InputDecoration _decoration(AppTokens t) => InputDecoration(
    isDense: true,
    filled: true,
    fillColor: t.bg,
    contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
    border: OutlineInputBorder(
      borderRadius: BorderRadius.circular(10),
      borderSide: BorderSide(color: t.border),
    ),
    enabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(10),
      borderSide: BorderSide(color: t.border),
    ),
  );

  Widget _label(AppTokens t, String text) => Padding(
    padding: const EdgeInsets.only(bottom: 6),
    child: Text(text, style: YayaText.body(t, 12, color: t.muted)),
  );

  String _fmtTime(TimeOfDay time) =>
      '${time.hour.toString().padLeft(2, '0')}:'
      '${time.minute.toString().padLeft(2, '0')}';

  static const Map<int, String> _weekdayLabels = {
    1: '周一',
    2: '周二',
    3: '周三',
    4: '周四',
    5: '周五',
    6: '周六',
    7: '周日',
  };
}
