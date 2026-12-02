import 'package:flutter/material.dart';

import '../../core/theme/tokens.dart';
import '../../core/theme/yaya_theme.dart';
import '../../data/models/custom_category.dart';
import '../../l10n/tr.dart';
import '../../state/app_state.dart';

/// 新建 / 编辑自定义类别。返回 true 表示确实写入或删除了数据。
Future<bool?> openCustomCategorySheet(
  BuildContext context, {
  required AppState state,
  CustomCategory? category,
}) {
  return showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => CustomCategorySheet(state: state, category: category),
  );
}

class CustomCategorySheet extends StatefulWidget {
  const CustomCategorySheet({super.key, required this.state, this.category});

  final AppState state;
  final CustomCategory? category;

  @override
  State<CustomCategorySheet> createState() => _CustomCategorySheetState();
}

class _CustomCategorySheetState extends State<CustomCategorySheet> {
  final _nameCtrl = TextEditingController();
  final _unitCtrl = TextEditingController();
  final _stepCtrl = TextEditingController();
  final _amountCtrl = TextEditingController();
  final _presetCtrl = TextEditingController();

  String _icon = kCustomIcons.first;
  String _color = kCustomColors.first;
  String _measure = 'count';
  bool _span = false;
  final List<double> _presets = [];
  String _error = '';
  bool _saving = false;

  bool get _isEdit => widget.category != null;

  @override
  void initState() {
    super.initState();
    final c = widget.category;
    if (c != null) {
      _nameCtrl.text = c.label;
      _icon = c.icon;
      _color = c.color;
      _measure = c.measure;
      _unitCtrl.text = c.unit;
      _stepCtrl.text = _fmt(c.step);
      _amountCtrl.text = _fmt(c.amount);
      _span = c.span;
      _presets.addAll(c.presets);
    } else {
      _applyMeasure('count');
    }
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _unitCtrl.dispose();
    _stepCtrl.dispose();
    _amountCtrl.dispose();
    _presetCtrl.dispose();
    super.dispose();
  }

  String _fmt(double v) =>
      v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(1);

  void _applyMeasure(String id) {
    final md = customMeasureOf(id);
    _measure = id;
    _unitCtrl.text = md.unit;
    _stepCtrl.text = _fmt(md.step);
    _amountCtrl.text = _fmt(md.amount);
    if (id != 'duration') _span = false;
  }

  void _applyTemplate(CustomTemplate tpl) {
    setState(() {
      _nameCtrl.text = tpl.label;
      _icon = tpl.icon;
      _color = tpl.color;
      _measure = tpl.measure;
      _unitCtrl.text = tpl.unit;
      _stepCtrl.text = _fmt(tpl.step);
      _amountCtrl.text = _fmt(tpl.amount);
      _span = tpl.span;
      _presets
        ..clear()
        ..addAll(tpl.presets);
    });
  }

  void _addPreset() {
    final v = double.tryParse(_presetCtrl.text.trim().replaceAll(',', '.'));
    if (v == null || !v.isFinite || v <= 0) {
      setState(() => _error = tr('常用数量请填一个大于 0 的数'));
      return;
    }
    if (_presets.contains(v)) {
      setState(() => _error = tr('这个常用数量已经有了'));
      return;
    }
    if (_presets.length >= kMaxCustomPresets) {
      setState(
        () => _error = tr('常用数量最多填 {n} 个', {'n': kMaxCustomPresets}),
      );
      return;
    }
    setState(() {
      _error = '';
      _presets.add(v);
      _presetCtrl.clear();
    });
  }

