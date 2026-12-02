import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:open_filex/open_filex.dart';

import '../../core/format/entry_text.dart';
import '../../core/media/attachment_limits.dart';
import '../../core/media/photo_compressor.dart';
import '../../core/theme/tokens.dart';
import '../../core/theme/yaya_theme.dart';
import '../../core/time/day_window.dart';
import '../../data/categories.dart';
import '../../data/models/attachment.dart';
import '../../data/models/entry.dart';
import '../../data/models/running_timer.dart';
import '../../l10n/formats.dart';
import '../../l10n/names.dart';
import '../../l10n/tr.dart';
import '../../state/app_scope.dart';
import '../../state/app_state.dart';
import '../../state/reminder_controller.dart';
import '../../widgets/m_toast.dart';
import '../../widgets/tooth_chart.dart';
import 'attachment_strip.dart';
import 'record_logic.dart';

/// 打开记录表单。返回 true 表示确实写入/删除了数据。
/// 弹层挂在根 Navigator 上，必须重新注入 AppScope，否则表单读不到状态。
Future<bool?> openRecordSheet(
  BuildContext context, {
  required String category,
  Entry? entry,
  String? vaxName,
  int? vaxDose,
  String initialMode = '',
  String initialType = '',
  DateTime? initialStart,
  DateTime? initialEnd,
  int initialLeftSec = 0,
  int initialRightSec = 0,
  List<String>? initialAttrs,
}) {
  final state = AppScope.of(context);
  final reminders = AppScope.remindersOf(context);
  final def = entry != null
      ? state.categoryDefForEntry(entry)
      : state.categoryDef(category);
  return showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => AppScope(
      state: state,
      reminders: reminders,
      child: RecordSheet(
        categoryKey: category,
        def: def,
        entry: entry,
        vaxName: vaxName,
        vaxDose: vaxDose,
        initialMode: initialMode,
        initialType: initialType,
        initialStart: initialStart,
        initialEnd: initialEnd,
        initialLeftSec: initialLeftSec,
        initialRightSec: initialRightSec,
        initialAttrs: initialAttrs,
      ),
    ),
  );
}

class RecordSheet extends StatefulWidget {
  const RecordSheet({
    super.key,
    required this.categoryKey,
    this.def,
    this.entry,
    this.vaxName,
    this.vaxDose,
    this.initialMode = '',
    this.initialType = '',
    this.initialStart,
    this.initialEnd,
    this.initialLeftSec = 0,
    this.initialRightSec = 0,
    this.initialAttrs,
  });

  final String categoryKey;

  /// 自定义类别与已删除类别的历史记录都由调用方解析好再传入。
  final CategoryDef? def;

  final Entry? entry;

  /// 从疫苗计划 / 健康信号点进来时，预选对应疫苗名与剂次。
  final String? vaxName;
  final int? vaxDose;

  /// 从「亲喂 / 瓶喂 / 辅食」一级入口进来时预选模式。
  final String initialMode;

  /// 从计时条「结束」进来时，精确恢复到计时时的类型与起止。
  final String initialType;
  final DateTime? initialStart;
  final DateTime? initialEnd;

  /// 从亲喂计时条结束时带进来的两侧累计秒数；都为 0 时按类型拆分总时长。
  final int initialLeftSec;
  final int initialRightSec;

  /// 从牙位图点某一颗牙进来时，预选该牙位（可再点别的牙一起记）。
  final List<String>? initialAttrs;

  @override
  State<RecordSheet> createState() => _RecordSheetState();
}

class _RecordSheetState extends State<RecordSheet> {
  late final CategoryDef _def;
  late AppState _state;

  late EntryType _type;

  /// 当前选中的单位（只有 [EntryType.units] 多于一项时生效）。
  String _unit = '';
  String _mode = '';
  String _operator = '';
  bool _imperial = false;

  final _qtyCtrl = TextEditingController();
  final _noteCtrl = TextEditingController();
  final _leftCtrl = TextEditingController();
  final _rightCtrl = TextEditingController();
  final _medNameCtrl = TextEditingController();
  final _doseCtrl = TextEditingController();
  final _clinicCtrl = TextEditingController();
  final _batchCtrl = TextEditingController();
  final _visitDiagnosisCtrl = TextEditingController();
  final _visitAdviceCtrl = TextEditingController();
  final _metricCtrls = <String, TextEditingController>{};

  /// 即时记录的时间。
  late DateTime _day;
  late TimeOfDay _time;

  /// 时段记录（睡眠/亲喂/日晒/抚触）的起止。
  late DateTime _startDay;
  late TimeOfDay _startTime;
  late DateTime _endDay;
  late TimeOfDay _endTime;

  final _attrs = <String>{};
  final _colorAttrs = <String>{};
  final _delayReasons = <String>{};
  final _extra = <String, Set<String>>{};

  /// 历史记录里存在、但当前选项里已经找不到的属性值。
  /// 默认保留，除非用户主动点掉，避免删选项把旧记录改瘦。
  final _orphanAttrs = <String>{};

  String _vaxName = '';
  String _followUp = '';
  bool _routine = false;
  bool _saving = false;
  bool _inited = false;
  String _error = '';

  /// 附件：新建时挂在草稿目录，取消就整目录删掉；编辑时新加的文件同样先不写库。
  late String _draftId;
  String _babyId = '';
  List<Attachment> _attachments = const [];
  final List<Attachment> _pending = [];
  final List<Attachment> _removed = [];
  bool _attachBusy = false;
  String _attachNote = '';
  bool _saved = false;

  /// 新添加的照片 / 视频是否计入成长相册；只影响之后添加的附件。
  bool _inAlbum = true;

  bool get _isEdit => widget.entry != null;
  bool get _isSpan => _def.isSpanType(_type);
  bool get _allowsFuture => _def.allowFutureKinds.contains(_type.kind);

  /// 实际参与展示与落库的类型：把用户选中的单位套进类型。
  EntryType get _eff {
    if (_type.units.isEmpty) return _type;
    final picked = _unit.isEmpty ? _type.unit : _unit;
    return _type.units.contains(picked) ? _type.withUnit(picked) : _type;
  }

  /// 恢复某个类型的单位：记录 / 记忆里的合法值优先，否则用类型默认单位。
  /// 老记录的「克」归一为现在的「g」。
  String _resolveUnit(EntryType t, String wanted) {
    if (t.units.isEmpty) return t.unit;
    final norm = wanted == '克' ? 'g' : wanted;
    return t.units.contains(norm) ? norm : t.unit;
  }

  String _unitSettingKey(EntryType t) => 'unit.${_def.key}.${t.value}';

  /// 类别显示名：内置类别跟随语言，自定义类别原样显示用户名称。
  String get _defLabel =>
      _def.customId.isNotEmpty ? _def.label : displayCategoryLabel(_def.key);

  String get _sheetTitle {
    if (_isEdit) return tr('编辑{name}', {'name': _defLabel});
    if (widget.initialMode.isNotEmpty) {
      for (final m in _def.modes) {
        if (m.id == widget.initialMode) {
          return tr('记录{name}', {'name': tr(m.label)});
        }
      }
    }
    if (_def.key == 'journal') return displayCategoryLabel('journal');
    return tr('记录{name}', {'name': _defLabel});
  }

  @override
  void initState() {
    super.initState();
    _def =
        widget.def ?? categoryDefOf(widget.categoryKey) ?? kCategories['milk']!;
    final e = widget.entry;
    if (e != null) {
      _type = _def.byValue(e.type) ?? _def.types.first;
      _unit = _resolveUnit(_type, e.unit);
      _mode = _def.modeOf(_type);
      _day = DateTime.fromMillisecondsSinceEpoch(e.ts);
      _time = TimeOfDay.fromDateTime(_day);
      // 老数据可能只存了时长、没有起止：按「结束=记录时刻」反推开始，
      // 让编辑页一进来就是一段合法区间，不会退化成 0 分钟。
      final savedMin = (e.durationMin ?? 0) > 0
          ? e.durationMin!
          : (e.amount > 0 ? e.amount.round() : 0);
      final end = e.endTs == null
          ? _day
          : DateTime.fromMillisecondsSinceEpoch(e.endTs!);
      final start = e.startTs != null
          ? DateTime.fromMillisecondsSinceEpoch(e.startTs!)
          : savedMin > 0
          ? end.subtract(Duration(minutes: savedMin))
          : defaultSpan(_type, end, null).start;
      _startDay = DateTime(start.year, start.month, start.day);
      _startTime = TimeOfDay.fromDateTime(start);
      _endDay = DateTime(end.year, end.month, end.day);
      _endTime = TimeOfDay.fromDateTime(end);
      _vaxName = e.vaxName;
      _doseCtrl.text = e.doseNo == null ? '' : '${e.doseNo}';
      _clinicCtrl.text = e.clinic;
      _batchCtrl.text = e.batch;
      _medNameCtrl.text = e.medName;
      _visitDiagnosisCtrl.text = e.visitDiagnosis;
      _visitAdviceCtrl.text = e.visitAdvice;
      _followUp = e.followUp;
      _routine = e.routine;
      _noteCtrl.text = e.note;
      if (_def.key == 'milk' && _type.kind == 'breast') {
        if (e.leftSec + e.rightSec > 0) {
          _leftCtrl.text = _secsText(e.leftSec);
          _rightCtrl.text = _secsText(e.rightSec);
          _syncTypeToSides();
        } else {
          _fillSidesForType(_type, savedMin);
        }
      }
      for (final f in _def.fields) {
        final v = switch (f.key) {
          'height' => e.heightCm,
          'weight' => e.weightKg,
          'head' => e.headCm,
          _ => null,
        };
        _metricCtrls[f.key] = TextEditingController(
          text: v == null ? '' : trimNumber(v, decimals: f.decimals),
        );
      }
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_inited) return;
    _inited = true;
    _state = AppScope.of(context);
    _imperial = _state.isImperial;
    _babyId = widget.entry?.babyId ?? _state.baby!.id;
    _draftId = 'draft_${_state.now.microsecondsSinceEpoch}';
    if (widget.entry != null) {
      unawaited(_loadAttachments());
    }
    if (widget.entry == null) {
      _initNew();
      _operator = _state.defaultOperator;
    } else {
      _operator = widget.entry!.operator.isEmpty
          ? _state.defaultOperator
          : widget.entry!.operator;
      _qtyCtrl.text = _qtyText(_eff, widget.entry!.amount);
      _prefillAttrs(widget.entry!.attrs.keys);
      if (_vaxName.isEmpty && _def.vaxNames.isNotEmpty) {
        _vaxName = _def.vaxNames.first;
      }
    }
  }

