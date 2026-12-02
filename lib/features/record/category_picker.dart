import 'package:flutter/material.dart';

import '../../core/theme/tokens.dart';
import '../../core/theme/yaya_theme.dart';
import '../../data/categories.dart';
import '../../data/models/custom_category.dart';
import '../../l10n/names.dart';
import '../../l10n/tr.dart';
import '../../state/app_scope.dart';
import '../../state/app_state.dart';
import '../../widgets/m_toast.dart';
import 'custom_category_sheet.dart';
import 'record_sheet.dart';

/// 底部加号打开的唯一记录入口。
///
/// 类别网格按最近使用排序；右上「排序」切到竖排列表，可长按拖动，
/// 手动顺序全局保存一份，直到点「恢复自动」才回到最近使用排序。
Future<void> openCategoryPicker(BuildContext context) async {
  final state = AppScope.of(context);
  final picked = await showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    builder: (_) => AppScope(
      state: state,
      reminders: AppScope.remindersOf(context),
      child: _CategoryPickerSheet(state: state),
    ),
  );
  if (picked == null || !context.mounted) return;
  if (picked == '@new') {
    final created = await openCustomCategorySheet(context, state: state);
    if (created == true && context.mounted) {
      await openCategoryPicker(context);
    }
    return;
  }
  final saved = await openRecordSheet(
    context,
    category: picked.split('@').first,
    initialMode: picked.contains('@') ? picked.split('@').last : '',
  );
  if (saved == true && context.mounted) showToast(context, tr('已保存记录'));
}

class _CategoryPickerSheet extends StatefulWidget {
  const _CategoryPickerSheet({required this.state});

  final AppState state;

  @override
  State<_CategoryPickerSheet> createState() => _CategoryPickerSheetState();
}

class _CategoryPickerSheetState extends State<_CategoryPickerSheet> {
  bool _busy = false;
  bool _sorting = false;
  late List<String> _order;

  AppState get _state => widget.state;

  @override
  void initState() {
    super.initState();
    _order = _state.pickerKeys;
  }

  void _toggleSorting() {
    setState(() {
      _sorting = !_sorting;
      if (_sorting) _order = _state.pickerKeys;
    });
  }

  Future<void> _onReorder(int oldIndex, int newIndex) async {
    setState(() {
      final key = _order.removeAt(oldIndex);
      _order.insert(newIndex, key);
    });
    await _state.setPickerOrder(_order);
  }