  Future<void> _save() async {
    if (_saving) return;
    setState(() {
      _saving = true;
      _error = '';
    });
    final step =
        double.tryParse(_stepCtrl.text.trim().replaceAll(',', '.')) ?? 0;
    final amount =
        double.tryParse(_amountCtrl.text.trim().replaceAll(',', '.')) ?? 0;
    final error = _isEdit
        ? await widget.state.updateCustomCategory(
            id: widget.category!.id,
            label: _nameCtrl.text,
            icon: _icon,
            color: _color,
            measure: _measure,
            unit: _unitCtrl.text,
            step: step,
            amount: amount,
            span: _span,
            presets: List<double>.from(_presets),
            home: widget.category!.home,
          )
        : await widget.state.addCustomCategory(
            label: _nameCtrl.text,
            icon: _icon,
            color: _color,
            measure: _measure,
            unit: _unitCtrl.text,
            step: step,
            amount: amount,
            span: _span,
            presets: List<double>.from(_presets),
            home: true,
          );
    if (!mounted) return;
    if (error != null) {
      setState(() {
        _saving = false;
        _error = error;
      });
      return;
    }
    Navigator.of(context).pop(true);
  }

  Future<void> _delete() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(tr('删除这个类别？')),
        content: Text(
          tr('「{name}」会从记录入口里消失，已经记过的条目不删，仍然能在时间线里查看和编辑。', {
            'name': widget.category!.label,
          }),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(tr('取消')),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(
              tr('删除'),
              style: TextStyle(color: Theme.of(ctx).colorScheme.error),
            ),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    await widget.state.deleteCustomCategory(widget.category!.id);
    if (!mounted) return;
    Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final height = MediaQuery.of(context).size.height;
    return Material(
      color: t.surface,
      borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
      clipBehavior: Clip.antiAlias,
      child: SizedBox(
        height: height * 0.9,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 8, 6),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      _isEdit ? tr('编辑自定义类别') : tr('新建自定义类别'),
                      style: YayaText.display(t, 17),
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(false),
                    icon: const Icon(Icons.close, size: 20),
                    tooltip: tr('关闭'),
                  ),
                ],
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
                children: [
                  if (!_isEdit) ...[
                    _hintBox(
                      t,
                      tr(
                        '这个类别用来记什么？\n'
                        '比如「拍嗝」记次数、「黄疸观察」记数值。'
                        '填好下面的名称和记法，以后就能像自带类别一样记录、看小结。',
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      tr('先用一个模板'),
                      style: YayaText.body(t, 12, color: t.muted),
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final tpl in kCustomTemplates)
                          _plainChip(
                            t,
                            '${tpl.icon} ${tr(tpl.label)}',
                            onTap: () => _applyTemplate(tpl),
                          ),
                      ],
                    ),
                    const SizedBox(height: 14),
                  ],
                  _label(t, tr('名称')),
                  const SizedBox(height: 6),
                  TextField(
                    controller: _nameCtrl,
                    maxLength: 8,
                    decoration: InputDecoration(
                      hintText: tr('例如：拍嗝、黄疸观察'),
                      counterText: '',
                    ),
                  ),
                  const SizedBox(height: 14),
                  _label(t, tr('图标')),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final icon in kCustomIcons)
                        _iconChip(icon, selected: icon == _icon),
                    ],
                  ),
                  const SizedBox(height: 14),
                  _label(t, tr('颜色')),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: [
                      for (final color in kCustomColors)
                        _colorDot(t, color, selected: color == _color),
                    ],
                  ),
                  const SizedBox(height: 14),
                  _label(t, tr('按什么记')),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final md in kCustomMeasures)
                        _plainChip(
                          t,
                          tr(md.label),
                          selected: md.id == _measure,
                          onTap: () => setState(() => _applyMeasure(md.id)),
                        ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _label(t, tr('单位')),
                            const SizedBox(height: 6),
                            TextField(
                              controller: _unitCtrl,
                              maxLength: 6,
                              decoration: InputDecoration(
                                hintText: tr('次 / ml / 分'),
                                counterText: '',
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _label(t, tr('每按一次加多少')),
                            const SizedBox(height: 6),
                            TextField(
                              controller: _stepCtrl,
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                    decimal: true,
                                  ),
                              decoration: const InputDecoration(hintText: '1'),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    tr('「每按一次加多少」决定加减按钮一次变多少；填 0.1 就能记一位小数。'),
                    style: YayaText.body(t, 11, color: t.muted, height: 1.4),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _label(t, tr('默认数量')),
                            const SizedBox(height: 6),
                            TextField(
                              controller: _amountCtrl,
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                    decimal: true,
                                  ),
                              decoration: const InputDecoration(hintText: '1'),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _label(t, tr('常用数量')),
                            const SizedBox(height: 6),
                            Row(
                              children: [
                                Expanded(
                                  child: TextField(
                                    controller: _presetCtrl,
                                    keyboardType:
                                        const TextInputType.numberWithOptions(
                                          decimal: true,
                                        ),
                                    decoration: InputDecoration(
                                      hintText: tr('填一个数'),
                                    ),
                                    onSubmitted: (_) => _addPreset(),
                                  ),
                                ),
                                const SizedBox(width: 6),
                                TextButton(
                                  onPressed: _addPreset,
                                  child: Text(tr('添加')),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  if (_presets.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final p in _presets)
                          InputChip(
                            label: Text(_fmt(p)),
                            onDeleted: () => setState(() => _presets.remove(p)),
                          ),
                      ],
                    ),
                  ],
                  const SizedBox(height: 6),
                  SwitchListTile.adaptive(
                    contentPadding: EdgeInsets.zero,
                    value: _measure == 'duration' ? _span : false,
                    onChanged: _measure == 'duration'
                        ? (v) => setState(() => _span = v)
                        : null,
                    title: Text(tr('记录开始和结束时间')),
                    subtitle: Text(
                      _measure == 'duration'
                          ? tr('记时长时打开，时间线会显示起止时刻。')
                          : tr('只有「时长」可以记起止时间。'),
                      style: YayaText.body(t, 11, color: t.muted),
                    ),
                  ),
                  if (_error.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: Theme.of(context).colorScheme.error
                            .withValues(alpha: 0.10),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        _error,
                        style: YayaText.body(
                          t,
                          12,
                          color: Theme.of(context).colorScheme.error,
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      if (_isEdit) ...[
                        Expanded(
                          child: OutlinedButton(
                            onPressed: _saving ? null : _delete,
                            style: OutlinedButton.styleFrom(
                              foregroundColor: Theme.of(context)
                                  .colorScheme
                                  .error,
                            ),
                            child: Text(tr('删除这个类别')),
                          ),
                        ),
                        const SizedBox(width: 10),
                      ],
                      Expanded(
                        flex: _isEdit ? 1 : 2,
                        child: FilledButton(
                          onPressed: _saving ? null : _save,
                          child: Text(
                            _saving
                                ? tr('保存中…')
                                : (_isEdit ? tr('保存修改') : tr('创建类别')),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _label(AppTokens t, String text) =>
      Text(text, style: YayaText.body(t, 12.5, weight: FontWeight.w600));

  Widget _hintBox(AppTokens t, String text) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(11),
    decoration: BoxDecoration(
      color: t.accentSoft,
      borderRadius: BorderRadius.circular(12),
    ),
    child: Text(text, style: YayaText.body(t, 12, height: 1.5)),
  );

  Widget _plainChip(
    AppTokens t,
    String text, {
    bool selected = false,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: selected ? t.accentSoft : t.bg,
          border: Border.all(color: selected ? t.accentStrong : t.border),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Text(
          text,
          style: YayaText.body(
            t,
            12.5,
            weight: selected ? FontWeight.w600 : FontWeight.w400,
            color: selected ? t.accentStrong : t.fg,
          ),
        ),
      ),
    );
  }

  Widget _iconChip(String icon, {required bool selected}) {
    final t = context.tokens;
    return GestureDetector(
      onTap: () => setState(() => _icon = icon),
      child: Container(
        width: 40,
        height: 40,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected ? t.accentSoft : t.bg,
          border: Border.all(color: selected ? t.accentStrong : t.border),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Text(icon, style: const TextStyle(fontSize: 18)),
      ),
    );
  }

  Widget _colorDot(AppTokens t, String color, {required bool selected}) {
    return GestureDetector(
      onTap: () => setState(() => _color = color),
      child: Container(
        width: 30,
        height: 30,
        decoration: BoxDecoration(
          color: t.category(color),
          shape: BoxShape.circle,
          border: Border.all(
            color: selected ? t.fg : Colors.transparent,
            width: 2,
          ),
        ),
      ),
    );
  }
}