  void _initNew() {
    final lastPlain = _state.lastUsedPlain(_def);
    final remembered = _def.byValue(lastPlain?.type ?? '');
    _type = remembered ?? _def.types.first;
    // 计时条结束进来时，类型必须精确还原，不能被「上次用过」覆盖。
    final forced = widget.initialType.isEmpty
        ? null
        : _def.byValue(widget.initialType);
    if (forced != null) {
      _type = forced;
    }
    // 从「亲喂 / 瓶喂 / 辅食」入口进来时，先落到该模式上次用过的类型。
    final mode = widget.initialMode;
    if (forced == null && mode.isNotEmpty) {
      final types = _def.typesOfMode(mode);
      if (types.isNotEmpty) {
        _type = types.firstWhere(
          (t) => t.value == (lastPlain?.type ?? ''),
          orElse: () => types.first,
        );
      }
    }
    _unit = _resolveUnit(
      _type,
      _state.setting(_unitSettingKey(_type), _type.unit),
    );
    _mode = _def.modeOf(_type);
    final now = _state.now;
    _day = DateTime(now.year, now.month, now.day);
    _time = TimeOfDay.fromDateTime(now);
    final span = defaultSpan(_type, now, _state.lastUsedFor(_def, _type));
    _startDay = DateTime(span.start.year, span.start.month, span.start.day);
    _startTime = TimeOfDay.fromDateTime(span.start);
    _endDay = DateTime(span.end.year, span.end.month, span.end.day);
    _endTime = TimeOfDay.fromDateTime(span.end);
    // 计时结束进来：直接用真实起止覆盖默认区间。
    final s = widget.initialStart;
    final e = widget.initialEnd;
    if (s != null && e != null) {
      _startDay = DateTime(s.year, s.month, s.day);
      _startTime = TimeOfDay.fromDateTime(s);
      _endDay = DateTime(e.year, e.month, e.day);
      _endTime = TimeOfDay.fromDateTime(e);
    }
    final last = _state.lastUsedFor(_def, _type);
    _qtyCtrl.text = _qtyText(_type, last?.amount ?? _type.amount);
    if (_def.key == 'milk' && _type.kind == 'breast') {
      if (widget.initialLeftSec + widget.initialRightSec > 0) {
        _leftCtrl.text = _secsText(widget.initialLeftSec);
        _rightCtrl.text = _secsText(widget.initialRightSec);
        _syncTypeToSides();
      } else {
        final total = _combine(
          _endDay,
          _endTime,
        ).difference(_combine(_startDay, _startTime)).inMinutes;
        _fillSidesForType(_type, total);
      }
    }
    // 出牙不继承上一次的牙位：每颗牙只该记一次，预选上一次会诱导重复记录。
    if (last != null && last.type == _type.value && _def.key != 'tooth') {
      _prefillAttrs(last.attrs.keys);
    }
    _applyFormulaMemory();
    final presetAttrs = widget.initialAttrs;
    if (presetAttrs != null && presetAttrs.isNotEmpty) {
      _attrs.addAll(presetAttrs);
    }
    if (_def.vaxNames.isNotEmpty) _vaxName = _def.vaxNames.first;
    final preset = widget.vaxName;
    if (preset != null && preset.isNotEmpty) _vaxName = preset;
    final dose = widget.vaxDose;
    if (_def.key == 'vax') {
      _doseCtrl.text = '${dose == null || dose < 1 ? 1 : dose}';
    }
    for (final f in _def.fields) {
      _metricCtrls[f.key] = TextEditingController();
    }
  }

  Future<void> _loadAttachments() async {
    final entry = widget.entry;
    if (entry == null) return;
    try {
      final list = await _state.attachmentsOf(entry.id);
      if (!mounted) return;
      setState(() => _attachments = list);
    } catch (_) {
      // 读不到附件时表单照常可用，只是暂不显示缩略图。
    }
  }

  @override
  void dispose() {
    if (!_saved && _inited) {
      final store = _state.attachmentStore;
      if (_isEdit) {
        final pending = [..._pending];
        if (pending.isNotEmpty) unawaited(store.discard(pending));
      } else {
        unawaited(store.deleteEntryDir(_babyId, _draftId));
      }
    }
    _qtyCtrl.dispose();
    _noteCtrl.dispose();
    _leftCtrl.dispose();
    _rightCtrl.dispose();
    _medNameCtrl.dispose();
    _doseCtrl.dispose();
    _clinicCtrl.dispose();
    _batchCtrl.dispose();
    _visitDiagnosisCtrl.dispose();
    _visitAdviceCtrl.dispose();
    for (final c in _metricCtrls.values) {
      c.dispose();
    }
    super.dispose();
  }

  String _qtyText(EntryType t, double value) {
    final shown = qtyDisplay(t, value, _imperial);
    return trimNumber(shown, decimals: qtyDecimals(t, _imperial));
  }

  bool get _isBreast => _def.key == 'milk' && _type.kind == 'breast';

  /// 秒数转「分」文本；0 秒留空，避免输入框里全是 0。
  String _secsText(int sec) {
    if (sec <= 0) return '';
    final m = sec / 60;
    return trimNumber(m, decimals: m == m.roundToDouble() ? 0 : 1);
  }

  double _sideMinutes(TextEditingController c) {
    final v = double.tryParse(c.text.trim().replaceAll(',', '.'));
    if (v == null || v <= 0) return 0;
    return v;
  }

  int _sidesTotalMinutes() =>
      (_sideMinutes(_leftCtrl) + _sideMinutes(_rightCtrl)).round();

  /// 按类型把总时长分到左右两侧（切换类型 / 首次进入时用）。
  void _fillSidesForType(EntryType t, int total) {
    final m = total <= 0 ? 1 : total.clamp(1, 1440);
    switch (t.value) {
      case '母乳左':
        _leftCtrl.text = '$m';
        _rightCtrl.text = '';
      case '母乳右':
        _rightCtrl.text = '$m';
        _leftCtrl.text = '';
      default:
        final l = m ~/ 2;
        _leftCtrl.text = '$l';
        _rightCtrl.text = '${m - l}';
    }
  }

  /// 起止时间变化后，按原有左右比例重新分配；两侧都空时退回类型默认拆分。
  void _syncSidesFromTotal(int total) {
    if (total <= 0) return;
    final m = total.clamp(1, 1440);
    final l = _sideMinutes(_leftCtrl);
    final r = _sideMinutes(_rightCtrl);
    final sum = l + r;
    if (sum <= 0) {
      _fillSidesForType(_type, m);
      return;
    }
    var nl = (m * l / sum).round();
    if (nl > m) nl = m;
    _leftCtrl.text = nl <= 0 ? '' : '$nl';
    final nr = m - nl;
    _rightCtrl.text = nr <= 0 ? '' : '$nr';
  }

  int _spanMinutes() {
    var d = _combine(_endDay, _endTime).difference(_combine(_startDay, _startTime));
    if (d.inMinutes <= 0) d += const Duration(days: 1);
    return d.inMinutes.clamp(0, 1440).toInt();
  }

  /// 让类型与左右两侧的实际填写保持一致（老数据里类型与秒数可能对不上）。
  void _syncTypeToSides() {
    final l = _sideMinutes(_leftCtrl);
    final r = _sideMinutes(_rightCtrl);
    if (l + r <= 0) return;
    final next = _def.byValue(
      l > 0 && r > 0 ? '母乳双侧' : (r > 0 ? '母乳右' : '母乳左'),
    );
    if (next != null) {
      _type = next;
      _mode = _def.modeOf(next);
    }
  }

  /// 手动改两侧时长：合计作为总时长并同步结束时刻，类型跟着左右结果走。
  void _onSidesChanged() {
    final l = _sideMinutes(_leftCtrl);
    final r = _sideMinutes(_rightCtrl);
    final total = (l + r).round().clamp(0, 1440).toInt();
    setState(() {
      if (total <= 0) return;
      final start = _combine(_startDay, _startTime);
      final end = start.add(Duration(minutes: total));
      _endDay = DateTime(end.year, end.month, end.day);
      _endTime = TimeOfDay.fromDateTime(end);
      final next = _def.byValue(
        l > 0 && r > 0 ? '母乳双侧' : (r > 0 ? '母乳右' : '母乳左'),
      );
      if (next != null) {
        _type = next;
        _mode = _def.modeOf(next);
      }
    });
  }

  ({String side, int leftSec, int rightSec, int minutes}) _breastFromSides(
    Entry? old,
    int fallbackMinutes,
  ) {
    final l = (_sideMinutes(_leftCtrl) * 60).round();
    final r = (_sideMinutes(_rightCtrl) * 60).round();
    if (l + r <= 0) {
      final meta = breastMeta(
        typeValue: _type.value,
        minutes: fallbackMinutes,
        old: old,
      );
      return (
        side: meta.side,
        leftSec: meta.leftSec,
        rightSec: meta.rightSec,
        minutes: ((meta.leftSec + meta.rightSec) / 60).round(),
      );
    }
    final side = l > 0 && r > 0 ? '双侧' : (r > 0 ? '右' : '左');
    return (side: side, leftSec: l, rightSec: r, minutes: ((l + r) / 60).round());
  }