  Future<void> _restoreAuto() async {
    if (_busy) return;
    _busy = true;
    try {
      await _state.clearPickerOrder();
      if (!mounted) return;
      setState(() => _order = _state.pickerKeys);
      showToast(context, tr('已恢复自动排序'));
    } finally {
      _busy = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final size = MediaQuery.sizeOf(context);
    final keys = _sorting ? _order : _state.pickerKeys;

    return Container(
      constraints: BoxConstraints(maxHeight: size.height * 0.78),
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 14),
      decoration: BoxDecoration(
        color: t.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Container(
              width: 36,
              height: 4,
              margin: const EdgeInsets.only(bottom: 10),
              decoration: BoxDecoration(
                color: t.border,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: [
                    Text(
                      _sorting ? tr('调整顺序') : tr('全部类别'),
                      style: YayaText.display(t, 17),
                    ),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        _sorting
                            ? tr('长按拖动')
                            : (_state.hasManualPickerOrder
                                  ? tr('已按你的顺序排列')
                                  : tr('最近记过的排在前面')),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: YayaText.body(t, 11, color: t.muted),
                      ),
                    ),
                  ],
                ),
              ),
              TextButton(
                onPressed: _toggleSorting,
                child: Text(_sorting ? tr('完成') : tr('排序')),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Flexible(
            child: _sorting
                ? _sortList(t, keys)
                : _grid(t, keys),
          ),
          const SizedBox(height: 8),
          if (_sorting)
            Row(
              children: [
                Expanded(
                  child: Text(
                    _state.hasManualPickerOrder
                        ? tr('手动顺序会一直保留，直到你恢复自动。')
                        : tr('当前是自动排序（最近使用优先）。'),
                    style: YayaText.body(t, 11, color: t.muted, height: 1.45),
                  ),
                ),
                TextButton(
                  onPressed: _state.hasManualPickerOrder && !_busy
                      ? _restoreAuto
                      : null,
                  child: Text(tr('恢复自动')),
                ),
              ],
            )
          else
            Text(
              _state.customCategories.length >= kMaxCustomCategories
                  ? tr(
                      '自定义类别已有 {n} 个，达到上限；删掉一个才能再建。',
                      {'n': kMaxCustomCategories},
                    )
                  : tr(
                      '自定义类别最多 {n} 个；删掉类别不会删掉已经记过的条目。',
                      {'n': kMaxCustomCategories},
                    ),
              style: YayaText.body(t, 11, color: t.muted, height: 1.45),
            ),
        ],
      ),
    );
  }

  Widget _grid(AppTokens t, List<String> keys) {
    final tiles = <_PickerTile>[
      // 不参与统计的随手记：固定排第一格，照片 / 视频 + 一句话即可。
      _PickerTile(
        key: 'journal',
        label: displayCategoryLabel('journal'),
        icon: Icons.photo_camera_outlined,
        value: 'journal',
      ),
    ];
    for (final key in keys) {
      if (key == 'milk') {
        // 喂养拆成三个一级入口，底层仍是同一个 milk 类别。
        tiles.addAll([
          _PickerTile(
            key: 'milk-breast',
            label: displayType('亲喂'),
            emoji: '🤱',
            value: 'milk@breast',
          ),
          _PickerTile(
            key: 'milk-bottle',
            label: displayType('瓶喂'),
            emoji: '🍼',
            value: 'milk@bottle',
          ),
          _PickerTile(
            key: 'milk-solid',
            label: displayType('辅食'),
            emoji: '🥣',
            value: 'milk@solid',
          ),
        ]);
        continue;
      }
      final icon = _builtinIconOf(key);
      tiles.add(
        _PickerTile(
          key: key,
          label: _labelOf(key),
          icon: icon,
          emoji: icon == null ? _iconOf(key) : null,
          value: key,
        ),
      );
    }

    return GridView.builder(
      padding: EdgeInsets.zero,
      shrinkWrap: true,
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 4,
        mainAxisSpacing: 8,
        crossAxisSpacing: 8,
        childAspectRatio: 0.92,
      ),
      itemCount: tiles.length + 1,
      itemBuilder: (context, index) {
        if (index == tiles.length) {
          return _Tile(
            key: const ValueKey('cat-tile-new'),
            icon: Icons.add,
            label: tr('新建类别'),
            accent: true,
            onTap: () => Navigator.of(context).pop('@new'),
          );
        }
        final tile = tiles[index];
        return _Tile(
          key: ValueKey('cat-tile-${tile.key}'),
          icon: tile.icon,
          emoji: tile.emoji,
          label: tile.label,
          onTap: () => Navigator.of(context).pop(tile.value),
        );
      },
    );
  }

  Widget _sortList(AppTokens t, List<String> keys) {
    return ReorderableListView.builder(
      padding: EdgeInsets.zero,
      buildDefaultDragHandles: false,
      itemCount: keys.length,
      onReorderItem: _onReorder,
      itemBuilder: (context, index) {
        final key = keys[index];
        final icon = _builtinIconOf(key);
        return Padding(
          key: ValueKey('sort-$key'),
          padding: const EdgeInsets.only(bottom: 6),
          child: Container(
            padding: const EdgeInsets.only(right: 12),
            decoration: BoxDecoration(
              color: t.bg,
              border: Border.all(color: t.border),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                ReorderableDragStartListener(
                  index: index,
                  child: Padding(
                    padding: const EdgeInsets.all(11),
                    child: Icon(Icons.drag_handle, size: 20, color: t.muted),
                  ),
                ),
                if (emojiOf(key) != null)
                  Text(
                    emojiOf(key)!,
                    style: const TextStyle(fontSize: 18, height: 1.1),
                  )
                else
                  Icon(icon, size: 19, color: t.fg),
                const SizedBox(width: 9),
                Expanded(
                  child: Text(_labelOf(key), style: YayaText.body(t, 14)),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  String? emojiOf(String key) {
    if (key.startsWith('custom:')) {
      final c = _state.customCategoryById(key.substring(7));
      return c == null ? '⭐' : c.icon;
    }
    return null;
  }

  String _iconOf(String key) {
    if (key.startsWith('custom:')) {
      final c = _state.customCategoryById(key.substring(7));
      return c == null ? '⭐' : c.icon;
    }
    return kCategoryIcons[key] ?? '·';
  }

  /// 内置类别在网格里用线性图标，和底部导航、卡片里的图标风格一致；
  /// 自定义类别仍用用户挑的 emoji。
  IconData? _builtinIconOf(String key) {
    if (key.startsWith('custom:')) return null;
    return _categoryIconData[key];
  }

  String _labelOf(String key) {
    if (key.startsWith('custom:')) {
      final c = _state.customCategoryById(key.substring(7));
      return c == null ? tr('自定义') : c.label;
    }
    return displayCategoryLabel(key);
  }
}

/// 网格里的一格；value 是回传给记录表单的类别键（喂养带模式后缀）。
class _PickerTile {
  const _PickerTile({
    required this.key,
    required this.label,
    required this.value,
    this.icon,
    this.emoji,
  });

  final String key;
  final String label;
  final String value;
  final IconData? icon;
  final String? emoji;
}

/// 网格里的内置类别图标。
const _categoryIconData = <String, IconData>{
  'milk': Icons.local_drink_outlined,
  'diaper': Icons.water_drop_outlined,
  'water': Icons.emoji_food_beverage_outlined,
  'sun': Icons.wb_sunny_outlined,
  'sleep': Icons.bedtime_outlined,
  'vax': Icons.vaccines_outlined,
  'temp': Icons.thermostat,
  'measure': Icons.straighten,
  'med': Icons.medication_outlined,
  'care': Icons.bathtub_outlined,
  'tooth': Icons.sentiment_satisfied_alt_outlined,
};

/// 网格里的小方块：图标在上、名称在下，多列排布，不占整行。
class _Tile extends StatelessWidget {
  const _Tile({
    super.key,
    this.emoji,
    this.icon,
    required this.label,
    required this.onTap,
    this.accent = false,
  }) : assert(emoji != null || icon != null);

  final String? emoji;
  final IconData? icon;
  final String label;
  final VoidCallback onTap;
  final bool accent;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Semantics(
      button: true,
      label: label,
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
          decoration: BoxDecoration(
            color: accent ? t.accentSoft : t.fgSoft,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (emoji != null)
                Text(emoji!, style: const TextStyle(fontSize: 20, height: 1.1))
              else
                Icon(icon, size: 20, color: accent ? t.accentStrong : t.fg),
              const SizedBox(height: 5),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: YayaText.body(
                  t,
                  11,
                  color: accent ? t.accentStrong : t.fg,
                  weight: accent ? FontWeight.w600 : FontWeight.w400,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