  void _setType(EntryType t) {
    setState(() {
      _type = t;
      _unit = _resolveUnit(t, _state.setting(_unitSettingKey(t), t.unit));
      _mode = _def.modeOf(t);
      // 常规补剂开关只对补剂有意义；切到别的药类时清掉，避免带进无意义标记。
      if (_def.toggle != null && !_def.toggle!.visibleFor(t)) {
        _routine = false;
      }
      final last = _state.lastUsedFor(_def, t);
      _qtyCtrl.text = _qtyText(_eff, last?.amount ?? t.amount);
      _prefillAttrs(
        last != null && last.type == t.value ? last.attrs.keys : const [],
      );
      _applyFormulaMemory();
      if (_def.isSpanType(t)) {
        final span = defaultSpan(t, _state.now, last);
        _startDay = DateTime(span.start.year, span.start.month, span.start.day);
        _startTime = TimeOfDay.fromDateTime(span.start);
        _endDay = DateTime(span.end.year, span.end.month, span.end.day);
        _endTime = TimeOfDay.fromDateTime(span.end);
        if (t.kind == 'breast') {
          final total = _combine(
            _endDay,
            _endTime,
          ).difference(_combine(_startDay, _startTime)).inMinutes;
          _fillSidesForType(t, total);
        }
      }
    });
  }

  /// 切换单位：g / ml 之间只换标签，数值原样保留、不做换算。
  void _setUnit(String unit) {
    if (_unit == unit) return;
    setState(() => _unit = unit);
    if (_def.customId.isEmpty) {
      unawaited(_state.setSetting(_unitSettingKey(_type), unit));
    }
  }

  List<AttrDef> get _attrGroups => attrDefsOf(_def);

  Set<String> _setOf(AttrDef def) {
    if (_def.attrs?.id == def.id) return _attrs;
    if (_def.colorAttrs?.id == def.id) return _colorAttrs;
    if (_def.delayReasons?.id == def.id) return _delayReasons;
    return _extra.putIfAbsent(def.id, () => <String>{});
  }

  bool _isOptionOf(AttrDef def, String value) {
    if (def.options.contains(value)) return true;
    if (def.exclusive.isNotEmpty && value == def.exclusive) return true;
    return _state.customAttrOptions(_def.key, def.id).contains(value);
  }

  /// 把一组属性文本分回各自的属性组；当前选项里找不到的放进「已删除」。
  void _prefillAttrs(Iterable<String> keys) {
    _attrs.clear();
    _colorAttrs.clear();
    _delayReasons.clear();
    _extra.clear();
    _orphanAttrs.clear();
    for (final key in keys) {
      AttrDef? hit;
      for (final group in _attrGroups) {
        if (group.visibleFor(_type) && _isOptionOf(group, key)) {
          hit = group;
          break;
        }
      }
      if (hit == null) {
        _orphanAttrs.add(key);
      } else {
        _setOf(hit).add(key);
      }
    }
  }

  /// 配方奶：记录里没有品牌 / 段位时，沿用这个宝宝上次填过的值。
  void _applyFormulaMemory() {
    if (_def.key != 'milk' || _type.value != '配方奶') return;
    _applyRememberedOption('formulaBrand', _state.formulaBrand);
    _applyRememberedOption('formulaStage', _state.formulaStage);
  }

  void _applyRememberedOption(String groupId, String value) {
    if (value.isEmpty) return;
    for (final group in _attrGroups) {
      if (group.id != groupId || !group.visibleFor(_type)) continue;
      if (!_isOptionOf(group, value)) return;
      final set = _setOf(group);
      if (set.isEmpty) set.add(value);
      return;
    }
  }

  String _firstOfGroup(String groupId) {
    for (final group in _attrGroups) {
      if (group.id == groupId) {
        final set = _setOf(group);
        return set.isEmpty ? '' : set.first;
      }
    }
    return '';
  }

  double _qtyValue(EntryType t) {
    final typed = double.tryParse(_qtyCtrl.text.trim().replaceAll(',', '.'));
    return typed ?? 0;
  }

  Future<void> _pickDate({required bool isStart}) async {
    final now = _state.now;
    final current = isStart ? _startDay : _day;
    final picked = await showDatePicker(
      context: context,
      initialDate: current,
      firstDate: DateTime(now.year - 3),
      lastDate: _allowsFuture
          ? DateTime(now.year + 1, now.month, now.day)
          : DateTime(now.year, now.month, now.day),
      helpText: isStart ? tr('选择开始日期') : tr('选择日期'),
    );
    if (picked == null || !mounted) return;
    setState(() {
      if (_isSpan) {
        if (isStart) {
          _startDay = picked;
        } else {
          _endDay = picked;
        }
        if (_isBreast) _syncSidesFromTotal(_spanMinutes());
      } else {
        _day = picked;
      }
    });
  }

  Future<void> _pickEndDate() async {
    final now = _state.now;
    final picked = await showDatePicker(
      context: context,
      initialDate: _endDay,
      firstDate: DateTime(now.year - 3),
      lastDate: DateTime(now.year, now.month, now.day + 1),
      helpText: tr('选择结束日期'),
    );
    if (picked == null || !mounted) return;
    setState(() {
      _endDay = picked;
      if (_isBreast) _syncSidesFromTotal(_spanMinutes());
    });
  }

  Future<void> _pickTime({required bool isStart}) async {
    final current = isStart ? _startTime : _time;
    final picked = await showTimePicker(
      context: context,
      initialTime: current,
      helpText: isStart ? tr('选择开始时间') : tr('选择时间'),
    );
    if (picked == null || !mounted) return;
    setState(() {
      if (_isSpan) {
        if (isStart) {
          _startTime = picked;
        } else {
          _endTime = picked;
        }
        if (_isBreast) _syncSidesFromTotal(_spanMinutes());
      } else {
        _time = picked;
      }
    });
  }

  DateTime _combine(DateTime day, TimeOfDay time) =>
      DateTime(day.year, day.month, day.day, time.hour, time.minute);

  void _applyInstantOffset(Duration d) {
    final base = _isEdit
        ? DateTime.fromMillisecondsSinceEpoch(widget.entry!.ts)
        : _state.now;
    final shifted = base.subtract(d);
    setState(() {
      _day = DateTime(shifted.year, shifted.month, shifted.day);
      _time = TimeOfDay.fromDateTime(shifted);
    });
  }

  void _applyDuration(int minutes) {
    final start = _combine(_startDay, _startTime);
    final end = start.add(Duration(minutes: minutes));
    setState(() {
      _endDay = DateTime(end.year, end.month, end.day);
      _endTime = TimeOfDay.fromDateTime(end);
      // 亲喂：结束时刻由两侧合计决定，改总时长时按现有比例重新分配。
      if (_isBreast) _syncSidesFromTotal(minutes);
    });
  }

  Entry _buildEntry() {
    final now = _state.now;
    final nowMs = now.millisecondsSinceEpoch;
    final old = widget.entry;
    final isSpan = _isSpan;
    final span = checkSpan(
      start: _combine(_startDay, _startTime),
      end: _combine(_endDay, _endTime),
      now: now,
    );
    final instant = _combine(_day, _time);
    final ts = isSpan ? (span.endTs ?? nowMs) : instant.millisecondsSinceEpoch;
    final startTs = isSpan ? span.startTs : null;
    final minutes = isSpan ? span.minutes : null;

    final shownQty = _qtyValue(_eff);
    final metricQty = _eff.hasQty
        ? qtyToMetric(_eff, shownQty, _imperial)
        : 0.0;

    final attrs = <String, String>{};
    for (final group in _attrGroups) {
      for (final s in _setOf(group)) {
        attrs[s] = s;
      }
    }
    for (final s in _orphanAttrs) {
      attrs[s] = s;
    }

    double? height;
    double? weight;
    double? head;
    for (final f in _def.fields) {
      final v = double.tryParse((_metricCtrls[f.key]?.text ?? '').trim());
      if (v == null) continue;
      switch (f.key) {
        case 'height':
          height = v;
        case 'weight':
          weight = v;
        case 'head':
          head = v;
      }
    }
    final metricValues = _def.fields
        .map(
          (f) => switch (f.key) {
            'height' => height,
            'weight' => weight,
            'head' => head,
            _ => null,
          },
        )
        .toList();
    double? firstMetric;
    MeasureField? firstField;
    for (var i = 0; i < _def.fields.length; i++) {
      if (metricValues[i] != null) {
        firstMetric = metricValues[i];
        firstField = _def.fields[i];
        break;
      }
    }
    firstField ??= _def.fields.isEmpty ? null : _def.fields.first;
    final firstUnit = firstField?.unit ?? '';

    final measure = _def.key == 'measure';
    final vaxDone = _def.key == 'vax' && _type.kind == 'done';
    final dose = int.tryParse(_doseCtrl.text.trim());

    // 亲喂：左右两侧合计即总时长；两侧都没填时退回按类型拆分起止时长。
    final breast = _isBreast
        ? _breastFromSides(
            old,
            isSpan ? (minutes ?? 1) : metricQty.round(),
          )
        : null;

    final isCustom = _def.customId.isNotEmpty;
    return Entry(
      id: old?.id ?? _state.nextEntryId(),
      babyId: old?.babyId ?? _state.baby!.id,
      category: isCustom ? 'custom' : _def.key,
      customCategoryId: isCustom ? _def.customId : '',
      type: isCustom ? _def.label : _type.value,
      typeKind: isCustom ? 'custom' : _type.kind,
      amount: measure
          ? (firstMetric ?? 0)
          : isSpan
          ? (breast != null
                ? breast.minutes.toDouble()
                : (minutes ?? 0).toDouble())
          : (_type.hasQty
                ? metricQty
                : (_eff.unit == '次'
                      // 次数类不再让用户填；老记录若存过 2 次，编辑时原样保留。
                      ? (old != null && old.amount > 0 ? old.amount : 1.0)
                      : 0.0)),
      unit: measure ? firstUnit : _eff.unit,
      ts: ts,
      dayKey: parentingDayKey(DateTime.fromMillisecondsSinceEpoch(ts)),
      startTs: startTs,
      endTs: isSpan ? ts : null,
      durationMin: minutes,
      side: breast?.side ?? '',
      leftSec: breast?.leftSec ?? 0,
      rightSec: breast?.rightSec ?? 0,
      heightCm: height,
      weightKg: weight,
      headCm: head,
      vaxName: _def.key == 'vax' ? _vaxName : '',
      doseNo:
          _def.key == 'vax' &&
              (vaxDone || _type.kind == 'booked' || _type.kind == 'plan')
          ? dose
          : null,
      clinic: (_def.key == 'vax' || _def.key == 'visit')
          ? _clinicCtrl.text.trim()
          : '',
      batch: _def.key == 'vax' ? _batchCtrl.text.trim() : '',
      medName: _def.key == 'med' ? _medNameCtrl.text.trim() : '',
      visitDiagnosis: _def.key == 'visit'
          ? _visitDiagnosisCtrl.text.trim()
          : '',
      visitAdvice: _def.key == 'visit' ? _visitAdviceCtrl.text.trim() : '',
      followUp: _def.key == 'visit' ? _followUp : '',
      routine: _def.key == 'med' &&
          (_def.toggle?.visibleFor(_type) ?? false) &&
          _routine,
      note: _noteCtrl.text.trim(),
      operator: _operator.isEmpty ? _state.defaultOperator : _operator,
      createdAt: old?.createdAt ?? nowMs,
      updatedAt: nowMs,
      attrs: attrs,
    );
  }

  String? _validate() {
    if (_isSpan) {
      final span = checkSpan(
        start: _combine(_startDay, _startTime),
        end: _combine(_endDay, _endTime),
        now: _state.now,
      );
      if (!span.ok) return spanErrorText(span.reason);
    } else {
      final instant = _combine(_day, _time);
      if (!_allowsFuture &&
          instant.millisecondsSinceEpoch >
              _state.now.millisecondsSinceEpoch + 60000) {
        return tr('记录时间不能晚于现在');
      }
    }
    // 时长类的量由起止时间决定，不再校验独立的用量输入。
    if (_type.hasQty && !_isSpan) {
      final v = _qtyValue(_eff);
      if (v <= 0) {
        return _eff.unit.isEmpty
            ? tr('请填写数值')
            : tr('请填写{unit}', {'unit': fmtUnit(_eff.unit)});
      }
      final metric = qtyToMetric(_eff, v, _imperial);
      if (metric < _eff.min || metric > _eff.max) {
        final unit = fmtUnit(qtyUnitOf(_eff, _imperial));
        return tr('{type}应在 {min}–{max} {unit} 之间', {
          'type': displayType(_eff.value),
          'min': trimNumber(qtyDisplay(_eff, _eff.min, _imperial)),
          'max': trimNumber(qtyDisplay(_eff, _eff.max, _imperial)),
          'unit': unit,
        });
      }
    }
    if (_def.key == 'measure' && _metricTexts().isEmpty) {
      return tr('身长、体重、头围至少填一项');
    }
    if (_def.key == 'journal' &&
        _attachments.isEmpty &&
        _noteCtrl.text.trim().isEmpty) {
      return tr('写一句话或加一张照片 / 视频再保存');
    }
    for (final f in _def.fields) {
      final raw = (_metricCtrls[f.key]?.text ?? '').trim();
      if (raw.isEmpty) continue;
      final v = double.tryParse(raw);
      if (v == null) {
        return tr('{field}填写有误', {'field': displayField(f.label)});
      }
      if (v < f.min || v > f.max) {
        return tr('{field}应在 {min}–{max} {unit} 之间', {
          'field': displayField(f.label),
          'min': trimNumber(f.min, decimals: f.decimals),
          'max': trimNumber(f.max, decimals: f.decimals),
          'unit': f.unit,
        });
      }
    }
    return null;
  }

  List<double> _metricTexts() => _def.fields
      .map((f) => double.tryParse((_metricCtrls[f.key]?.text ?? '').trim()))
      .whereType<double>()
      .toList();

  /// ── 附件 ────────────────────────────────────────────────────
  bool get _attachmentsFull => _attachments.length >= kMaxAttachments;

  String get _targetEntryId => _isEdit ? widget.entry!.id : _draftId;

  Future<void> _pickFromCamera() async {
    if (_attachBusy) return;
    if (_attachmentsFull) {
      showToast(
        context,
        tr('每条记录最多 {n} 个附件', {'n': kMaxAttachments}),
      );
      return;
    }
    try {
      final file = await ImagePicker().pickImage(source: ImageSource.camera);
      if (file == null) return;
      await _addPhotos([file]);
    } catch (_) {
      if (mounted) {
        showToast(context, tr('打不开相机，请检查系统相机权限后再试'), error: true);
      }
    }
  }

  Future<void> _pickFromGallery() async {
    if (_attachBusy) return;
    final room = kMaxAttachments - _attachments.length;
    if (room <= 0) {
      showToast(
        context,
        tr('每条记录最多 {n} 个附件', {'n': kMaxAttachments}),
      );
      return;
    }
    try {
      final picker = ImagePicker();
      final List<XFile> files;
      if (room == 1) {
        final one = await picker.pickImage(source: ImageSource.gallery);
        files = one == null ? const [] : [one];
      } else {
        files = await picker.pickMultiImage();
      }
      if (files.isEmpty || !mounted) return;
      if (files.length > room) {
        showToast(
          context,
          tr('每条记录最多 {n} 个附件，多选的先加前 {room} 个', {
            'n': kMaxAttachments,
            'room': room,
          }),
        );
      }
      await _addPhotos(files.take(room).toList());
    } catch (_) {
      if (mounted) showToast(context, tr('打不开相册，请稍后再试'), error: true);
    }
  }

  Future<void> _pickVideo() async {
    if (_attachBusy) return;
    if (_attachmentsFull) {
      showToast(
        context,
        tr('每条记录最多 {n} 个附件', {'n': kMaxAttachments}),
      );
      return;
    }
    try {
      final file = await ImagePicker().pickVideo(source: ImageSource.gallery);
      if (file == null) return;
      final size = await file.length();
      if (size > VideoLimits.maxBytes) {
        throw const AttachmentException('video_too_large');
      }
      setState(() {
        _attachBusy = true;
        _attachNote = tr('正在保存视频…');
      });
      final ref = await _state.attachmentStore.putVideo(
        sourcePath: file.path,
        size: size,
        mime: _videoMime(file.name),
        babyId: _babyId,
        entryId: _targetEntryId,
        inAlbum: _inAlbum,
      );
      if (!mounted) {
        await _state.attachmentStore.deleteRef(ref);
        return;
      }
      setState(() {
        _attachments = [..._attachments, ref];
        _pending.add(ref);
      });
      showToast(
        context,
        tr('已添加视频 {size}，播放交给系统', {
          'size': formatBytes(size),
        }),
      );
    } on AttachmentException catch (e) {
      if (mounted) showToast(context, e.message, error: true);
    } catch (_) {
      if (mounted) showToast(context, tr('视频没有保存成功，请重试'), error: true);
    } finally {
      if (mounted) {
        setState(() {
          _attachBusy = false;
          _attachNote = '';
        });
      }
    }
  }

  Future<void> _addPhotos(List<XFile> files) async {
    if (files.isEmpty || _attachBusy) return;
    setState(() {
      _attachBusy = true;
      _attachNote = '';
    });
    var added = 0;
    AttachmentException? failure;
    try {
      for (var i = 0; i < files.length; i++) {
        if (!mounted) return;
        setState(
          () => _attachNote = tr('正在压缩第 {i} / {total} 张…', {
            'i': i + 1,
            'total': files.length,
          }),
        );
        try {
          final bytes = await files[i].readAsBytes();
          final photo = await PhotoCompressor.compress(bytes);
          final ref = await _state.attachmentStore.putPhoto(
            bytes: photo.bytes,
            thumbBytes: photo.thumbBytes,
            babyId: _babyId,
            entryId: _targetEntryId,
            width: photo.width,
            height: photo.height,
            inAlbum: _inAlbum,
          );
          if (!mounted) {
            await _state.attachmentStore.deleteRef(ref);
            return;
          }
          setState(() {
            _attachments = [..._attachments, ref];
            _pending.add(ref);
          });
          added += 1;
        } on AttachmentException catch (e) {
          failure = e;
        } catch (_) {
          failure = const AttachmentException('write');
        }
      }
    } finally {
      if (mounted) {
        setState(() {
          _attachBusy = false;
          _attachNote = '';
        });
      }
    }
    if (!mounted) return;
    if (added > 0) showToast(context, trn(added, '已添加 1 张照片', '已添加 {n} 张照片'));
    if (failure != null) showToast(context, failure.message, error: true);
  }

  Future<void> _deleteAttachment(int index) async {
    if (index < 0 || index >= _attachments.length) return;
    final ref = _attachments[index];
    final pendingIndex = _pending.indexWhere((a) => a.path == ref.path);
    setState(() {
      _attachments = [..._attachments]..removeAt(index);
      if (pendingIndex >= 0) {
        _pending.removeAt(pendingIndex);
      } else {
        _removed.add(ref);
      }
    });
    if (pendingIndex >= 0) {
      await _state.attachmentStore.deleteRef(ref);
    }
    if (mounted) showToast(context, tr('已移除附件'));
  }

  Future<void> _openAttachment(int index) async {
    if (index < 0 || index >= _attachments.length) return;
    final ref = _attachments[index];
    final store = _state.attachmentStore;
    final path = await store.absolutePath(ref.path);
    if (!await File(path).exists()) {
      if (mounted) {
        showToast(context, kAttachmentMessages['not_found']!, error: true);
      }
      return;
    }
    if (ref.isVideo) {
      try {
        final result = await OpenFilex.open(path, type: ref.mime);
        if (!mounted) return;
        if (result.type == ResultType.noAppToOpen) {
          showToast(context, tr('手机上还没有能打开这个视频的应用'));
        } else if (result.type != ResultType.done) {
          showToast(context, tr('这个视频打不开，请稍后再试'), error: true);
        }
      } catch (_) {
        if (mounted) showToast(context, tr('这个视频打不开，请稍后再试'), error: true);
      }
      return;
    }
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      barrierColor: Colors.black87,
      builder: (_) => Dialog.fullscreen(
        backgroundColor: Colors.black,
        child: Stack(
          children: [
            Positioned.fill(
              child: InteractiveViewer(
                minScale: 0.8,
                maxScale: 4,
                child: Center(
                  child: Image.file(
                    File(path),
                    fit: BoxFit.contain,
                    errorBuilder: (_, _, _) => Text(
                      kAttachmentMessages['not_found']!,
                      style: const TextStyle(color: Colors.white),
                    ),
                  ),
                ),
              ),
            ),
            SafeArea(
              child: Align(
                alignment: Alignment.topRight,
                child: IconButton(
                  tooltip: tr('关闭'),
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.close, color: Colors.white),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _videoMime(String name) {
    final ext = name.contains('.') ? name.split('.').last.toLowerCase() : '';
    switch (ext) {
      case 'mov':
        return 'video/quicktime';
      case 'webm':
        return 'video/webm';
      case '3gp':
        return 'video/3gpp';
      case 'mkv':
        return 'video/x-matroska';
    }
    return 'video/mp4';
  }

  Future<void> _save() async {
    if (_saving) return;
    if (_attachBusy) {
      setState(() => _error = tr('照片还在处理，请稍等一下再保存'));
      return;
    }
    final problem = _validate();
    if (problem != null) {
      setState(() => _error = problem);
      return;
    }
    setState(() {
      _saving = true;
      _error = '';
    });
    final entry = _buildEntry();
    final store = _state.attachmentStore;
    final added = <Attachment>[];
    try {
      if (!_isEdit) {
        // 草稿附件改名到这条记录名下；同目录 rename 是原子操作。
        for (final ref in _pending) {
          added.add(
            await store.move(ref, babyId: entry.babyId, entryId: entry.id),
          );
        }
      } else {
        added.addAll(_pending);
      }
      await _state.saveEntry(
        entry,
        isNew: !_isEdit,
        addAttachments: added,
        removeAttachments: _removed,
      );
    } catch (e) {
      // 引用没写进去：本次新写入/搬过来的文件全部删掉，不留孤儿。
      for (final ref in added) {
        await store.deleteRef(ref);
      }
      final kept = _isEdit
          ? _attachments
                .where((a) => !_pending.any((p) => p.path == a.path))
                .toList()
          : const <Attachment>[];
      if (_isEdit) {
        for (final ref in _pending) {
          await store.deleteRef(ref);
        }
      } else {
        await store.deleteEntryDir(entry.babyId, _draftId);
      }
      _pending.clear();
      if (!mounted) return;
      setState(() {
        _saving = false;
        _attachments = kept;
        _error = e is AttachmentException
            ? e.message
            : tr('记录保存失败，附件已回滚');
      });
      return;
    }

    // 配方奶品牌 / 段位按宝宝记忆，下次打开表单默认沿用。
    if (_def.key == 'milk' && _type.value == '配方奶') {
      final brand = _firstOfGroup('formulaBrand');
      final stage = _firstOfGroup('formulaStage');
      await _state.rememberFormula(
        brand: brand.isEmpty ? null : brand,
        stage: stage.isEmpty ? null : stage,
      );
    }

    // 新记录落盘后，清掉同类别残留的计时，避免首页一直挂着过时的计时。
    if (!_isEdit && _isSpan) {
      await _state.clearTimerOf(_def.key);
    }

    // 记录已经落盘，本次在编辑里移除的旧附件这时才真正删文件。
    for (final ref in _removed) {
      await store.deleteRef(ref);
    }
    _saved = true;
    _pending.clear();
    _removed.clear();
    if (!_isEdit) {
      unawaited(store.deleteEntryDir(entry.babyId, _draftId));
    }
    if (!mounted) return;
    Navigator.of(context).pop(true);
  }

  Future<void> _delete() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(tr('删除这条记录？')),
        content: Text(
          tr('{title} 删除后无法恢复。', {'title': entryTitle(widget.entry!)}),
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
    setState(() {
      _saving = true;
      _error = '';
    });
    try {
      await _state.deleteEntry(widget.entry!.id);
      // 已落盘的附件由 deleteEntry 清掉；本次新加但没保存的文件单独删。
      final store = _state.attachmentStore;
      for (final ref in _pending) {
        await store.deleteRef(ref);
      }
      _pending.clear();
      _saved = true;
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = tr('删除失败，记录仍在，请重试');
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final bottom = MediaQuery.of(context).viewInsets.bottom;
    return Padding(
      padding: EdgeInsets.only(bottom: bottom),
      child: Container(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.92,
        ),
        decoration: BoxDecoration(
          color: t.surface,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _header(t),
            Flexible(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                children: [
                  // 随手记只有一个固定类型，不占一行。
                  if (_def.key != 'journal') _typeRow(t),
                  _operatorSection(t),
                  const SizedBox(height: 14),
                  if (_isSpan) ..._spanSection(t) else ..._instantSection(t),
                  if (_isBreast) ...[
                    const SizedBox(height: 14),
                    _breastSidesSection(t),
                  ],
                  // 时长类只认起止时间：不再另给一个可编辑的「时长」输入，
                  // 否则两个字段会各说各话。
                  if (_type.hasQty && !_isSpan) ...[
                    const SizedBox(height: 14),
                    _qtySection(t),
                  ],
                  for (final group in _attrGroups)
                    if (group.visibleFor(_type)) _attrSection(t, group),
                  if (_orphanAttrs.isNotEmpty) _orphanSection(t),
                  if (_def.key == 'vax') ..._vaxSection(t),
                  if (_def.key == 'visit') ..._visitSection(t),
                  if (_def.fields.isNotEmpty) ..._measureSection(t),
                  if (_def.toggle != null && _def.toggle!.visibleFor(_type))
                    _toggleSection(t, _def.toggle!),
                  if (_def.textField != null) _textSection(t, _def.textField!),
                  const SizedBox(height: 14),
                  _noteSection(t),
                  AttachmentStrip(
                    attachments: _attachments,
                    limit: kMaxAttachments,
                    busy: _attachBusy,
                    note: _attachNote,
                    onCamera: _pickFromCamera,
                    onGallery: _pickFromGallery,
                    onVideo: _pickVideo,
                    onOpen: _openAttachment,
                    onDelete: _deleteAttachment,
                    resolvePath: _state.attachmentStore.absolutePath,
                    inAlbum: _inAlbum,
                    onInAlbum: (v) => setState(() => _inAlbum = v),
                  ),
                  if (_error.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    _errorBox(t),
                  ],
                  const SizedBox(height: 12),
                ],
              ),
            ),
            _footer(t),
          ],
        ),
      ),
    );
  }

  Widget _header(AppTokens t) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 8, 6),
      child: Row(
        children: [
          Text(
            _sheetTitle,
            style: YayaText.display(t, 17),
          ),
          const Spacer(),
          if (_isEdit)
            TextButton(
              onPressed: _saving ? null : _delete,
              child: Text(
                tr('删除'),
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ),
          IconButton(
            onPressed: _saving ? null : () => Navigator.of(context).pop(false),
            icon: const Icon(Icons.close, size: 20),
            tooltip: tr('关闭'),
          ),
        ],
      ),
    );
  }

  Widget _typeRow(AppTokens t) {
    final types = _def.typesOfMode(_mode);
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final ty in types)
          _pill(
            t,
            displayType(ty.value),
            _type.value == ty.value,
            () => _setType(ty),
          ),
      ],
    );
  }

  /// 记录人：完整家庭成员列表，默认选中设置里的默认记录人。
  Widget _operatorSection(AppTokens t) {
    final options = _state.operatorOptions;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 12),
        _label(t, tr('记录人')),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final name in options)
              _pill(
                t,
                displayOperator(name),
                _operator == name,
                () => setState(() => _operator = name),
              ),
          ],
        ),
      ],
    );
  }

  Widget _pill(AppTokens t, String label, bool selected, VoidCallback onTap) {
    return GestureDetector(
      onTap: _saving ? null : onTap,
      behavior: HitTestBehavior.opaque,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 8),
        decoration: BoxDecoration(
          color: selected ? t.accentSoft : t.fgSoft,
          borderRadius: BorderRadius.circular(999),
        ),
        child: Text(
          label,
          style: YayaText.body(
            t,
            12.5,
            color: selected ? t.accentStrong : t.fg,
            weight: selected ? FontWeight.w600 : FontWeight.w400,
          ),
        ),
      ),
    );
  }

  Widget _label(AppTokens t, String text, {String? hint}) {
    return Padding(
      padding: const EdgeInsets.only(top: 4, bottom: 7),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.baseline,
        textBaseline: TextBaseline.alphabetic,
        children: [
          Text(
            text,
            style: YayaText.body(
              t,
              12,
              color: t.muted,
              weight: FontWeight.w600,
            ),
          ),
          if (hint != null) ...[
            const SizedBox(width: 6),
            Text(hint, style: YayaText.mono(t, 10, color: t.muted)),
          ],
        ],
      ),
    );
  }

  List<Widget> _instantSection(AppTokens t) {
    final preview = _combine(_day, _time);
    final isLate =
        !_allowsFuture &&
        preview.millisecondsSinceEpoch >
            _state.now.millisecondsSinceEpoch + 60000;
    return [
      _label(t, tr('时间'), hint: isLate ? tr('晚于现在') : null),
      Row(
        children: [
          _boxButton(
            t,
            fmtMonthDayCompact(_day),
            () => _pickDate(isStart: false),
          ),
          const SizedBox(width: 8),
          _boxButton(t, _clockText(_time), () => _pickTime(isStart: false)),
        ],
      ),
      if (_def.dateField)
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Text(
            tr('测量日期可以选更早的一天，时间按当前时刻。'),
            style: YayaText.body(t, 10.5, color: t.muted),
          ),
        ),
      const SizedBox(height: 8),
      Wrap(
        spacing: 8,
        children: [
          _pill(t, tr('现在'), false, () => _applyInstantOffset(Duration.zero)),
          _pill(
            t,
            tr('-15 分'),
            false,
            () => _applyInstantOffset(const Duration(minutes: 15)),
          ),
          _pill(
            t,
            tr('-30 分'),
            false,
            () => _applyInstantOffset(const Duration(minutes: 30)),
          ),
          _pill(
            t,
            tr('-1 小时'),
            false,
            () => _applyInstantOffset(const Duration(hours: 1)),
          ),
        ],
      ),
    ];
  }

  List<Widget> _spanSection(AppTokens t) {
    final span = checkSpan(
      start: _combine(_startDay, _startTime),
      end: _combine(_endDay, _endTime),
      now: _state.now,
    );
    return [
      if (!_isEdit) ...[
        _timerSection(t),
        const SizedBox(height: 12),
      ],
      _label(t, tr('开始'), hint: tr('结束时刻归属育儿日')),
      Row(
        children: [
          _boxButton(
            t,
            fmtMonthDayCompact(_startDay),
            () => _pickDate(isStart: true),
          ),
          const SizedBox(width: 8),
          _boxButton(t, _clockText(_startTime), () => _pickTime(isStart: true)),
        ],
      ),
      const SizedBox(height: 10),
      _label(t, tr('结束')),
      Row(
        children: [
          _boxButton(t, fmtMonthDayCompact(_endDay), _pickEndDate),
          const SizedBox(width: 8),
          _boxButton(t, _clockText(_endTime), () => _pickTime(isStart: false)),
        ],
      ),
      const SizedBox(height: 8),
      Wrap(
        spacing: 8,
        children: [
          for (final m in const [15, 30, 45, 60, 90])
            _pill(t, tr('{n} 分', {'n': m}), false, () => _applyDuration(m)),
        ],
      ),
      const SizedBox(height: 10),
      _label(t, tr('时长'), hint: tr('由起止时间自动计算')),
      Container(
        key: const ValueKey('span-duration'),
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: t.fgSoft,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Text(
          span.ok
              ? (span.cross
                    ? tr('共 {duration} · 跨夜，按结束时刻归属', {
                        'duration': durationText(span.minutes),
                      })
                    : tr('共 {duration}', {
                        'duration': durationText(span.minutes),
                      }))
              : spanErrorText(span.reason),
          style: span.ok
              ? YayaText.mono(t, 12.5)
              : YayaText.body(
                  t,
                  11.5,
                  color: Theme.of(context).colorScheme.error,
                ),
        ),
      ),
    ];
  }

  /// 亲喂分侧时长：一次记录可以左、右各记一段，合计自动对齐结束时刻。
  /// 两侧都留空时仍按类型拆分起止时间，老记录不会因此变样。
  Widget _breastSidesSection(AppTokens t) {
    final total = _sidesTotalMinutes();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _label(t, tr('分侧时长'), hint: tr('一侧喂完接另一侧，各填各的；合计即总时长')),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: _sideField(t, tr('左侧'), _leftCtrl, 'breast-left')),
            const SizedBox(width: 8),
            Expanded(child: _sideField(t, tr('右侧'), _rightCtrl, 'breast-right')),
          ],
        ),
        const SizedBox(height: 6),
        Text(
          total > 0
              ? tr('合计 {n} 分；改两侧会同步结束时间', {'n': total})
              : tr('两侧都空时，按起止时间与当前类型自动拆分'),
          style: YayaText.body(t, 11, color: t.muted),
        ),
      ],
    );
  }

  Widget _sideField(
    AppTokens t,
    String label,
    TextEditingController ctrl,
    String key,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: YayaText.body(t, 11.5, color: t.muted)),
        const SizedBox(height: 4),
        Row(
          children: [
            _stepButton(
              t,
              Icons.remove,
              () => _bumpSide(ctrl, -1),
            ),
            const SizedBox(width: 6),
            Expanded(
              child: TextField(
                key: ValueKey(key),
                controller: ctrl,
                enabled: !_saving,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                textAlign: TextAlign.center,
                onChanged: (_) => _onSidesChanged(),
                decoration: InputDecoration(
                  isDense: true,
                  contentPadding: const EdgeInsets.symmetric(vertical: 11),
                  hintText: '0',
                  hintStyle: YayaText.body(t, 12.5, color: t.muted),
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
                ),
              ),
            ),
            const SizedBox(width: 6),
            _stepButton(t, Icons.add, () => _bumpSide(ctrl, 1)),
          ],
        ),
      ],
    );
  }

  void _bumpSide(TextEditingController ctrl, int delta) {
    final next = (_sideMinutes(ctrl) + delta).clamp(0, 240).round();
    ctrl.text = next <= 0 ? '' : '$next';
    _onSidesChanged();
  }

  /// 时段记录的计时入口：开始后可以退出应用，回来再结束。
  Widget _timerSection(AppTokens t) {
    final timer = _state.runningTimerOf(_def.key);
    if (timer == null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _label(t, tr('计时'), hint: tr('也可以直接手动填写下方起止时间')),
          GestureDetector(
            key: const ValueKey('span-start-timer'),
            onTap: _saving ? null : _startTimer,
            behavior: HitTestBehavior.opaque,
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 11),
              decoration: BoxDecoration(
                color: t.accentSoft,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.play_arrow_rounded,
                    size: 18,
                    color: t.accentStrong,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    tr('现在开始计时'),
                    style: YayaText.body(
                      t,
                      12.5,
                      color: t.accentStrong,
                      weight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _label(t, tr('计时'), hint: tr('退出应用也会继续')),
        Container(
          padding: const EdgeInsets.fromLTRB(12, 6, 6, 6),
          decoration: BoxDecoration(
            color: t.accentSoft,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Row(
            children: [
              Icon(Icons.timer_outlined, size: 16, color: t.accentStrong),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  tr('计时中 · 从 {time} 开始', {
                    'time': _clockText(TimeOfDay.fromDateTime(timer.start)),
                  }),
                  style: YayaText.body(t, 12, color: t.accentStrong),
                ),
              ),
              TextButton(
                onPressed: _saving ? null : () => _fillFromTimer(timer),
                child: Text(tr('结束并填入')),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Future<void> _startTimer() async {
    final messenger = ScaffoldMessenger.of(context);
    final reminders = AppScope.remindersOf(context);
    final timer = await _state.startTimer(
      category: _def.key,
      type: _type.value,
    );
    if (!mounted) return;
    if (timer == null) {
      setState(() => _error = tr('还没有宝宝档案，无法开始计时'));
      return;
    }
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          tr('已开始计时 · {type}，回首页顶部可结束', {
            'type': displayType(_type.value),
          }),
        ),
        behavior: SnackBarBehavior.floating,
      ),
    );
    Navigator.of(context).pop(false);
    if (reminders != null) {
      unawaited(_ensureTimerNotifPermission(reminders, messenger));
    }
  }

  /// 硬约束：只有用户第一次点「开始计时」才申请通知权限。
  /// 启动、切页、恢复计时都不会走到这里；被拒后只提示一次。
  Future<void> _ensureTimerNotifPermission(
    ReminderController reminders,
    ScaffoldMessengerState messenger,
  ) async {
    var allowed = reminders.permissionGranted;
    if (!allowed && !_state.timerNotifAsked) {
      await _state.markTimerNotifAsked();
      final result = await reminders.requestPermission();
      allowed = result == ReminderController.stateGranted;
    }
    if (!allowed && !_state.timerNotifWarned) {
      await _state.markTimerNotifWarned();
      messenger.showSnackBar(
        SnackBar(
          content: Text(tr('通知权限未开启：计时照常进行，只是通知栏不会显示。')),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  /// 把计时结果填进起止时间；不足 1 分钟按 1 分钟计。
  void _fillFromTimer(RunningTimer timer) {
    var end = _state.now;
    if (end.difference(timer.start).inSeconds < 60) {
      end = timer.start.add(const Duration(minutes: 1));
    }
    setState(() {
      _startDay = DateTime(
        timer.start.year,
        timer.start.month,
        timer.start.day,
      );
      _startTime = TimeOfDay.fromDateTime(timer.start);
      _endDay = DateTime(end.year, end.month, end.day);
      _endTime = TimeOfDay.fromDateTime(end);
      if (_isBreast) {
        var left = timer.leftSec;
        var right = timer.rightSec;
        if (timer.side.isNotEmpty) {
          var sec = end.difference(timer.segmentStart).inSeconds;
          if (sec < 0) sec = 0;
          if (timer.side == '右') {
            right += sec;
          } else {
            left += sec;
          }
        }
        final total = end.difference(timer.start).inSeconds;
        final missing = total - (left + right);
        if (missing > 0) {
          if (timer.side == '右') {
            right += missing;
          } else {
            left += missing;
          }
        }
        if (left + right > 0) {
          _leftCtrl.text = _secsText(left);
          _rightCtrl.text = _secsText(right);
          final next = _def.byValue(
            left > 0 && right > 0
                ? '母乳双侧'
                : (right > 0 ? '母乳右' : '母乳左'),
          );
          if (next != null) {
            _type = next;
            _mode = _def.modeOf(next);
          }
        }
      }
    });
  }

  Widget _boxButton(AppTokens t, String text, VoidCallback onTap) {
    return GestureDetector(
      onTap: _saving ? null : onTap,
      behavior: HitTestBehavior.opaque,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: t.bg,
          border: Border.all(color: t.border),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Text(text, style: YayaText.mono(t, 12.5)),
      ),
    );
  }

  String _clockText(TimeOfDay time) =>
      clockOf(DateTime(2000, 1, 1, time.hour, time.minute));

  Widget _qtySection(AppTokens t) {
    final et = _eff;
    final unit = qtyUnitOf(et, _imperial);
    final step = qtyStepDisplay(et, _imperial);
    final decimals = qtyDecimals(et, _imperial);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (_type.units.length > 1) ...[
          _label(t, tr('单位')),
          Wrap(
            spacing: 8,
            children: [
              for (final u in _type.units)
                _pill(t, displayUnit(u), et.unit == u, () => _setUnit(u)),
            ],
          ),
          const SizedBox(height: 10),
        ],
        _label(
          t,
          _isSpan ? tr('时长（分）') : tr('用量'),
          hint: unit.isEmpty ? null : fmtUnit(unit),
        ),
        Row(
          children: [
            _stepButton(t, Icons.remove, () {
              setState(() {
                final next = _qtyValue(et) - step;
                _qtyCtrl.text = trimNumber(
                  next < qtyMinDisplay(et, _imperial)
                      ? qtyMinDisplay(et, _imperial)
                      : next,
                  decimals: decimals,
                );
              });
            }),
            const SizedBox(width: 8),
            Expanded(
              child: TextField(
                controller: _qtyCtrl,
                enabled: !_saving,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                textAlign: TextAlign.center,
                style: YayaText.mono(t, 16),
                decoration: InputDecoration(
                  filled: true,
                  fillColor: t.bg,
                  isDense: true,
                  contentPadding: const EdgeInsets.symmetric(vertical: 11),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide: BorderSide(color: t.border),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide: BorderSide(color: t.border),
                  ),
                  suffixText: unit.isEmpty ? null : fmtUnit(unit),
                ),
              ),
            ),
            const SizedBox(width: 8),
            _stepButton(t, Icons.add, () {
              setState(() {
                final next = _qtyValue(et) + step;
                _qtyCtrl.text = trimNumber(
                  next > qtyMaxDisplay(et, _imperial)
                      ? qtyMaxDisplay(et, _imperial)
                      : next,
                  decimals: decimals,
                );
              });
            }),
          ],
        ),
        if (et.presets.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Wrap(
              spacing: 8,
              children: [
                for (final p in et.presets)
                  _pill(
                    t,
                    trimNumber(
                      qtyDisplay(et, p, _imperial),
                      decimals: decimals,
                    ),
                    (_qtyValue(et) - qtyDisplay(et, p, _imperial)).abs() <
                        0.001,
                    () => setState(() {
                      _qtyCtrl.text = trimNumber(
                        qtyDisplay(et, p, _imperial),
                        decimals: decimals,
                      );
                    }),
                  ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _stepButton(AppTokens t, IconData icon, VoidCallback onTap) {
    return GestureDetector(
      onTap: _saving ? null : onTap,
      behavior: HitTestBehavior.opaque,
      child: Container(
        width: 42,
        height: 42,
        decoration: BoxDecoration(
          border: Border.all(color: t.border),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Icon(icon, size: 18, color: t.fg),
      ),
    );
  }

  Widget _attrSection(AppTokens t, AttrDef def) {
    final picked = _setOf(def);
    if (_def.key == 'tooth' && def.id == 'toothPos') {
      return _toothSection(t, def, picked);
    }
    final custom = _state.customAttrOptions(_def.key, def.id);
    final exclusive = def.exclusive;
    final options = <String>[
      ...def.options,
      if (def.multi &&
          exclusive.isNotEmpty &&
          !def.options.contains(exclusive) &&
          !custom.contains(exclusive))
        exclusive,
      ...custom,
    ];
    final stale = [
      for (final s in picked)
        if (!options.contains(s)) s,
    ]..sort();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 14),
        Row(
          children: [
            Expanded(
              child: _label(
                t,
                displayAttr(def.label),
                hint: def.multi ? tr('可多选') : null,
              ),
            ),
            TextButton(
              onPressed: _saving ? null : () => _openAttrManager(def),
              style: TextButton.styleFrom(
                visualDensity: VisualDensity.compact,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              child: Text(
                tr('管理'),
                style: YayaText.body(t, 11.5, color: t.accentStrong),
              ),
            ),
          ],
        ),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final o in [...options, ...stale])
              _pill(
                t,
                stale.contains(o)
                    ? tr('{option}（已删除）', {'option': displayAttr(o)})
                    : (custom.contains(o) ? o : displayAttr(o)),
                picked.contains(o),
                () {
                setState(() {
                  if (def.multi) {
                    if (o == exclusive) {
                      picked
                        ..clear()
                        ..add(o);
                    } else {
                      if (exclusive.isNotEmpty) picked.remove(exclusive);
                      if (!picked.remove(o)) picked.add(o);
                    }
                  } else {
                    if (!picked.remove(o)) {
                      picked
                        ..clear()
                        ..add(o);
                    }
                  }
                });
              }),
          ],
        ),
      ],
    );
  }

  /// 出牙：牙位改成点图选择，名称只作为选中后的辅助信息。
  Widget _toothSection(AppTokens t, AttrDef def, Set<String> picked) {
    final recorded = <String, String>{};
    for (final e in _state.toothEntries) {
      if (e.id == widget.entry?.id) continue;
      for (final key in e.attrs.keys) {
        if (toothPositionOf(key) == null) continue;
        recorded.putIfAbsent(key, () => _toothDayText(e.dayKey));
      }
    }
    final stale = [
      for (final s in picked)
        if (toothPositionOf(s) == null) s,
    ]..sort();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 14),
        _label(t, displayAttr(def.label), hint: tr('点图可多选')),
        ToothChart(
          tag: 'sheet',
          selected: picked,
          recorded: recorded,
          enabled: !_saving,
          onTap: (name) => setState(() {
            if (!_attrs.remove(name)) _attrs.add(name);
          }),
          onLongPress: (name) {
            final pos = toothPositionOf(name);
            if (pos != null) showToast(context, pos.detail);
          },
          onHelp: () => showToast(
            context,
            tr('{orientation}；点选多颗，长按可看萌出月龄。', {
              'orientation': tr(kToothChartOrientation),
            }),
          ),
        ),
        const SizedBox(height: 8),
        Text(
          picked.isEmpty
              ? tr('还没有选中牙位，点图上刚冒出来的那颗牙。')
              : tr('已选 {n} 颗：{names}', {
                  'n': picked.length,
                  'names': picked.map(displayAttr).join(tr('、')),
                }),
          style: YayaText.body(
            t,
            11.5,
            color: picked.isEmpty ? t.muted : t.accentStrong,
            weight: picked.isEmpty ? FontWeight.w400 : FontWeight.w600,
            height: 1.5,
          ),
        ),
        if (stale.isNotEmpty) ...[
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final o in stale)
                _pill(
                  t,
                  tr('{option}（已删除）', {'option': displayAttr(o)}),
                  true,
                  () {
                    setState(() => _attrs.remove(o));
                  },
                ),
            ],
          ),
        ],
      ],
    );
  }

  String _toothDayText(String dayKey) {
    final d = parseDayKey(dayKey);
    return d == null ? dayKey : fmtMonthDay(d);
  }

  Widget _orphanSection(AppTokens t) {
    final keys = _orphanAttrs.toList()..sort();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 14),
        _label(t, tr('历史选项'), hint: tr('已删除，默认保留')),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final o in keys)
              _pill(
                t,
                tr('{option}（已删除）', {'option': displayAttr(o)}),
                _orphanAttrs.contains(o),
                () {
                  setState(() {
                    if (!_orphanAttrs.remove(o)) _orphanAttrs.add(o);
                  });
                },
              ),
          ],
        ),
      ],
    );
  }

  Future<void> _openAttrManager(AttrDef def) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (_) => AppScope(
        state: _state,
        child: _AttrOptionManagerSheet(
          state: _state,
          categoryKey: _def.key,
          def: def,
        ),
      ),
    );
    if (mounted) setState(() {});
  }

  List<Widget> _vaxSection(AppTokens t) {
    return [
      const SizedBox(height: 14),
      _label(t, tr('疫苗名称')),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final v in _def.vaxNames)
            _pill(t, displayVax(v), _vaxName == v, () {
              setState(() => _vaxName = v);
            }),
        ],
      ),
      const SizedBox(height: 14),
      Row(
        children: [
          Expanded(
            child: _textField(
              t,
              tr('剂次'),
              _doseCtrl,
              hint: tr('如 1'),
              number: true,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: _textField(t, tr('接种点'), _clinicCtrl, hint: tr('选填')),
          ),
        ],
      ),
      const SizedBox(height: 10),
      _textField(t, tr('批号'), _batchCtrl, hint: tr('选填')),
    ];
  }

  List<Widget> _visitSection(AppTokens t) {
    final follow = parseDayKey(_followUp);
    return [
      const SizedBox(height: 14),
      _textField(
        t,
        tr('机构 / 科室'),
        _clinicCtrl,
        hint: tr('选填，如：市妇幼 儿科'),
      ),
      const SizedBox(height: 10),
      _textField(
        t,
        tr('诊断'),
        _visitDiagnosisCtrl,
        hint: tr('选填，如：急性上呼吸道感染'),
      ),
      const SizedBox(height: 10),
      _textField(
        t,
        tr('医嘱'),
        _visitAdviceCtrl,
        hint: tr('选填，如：多喝水，观察三天'),
      ),
      const SizedBox(height: 14),
      _label(t, tr('复诊日期')),
      Row(
        children: [
          _boxButton(
            t,
            follow == null ? tr('未设置') : fmtMonthDayCompact(follow),
            _pickFollowUp,
          ),
          if (follow != null) ...[
            const SizedBox(width: 8),
            TextButton(
              onPressed: _saving
                  ? null
                  : () => setState(() => _followUp = ''),
              child: Text(tr('清除')),
            ),
          ],
        ],
      ),
      const SizedBox(height: 4),
      Text(
        tr('复诊日期可以选未来的一天，健康页会按日期提示。'),
        style: YayaText.body(t, 10.5, color: t.muted),
      ),
    ];
  }

  Future<void> _pickFollowUp() async {
    final now = _state.now;
    final picked = await showDatePicker(
      context: context,
      initialDate: parseDayKey(_followUp) ?? now,
      firstDate: DateTime(now.year - 2),
      lastDate: DateTime(now.year + 3, 12, 31),
      helpText: tr('选择复诊日期'),
    );
    if (picked != null) {
      setState(() => _followUp = calendarKey(picked));
    }
  }

  List<Widget> _measureSection(AppTokens t) {
    return [
      const SizedBox(height: 14),
      Row(
        children: [
          for (final f in _def.fields)
            Expanded(
              child: Padding(
                padding: EdgeInsets.only(right: f == _def.fields.last ? 0 : 10),
                child: _textField(
                  t,
                  tr('{field}（{unit}）', {
                    'field': displayField(f.label),
                    'unit': f.unit,
                  }),
                  _metricCtrls[f.key]!,
                  hint: trimNumber(f.min, decimals: f.decimals),
                  number: true,
                ),
              ),
            ),
        ],
      ),
    ];
  }

  Widget _toggleSection(AppTokens t, ToggleDef def) {
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Row(
        children: [
          Switch(
            value: _routine,
            onChanged: _saving ? null : (v) => setState(() => _routine = v),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(tr(def.label), style: YayaText.body(t, 12.5)),
                Text(tr(def.text), style: YayaText.body(t, 10.5, color: t.muted)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _textSection(AppTokens t, TextFieldDef def) {
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: _textField(
        t,
        tr(def.label),
        _medNameCtrl,
        hint: tr(def.placeholder),
      ),
    );
  }

  Widget _textField(
    AppTokens t,
    String label,
    TextEditingController controller, {
    String hint = '',
    bool number = false,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _label(t, label),
        TextField(
          controller: controller,
          enabled: !_saving,
          keyboardType: number
              ? const TextInputType.numberWithOptions(decimal: true)
              : TextInputType.text,
          style: YayaText.body(t, 13),
          decoration: InputDecoration(
            filled: true,
            fillColor: t.bg,
            isDense: true,
            hintText: hint,
            hintStyle: YayaText.body(t, 12, color: t.muted),
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 11,
              vertical: 11,
            ),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: BorderSide(color: t.border),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: BorderSide(color: t.border),
            ),
          ),
        ),
      ],
    );
  }

  Widget _noteSection(AppTokens t) {
    if (_def.key == 'journal') {
      return _textField(
        t,
        tr('文字'),
        _noteCtrl,
        hint: tr('选填，如：今天第一次自己翻身'),
      );
    }
    return _textField(
      t,
      tr('备注'),
      _noteCtrl,
      hint: tr('选填，如：吃完就睡了'),
    );
  }

  Widget _errorBox(AppTokens t) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 9),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.error.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: Theme.of(context).colorScheme.error.withValues(alpha: 0.4),
        ),
      ),
      child: Text(
        _error,
        style: YayaText.body(t, 12, color: Theme.of(context).colorScheme.error),
      ),
    );
  }

  Widget _footer(AppTokens t) {
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
        child: SizedBox(
          width: double.infinity,
          height: 46,
          child: FilledButton(
            onPressed: _saving ? null : _save,
            style: FilledButton.styleFrom(
              backgroundColor: t.accent,
              foregroundColor: t.onAccent,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            child: Text(
              _saving
                  ? tr('保存中…')
                  : (_isEdit ? tr('保存修改') : tr('保存记录')),
              style: YayaText.body(
                t,
                14,
                color: t.onAccent,
                weight: FontWeight.w600,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 单个属性组的选项管理：内置只读，自定义可改名 / 删除 / 新增。
class _AttrOptionManagerSheet extends StatefulWidget {
  const _AttrOptionManagerSheet({
    required this.state,
    required this.categoryKey,
    required this.def,
  });

  final AppState state;
  final String categoryKey;
  final AttrDef def;

  @override
  State<_AttrOptionManagerSheet> createState() =>
      _AttrOptionManagerSheetState();
}

class _AttrOptionManagerSheetState extends State<_AttrOptionManagerSheet> {
  final _input = TextEditingController();
  bool _busy = false;
  String _error = '';

  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  Future<void> _add() async {
    if (_busy) return;
    _busy = true;
    try {
      final error = await widget.state.addAttrOption(
        categoryKey: widget.categoryKey,
        attrId: widget.def.id,
        value: _input.text,
      );
      if (!mounted) return;
      if (error == null) {
        _input.clear();
        setState(() => _error = '');
      } else {
        setState(() => _error = error);
      }
    } finally {
      _busy = false;
    }
  }

  Future<void> _rename(String oldValue) async {
    final controller = TextEditingController(text: oldValue);
    final next = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(tr('重命名选项')),
        content: TextField(
          controller: controller,
          autofocus: true,
          maxLength: 12,
          decoration: InputDecoration(hintText: tr('1–12 个字')),
          onSubmitted: (v) => Navigator.of(ctx).pop(v),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text(tr('取消')),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(controller.text),
            child: Text(tr('保存')),
          ),
        ],
      ),
    );
    controller.dispose();
    if (next == null || !mounted) return;
    final error = await widget.state.renameAttrOption(
      categoryKey: widget.categoryKey,
      attrId: widget.def.id,
      oldValue: oldValue,
      newValue: next,
    );
    if (!mounted) return;
    setState(() => _error = error ?? '');
    if (error == null) showToast(context, tr('已改名'));
  }

  Future<void> _delete(String value) async {
    final error = await widget.state.deleteAttrOption(
      categoryKey: widget.categoryKey,
      attrId: widget.def.id,
      value: value,
    );
    if (!mounted) return;
    setState(() => _error = error ?? '');
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final custom = widget.state.customAttrOptions(
      widget.categoryKey,
      widget.def.id,
    );
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: Container(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.8,
        ),
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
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
              children: [
                Expanded(
                  child: Text(
                    tr('管理「{name}」', {'name': displayAttr(widget.def.label)}),
                    style: YayaText.display(t, 16),
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.close, size: 20),
                  tooltip: tr('关闭'),
                ),
              ],
            ),
            Text(
              tr('内置选项只读；自定义选项可以改名或删除，历史记录不会丢。'),
              style: YayaText.body(t, 11, color: t.muted, height: 1.45),
            ),
            const SizedBox(height: 8),
            Flexible(
              child: ListView(
                shrinkWrap: true,
                children: [
                  for (final value in widget.def.options)
                    _optionRow(t, value, builtin: true),
                  if (custom.isNotEmpty) const Divider(height: 18),
                  for (final value in custom)
                    _optionRow(t, value, builtin: false),
                ],
              ),
            ),
            if (_error.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  _error,
                  style: YayaText.body(
                    t,
                    11.5,
                    color: Theme.of(context).colorScheme.error,
                  ),
                ),
              ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _input,
                    maxLength: 12,
                    enabled: !_busy,
                    textInputAction: TextInputAction.done,
                    onSubmitted: (_) => _add(),
                    decoration: InputDecoration(
                      hintText: tr('新增选项'),
                      counterText: '',
                      isDense: true,
                      filled: true,
                      fillColor: t.bg,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 11,
                        vertical: 11,
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                        borderSide: BorderSide(color: t.border),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                        borderSide: BorderSide(color: t.border),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                SizedBox(
                  height: 42,
                  child: FilledButton(
                    onPressed: _busy ? null : _add,
                    style: FilledButton.styleFrom(
                      backgroundColor: t.accent,
                      foregroundColor: t.onAccent,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    child: Text(tr('添加')),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _optionRow(AppTokens t, String value, {required bool builtin}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 1),
      child: Row(
        children: [
          Expanded(
            child: Text(
              builtin ? displayAttr(value) : value,
              style: YayaText.body(t, 13),
            ),
          ),
          if (builtin)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
              decoration: BoxDecoration(
                color: t.bg,
                border: Border.all(color: t.border),
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                tr('内置'),
                style: YayaText.body(t, 10, color: t.muted),
              ),
            )
          else ...[
            IconButton(
              onPressed: _busy ? null : () => _rename(value),
              icon: const Icon(Icons.edit_outlined, size: 18),
              tooltip: tr('改名'),
              visualDensity: VisualDensity.compact,
            ),
            IconButton(
              onPressed: _busy ? null : () => _delete(value),
              icon: const Icon(Icons.delete_outline, size: 18),
              tooltip: tr('删除'),
              visualDensity: VisualDensity.compact,
            ),
          ],
        ],
      ),
    );
  }
}


