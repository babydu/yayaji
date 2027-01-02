import 'dart:convert';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';

import '../core/health/health_rules.dart';
import '../core/notify/custom_reminder.dart';
import '../core/time/day_window.dart';
import '../l10n/app_lang.dart';
import '../l10n/formats.dart';
import '../l10n/tr.dart';
import '../data/attachment/attachment_store.dart';
import '../data/categories.dart';
import '../data/dao/attachment_dao.dart';
import '../data/dao/attr_option_dao.dart';
import '../data/dao/baby_dao.dart';
import '../data/dao/custom_category_dao.dart';
import '../data/dao/entry_dao.dart';
import '../data/dao/family_member_dao.dart';
import '../data/dao/last_used_dao.dart';
import '../data/dao/milestone_dao.dart';
import '../data/dao/running_timer_dao.dart';
import '../data/dao/settings_dao.dart';
import '../data/db/app_database.dart';
import '../data/models/attachment.dart';
import '../data/models/attr_option.dart';
import '../data/models/baby.dart';
import '../data/models/baby_photo.dart';
import '../data/models/custom_category.dart';
import '../data/models/entry.dart';
import '../data/models/family_member.dart';
import '../data/models/milestone.dart';
import '../data/models/running_timer.dart';
import '../data/seed/sample_data.dart';
import '../data/transfer/backup_service.dart';
import '../features/record/record_logic.dart';

/// 某一天（育儿日）的汇总。全部由真实记录直接算出。
@immutable
class DayTotals {
  const DayTotals({
    this.bottleMl = 0,
    this.breastMin = 0,
    this.feedCount = 0,
    this.sleepMin = 0,
    this.diaperCount = 0,
    this.waterMl = 0,
    this.sunMin = 0,
  });

  final double bottleMl;
  final int breastMin;
  final int feedCount;
  final int sleepMin;
  final int diaperCount;
  final double waterMl;
  final int sunMin;

  bool get isEmpty =>
      bottleMl == 0 &&
      breastMin == 0 &&
      feedCount == 0 &&
      sleepMin == 0 &&
      diaperCount == 0 &&
      waterMl == 0 &&
      sunMin == 0;

  static DayTotals of(Iterable<Entry> entries) {
    var bottleMl = 0.0;
    var breastMin = 0;
    var feedCount = 0;
    var sleepMin = 0;
    var diaperCount = 0;
    var waterMl = 0.0;
    var sunMin = 0;
    for (final e in entries) {
      switch (e.category) {
        case 'milk':
          feedCount++;
          if (e.typeKind == 'bottle') bottleMl += e.amount;
          if (e.typeKind == 'breast') breastMin += e.amount.round();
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
        case 'sun':
          // 与旧版一致：只有「户外」计入日晒，阳台与窗边不算。
          if (e.typeKind == 'outdoor') sunMin += e.amount.round();
          break;
      }
    }
    return DayTotals(
      bottleMl: bottleMl,
      breastMin: breastMin,
      feedCount: feedCount,
      sleepMin: sleepMin,
      diaperCount: diaperCount,
      waterMl: waterMl,
      sunMin: sunMin,
    );
  }
}

class AppState extends ChangeNotifier {
  AppState(
    this._database, {
    DateTime Function()? clock,
    AttachmentStore? attachmentStore,
  }) : _clock = clock ?? DateTime.now,
       attachmentStore = attachmentStore ?? AttachmentStore() {
    _babies = BabyDao(_database.db);
    _entries = EntryDao(_database.db);
    _milestones = MilestoneDao(_database.db);
    _settings = SettingsDao(_database.db);
    _lastUsedDao = LastUsedDao(_database.db);
    _familyDao = FamilyMemberDao(_database.db);
    _attrOptionDao = AttrOptionDao(_database.db);
    _customDao = CustomCategoryDao(_database.db);
    _attachmentsDao = AttachmentDao(_database.db);
    _runningDao = RunningTimerDao(_database.db);
  }

  /// 上限：最多 6 个宝宝、8 位家庭成员。
  static const int maxBabies = 6;
  static const int maxFamilyMembers = 8;

  final AppDatabase _database;
  final DateTime Function() _clock;

  /// 附件文件仓库：表单选图、回滚与删除记录都走这里。
  final AttachmentStore attachmentStore;

  late final BabyDao _babies;
  late final EntryDao _entries;
  late final MilestoneDao _milestones;
  late final SettingsDao _settings;
  late final LastUsedDao _lastUsedDao;
  late final FamilyMemberDao _familyDao;
  late final AttrOptionDao _attrOptionDao;
  late final CustomCategoryDao _customDao;
  late final AttachmentDao _attachmentsDao;
  late final RunningTimerDao _runningDao;

  bool _loaded = false;
  List<Baby> _babyList = const [];
  Baby? _baby;
  List<Entry> _todayEntries = const [];

  /// 今日窗口内可见的相邻日记录（时间轴跨夜用），随写操作一起刷新，
  /// 这样时间轴不需要在 build 里发数据库查询。
  List<Entry> _todayAround = const [];

  /// 全量健康事项（出牙 / 测量 / 用药 / 疫苗），不受统计区间限制。
  List<Entry> _healthEntries = const [];
  List<Entry> _weekEntries = const [];
  List<Entry> _monthEntries = const [];
  List<Entry> _measureEntries = const [];
  List<Entry> _vaxEntries = const [];
  List<Entry> _toothEntries = const [];
  List<Milestone> _milestoneList = const [];
  List<FamilyMember> _familyList = const [];
  List<CustomCategory> _customList = const [];
  List<AttrOption> _attrOptionList = const [];
  Map<String, String> _settingMap = const {};
  Map<String, LastUsed> _lastUsed = const {};
  Map<String, int> _lastUsedTs = const {};
  Entry? _latestMeasure;
  int _totalEntries = 0;
  int _idSeq = 0;
  int _dataRev = 0;
  int _sampleCount = 0;
  List<RunningTimer> _running = const [];
  String? _loadedDayKey;

  /// 记录集合的版本号：保存、删除、重新加载都会 +1，用来判断缓存是否过期。
  int get dataRev => _dataRev;

  bool get loaded => _loaded;
  DateTime get now => _clock();
  List<Baby> get babies => _babyList;
  Baby? get baby => _baby;
  List<Entry> get todayEntries => _todayEntries;
  List<Entry> get todayAroundEntries => _todayAround;
  List<Entry> get healthEntries => _healthEntries;
  List<Entry> get weekEntries => _weekEntries;

  /// 近 30 天（含今天）的记录，趋势页做区间统计用。
  List<Entry> get monthEntries => _monthEntries;
  List<Entry> get measureEntries => _measureEntries;
  List<Entry> get vaxEntries => _vaxEntries;
  List<Entry> get toothEntries => _toothEntries;
  List<Milestone> get milestones => _milestoneList;
  Map<String, String> get settings => _settingMap;

  String get todayKey => parentingDayKey(now);

  /// 首次启动（既没有宝宝，也没做过选择）时展示欢迎说明。
  bool get needsSamplePrompt =>
      _loaded && _baby == null && setting('seeded').isEmpty;

  /// 当前库里是否还留着示例记录。
  bool get hasSampleData => _sampleCount > 0;

  int get sampleEntryCount => _sampleCount;

  /// 育儿日起点（分钟，默认 06:00）。
  int get dayStartMinutes => dayStartMinutesOf(_settingMap['dayStartMin']);

  String get themeChoice => _settingMap['theme'] ?? 'light';
  String get units => _settingMap['units'] ?? 'metric';
  bool get isImperial => units == 'imperial';

  /// 首页日期滑动方向：`right`（右滑看前一天，默认）或 `left`（左滑看前一天）。
  String get dateSwipe => _settingMap['dateSwipe'] == 'left' ? 'left' : 'right';
  bool get dateSwipeRightForPrev => dateSwipe == 'right';

  /// 各页的口径说明逐条独立控制：默认展示，用户可在说明旁边就地关闭。
  /// `hint.<id>` = 'off' 表示先关掉（可在「关于」里恢复），'never' 表示永不提示。
  bool hintVisible(String id) {
    final v = _settingMap['hint.$id'];
    return v == null || v.isEmpty || v == 'on';
  }

  bool hintPermanentlyOff(String id) => _settingMap['hint.$id'] == 'never';

  Future<void> dismissHint(String id, {bool forever = false}) =>
      setSetting('hint.$id', forever ? 'never' : 'off');

  Future<void> restoreHint(String id) => setSetting('hint.$id', 'on');

  /// 计时通知的权限只请求一次；被拒后只做一次应用内提示，不重复打扰。
  bool get timerNotifAsked => _settingMap['timerNotifAsked'] == '1';
  bool get timerNotifWarned => _settingMap['timerNotifWarned'] == '1';

  Future<void> markTimerNotifAsked() =>
      setSetting('timerNotifAsked', '1');

  Future<void> markTimerNotifWarned() =>
      setSetting('timerNotifWarned', '1');

  /// 当前宝宝进行中的计时，按开始时刻升序。
  List<RunningTimer> get runningTimers => _running;

  RunningTimer? runningTimerOf(String category) {
    for (final t in _running) {
      if (t.category == category) return t;
    }
    return null;
  }

  /// 开始一段计时。同一类别同时只允许一段，返回已有计时用于提示。
  Future<RunningTimer?> startTimer({
    required String category,
    required String type,
  }) async {
    final current = _baby;
    if (current == null) return null;
    final existing = runningTimerOf(category);
    if (existing != null) return existing;
    final nowMs = now.millisecondsSinceEpoch;
    final breast = category == 'milk' && type.startsWith('母乳');
    final timer = RunningTimer(
      // 带上类别：测试与恢复场景里时钟可能停在同一个微秒，
      // 纯时间戳做主键会让并行计时的另一段撞键。
      id: 'rt-${current.id}-$category-${now.microsecondsSinceEpoch}',
      babyId: current.id,
      category: category,
      type: type,
      startedAt: nowMs,
      createdAt: nowMs,
      side: breast ? (type == '母乳右' ? '右' : '左') : '',
      sideStartedAt: breast ? nowMs : null,
    );
    await _runningDao.insert(timer);
    _running = await _runningDao.byBaby(current.id);
    notifyListeners();
    return timer;
  }

  /// 亲喂换侧：把当前这一段的秒数累计到本侧，切换到另一侧并重置本段起点。
  /// 非亲喂计时是空操作。
  Future<RunningTimer?> switchTimerSide(String id) async {
    final current = _baby;
    if (current == null) return null;
    RunningTimer? target;
    for (final t in _running) {
      if (t.id == id) target = t;
    }
    if (target == null || target.side.isEmpty) return target;
    final nowMs = now.millisecondsSinceEpoch;
    final elapsed = (nowMs - target.segmentStart.millisecondsSinceEpoch) ~/ 1000;
    final add = elapsed < 0 ? 0 : elapsed;
    final left = target.side == '左' ? target.leftSec + add : target.leftSec;
    final right = target.side == '右' ? target.rightSec + add : target.rightSec;
    final nextSide = target.side == '右' ? '左' : '右';
    await _runningDao.updateSide(
      id: id,
      side: nextSide,
      type: nextSide == '右' ? '母乳右' : '母乳左',
      leftSec: left,
      rightSec: right,
      sideStartedAt: nowMs,
    );
    _running = await _runningDao.byBaby(current.id);
    notifyListeners();
    for (final t in _running) {
      if (t.id == id) return t;
    }
    return null;
  }

  /// 丢弃一段计时（不生成记录）。
  Future<void> discardTimer(String id) async {
    final current = _baby;
    if (current == null) return;
    await _runningDao.deleteById(id);
    _running = await _runningDao.byBaby(current.id);
    notifyListeners();
  }

  /// 新记录保存后清掉同类别残留的计时，避免首页一直挂着一条已过时的计时。
  Future<void> clearTimerOf(String category) async {
    final current = _baby;
    if (current == null) return;
    if (runningTimerOf(category) == null) return;
    await _runningDao.deleteByCategory(current.id, category);
    _running = await _runningDao.byBaby(current.id);
    notifyListeners();
  }

  DayTotals get todayTotals => DayTotals.of(_todayEntries);

  int get ageDays => _baby == null ? 0 : ageDaysOf(_baby!.birth, now: now);

  /// 宝宝龄期文案。没填出生日期时给出可读占位，避免出现「第 0 天」。
  String get ageLabel {
    final b = _baby;
    if (b == null) return '';
    if (b.birth.isEmpty) {
      final due = DateTime.tryParse(b.dueDate);
      final today = DateTime(now.year, now.month, now.day);
      if (due != null && !due.isBefore(today)) return tr('未出生');
      return tr('未填生日');
    }
    return fmtAgeDays(ageDays);
  }

  String setting(String key, [String fallback = '']) =>
      _settingMap[key] ?? fallback;

  /// 语言设置：缺省与非法值都按默认简体中文处理。
  String get langSetting {
    final v = _settingMap[AppLangSetting.key];
    if (v == null || !AppLangSetting.values.contains(v)) {
      return AppLangSetting.zh;
    }
    return v;
  }

  /// 当前实际生效的语言。「跟随系统」时读系统语言，非中英回落中文。
  AppLang get lang => AppLangSetting.resolve(
    langSetting,
    ui.PlatformDispatcher.instance.locales,
  );

  Future<void> setLang(String value) => setSetting(AppLangSetting.key, value);

  bool settingOn(String key, {bool fallback = false}) {
    final v = _settingMap[key];
    if (v == null) return fallback;
    return v == '1' || v == 'true';
  }

  double get ageMonths => ageDays / 30.4375;

  /// 疫苗提前提醒天数：只认 1 / 3 / 7，其余按 3。
  int get vaxLeadDays => vaxLeadDaysOf(setting('leadDays'));

  /// 疫苗逾期多久升级为「建议咨询」：3–30 天，默认 14。
  int get vaxOverdueDays => vaxOverdueDaysOf(setting('vaxOverdueDays'));

  bool get summaryOn => settingOn('summaryOn', fallback: true);

  // ---- 提醒与通知（默认值对齐旧版 0.7.2） ----

  bool get feedRemindOn => settingOn('feedRemindOn', fallback: true);

  bool get vaxNotifyOn => settingOn('vaxNotify', fallback: true);

  bool get medRemindOn => settingOn('medRemindOn', fallback: true);

  /// 自定义提醒：JSON 存在 settings 里，最多 [kMaxCustomReminders] 条。
  static const int kMaxCustomReminders = 12;

  List<CustomReminder> get customReminders =>
      CustomReminder.decodeList(setting('customReminders'));

  Future<void> saveCustomReminder(CustomReminder reminder) async {
    final list = [...customReminders];
    final index = list.indexWhere((r) => r.id == reminder.id);
    if (index >= 0) {
      list[index] = reminder;
    } else {
      if (list.length >= kMaxCustomReminders) return;
      list.add(reminder);
    }
    await setSetting('customReminders', CustomReminder.encodeList(list));
  }

  Future<void> removeCustomReminder(String id) async {
    final list = customReminders.where((r) => r.id != id).toList();
    await setSetting('customReminders', CustomReminder.encodeList(list));
    await _settings.remove('notifySent:rule:$id');
  }

  bool get quietOn => settingOn('quietOn', fallback: true);

  int get quietStartHour {
    final v = int.tryParse(setting('quietStart', '22'));
    return v != null && v >= 0 && v <= 23 ? v : 22;
  }

  int get quietEndHour {
    final v = int.tryParse(setting('quietEnd', '6'));
    return v != null && v >= 0 && v <= 23 ? v : 6;
  }

  Future<void> setToggle(String key, bool value) =>
      setSetting(key, value ? '1' : '0');

  Future<void> setSetting(String key, String value) async {
    _settingMap = {..._settingMap, key: value};
    notifyListeners();
    await _settings.put(key, value);
  }

  /// 喂养间隔提醒的取数：只认亲喂与瓶喂，辅食不重置两顿奶的间隔。
  Future<Entry?> latestMilkFeedEntry() async {
    final current = _baby;
    if (current == null) return null;
    return _entries.latestMilkFeed(current.id);
  }

  Future<List<Entry>> entriesOfCategory(String category) async {
    final current = _baby;
    if (current == null) return const [];
    return _entries.byCategory(current.id, category);
  }

  /// 历史某一天的完整记录。今日仍走预热的 [todayEntries]，历史页按需查询。
  Future<List<Entry>> entriesOn(String dayKey) async {
    final current = _baby;
    if (current == null) return const [];
    return _entries.byDay(current.id, dayKey);
  }

  /// 时间轴专用：某天窗口内可能出现的记录（前后各多查一天）。
  ///
  /// 按天归属的口径是「结束时刻」，所以 21 日 21 点睡到 22 日 8 点只落在
  /// 22 日；这里把相邻两天的记录一并取回，交给时间轴按各自窗口裁剪，跨夜
  /// 时段就能在前后两天都看到自己那一段。
  Future<List<Entry>> entriesAround(String dayKey) async {
    final current = _baby;
    if (current == null) return const [];
    return _entries.byDayKeys(current.id, [
      shiftDayKey(dayKey, -1),
      dayKey,
      shiftDayKey(dayKey, 1),
    ]);
  }

  /// 「全部类别」面板排序用：当前宝宝每个类别最近一次记录的时间戳。
  /// 在 [load] 里一次查好，面板打开时直接读，不再等数据库。
  Map<String, int> get categoryRecency => _lastUsedTs;

  /// 每日小结收起后当天不再出现（与旧版一致，跨天自动恢复）。
  bool get summaryDismissed => setting('summaryDismissed') == todayKey;

  Future<void> dismissSummary() async {
    _settingMap = {..._settingMap, 'summaryDismissed': todayKey};
    notifyListeners();
    await _settings.put('summaryDismissed', todayKey);
  }

  /// 健康信号点按后按 id 找回记录：今日、近 7 天与全量测量/疫苗都查。
  Entry? entryById(String id) {
    if (id.isEmpty) return null;
    for (final list in [
      _todayEntries,
      _weekEntries,
      _measureEntries,
      _vaxEntries,
    ]) {
      for (final e in list) {
        if (e.id == id) return e;
      }
    }
    return null;
  }

  // ---- 自定义类别 ----

  List<CustomCategory> get customCategories => _customList;

  CustomCategory? customCategoryById(String id) {
    if (id.isEmpty) return null;
    for (final c in _customList) {
      if (c.id == id) return c;
    }
    return null;
  }

  /// 记录里存的是类别 key（内置）或 `custom:<id>`（自定义）。
  CategoryDef? categoryDef(String key) {
    if (key.startsWith('custom:')) {
      final cat = customCategoryById(key.substring(7));
      return cat?.toDef();
    }
    return categoryDefOf(key);
  }

  /// 编辑历史记录用：类别已删除时用记录里的名称、单位拼一个可用定义。
  CategoryDef? categoryDefForEntry(Entry entry) {
    if (entry.category == 'custom') {
      final cat = customCategoryById(entry.customCategoryId);
      return cat?.toDef() ?? customDefFromEntry(entry);
    }
    return categoryDefOf(entry.category);
  }

  String categoryKeyOf(Entry entry) => entry.category == 'custom'
      ? 'custom:${entry.customCategoryId}'
      : entry.category;

  String? _customNameError(String label, {String? excludeId}) {
    if (label.isEmpty) return tr('请填写名称');
    if (_customList.any((c) => c.label == label && c.id != excludeId)) {
      return tr('已经有同名的类别了');
    }
    if (kCategories.values.any((d) => d.label == label)) {
      return tr('这个名称和自带类别重名了，换一个吧');
    }
    return null;
  }

  Future<String?> addCustomCategory({
    required String label,
    required String icon,
    required String color,
    required String measure,
    required String unit,
    required double step,
    required double amount,
    required bool span,
    required List<double> presets,
    required bool home,
  }) async {
    final name = label.trim();
    final unitText = unit.trim();
    final error = _customNameError(name);
    if (error != null) return error;
    if (unitText.isEmpty) return tr('请填写单位，比如 次、ml、分');
    if (_customList.length >= kMaxCustomCategories) {
      return tr('最多 {n} 个自定义类别', {'n': kMaxCustomCategories});
    }
    final md = customMeasureOf(measure);
    final safeStep = (step > 0 && step.isFinite)
        ? math.min(step, 100.0)
        : md.step;
    final safeAmount = (amount >= 0 && amount.isFinite)
        ? math.min(amount, 9999.0)
        : md.amount;
    final maxValue = math.max(
      math.max((safeAmount * 3).ceilToDouble(), md.max),
      safeAmount + safeStep,
    );
    final nowMs = now.millisecondsSinceEpoch;
    final category = CustomCategory(
      id: 'c${DateTime.now().microsecondsSinceEpoch}',
      label: name,
      icon: icon,
      color: color,
      measure: measure,
      unit: unitText,
      amount: safeAmount,
      step: safeStep,
      minValue: 0,
      maxValue: maxValue,
      decimals: safeStep < 1 ? 1 : 0,
      span: span && measure == 'duration',
      home: home,
      sortOrder: _customList.length,
      presets: normalizeCustomPresets(
        presets,
        amount: safeAmount,
        step: safeStep,
        min: 0,
        max: maxValue,
      ),
      createdAt: nowMs,
      updatedAt: nowMs,
    );
    await _customDao.insert(category);
    _customList = await _customDao.all();
    notifyListeners();
    return null;
  }

  Future<String?> updateCustomCategory({
    required String id,
    required String label,
    required String icon,
    required String color,
    required String measure,
    required String unit,
    required double step,
    required double amount,
    required bool span,
    required List<double> presets,
    required bool home,
  }) async {
    final old = customCategoryById(id);
    if (old == null) return tr('这个类别已经不在了');
    final name = label.trim();
    final unitText = unit.trim();
    final error = _customNameError(name, excludeId: id);
    if (error != null) return error;
    if (unitText.isEmpty) return tr('请填写单位，比如 次、ml、分');
    final md = customMeasureOf(measure);
    final safeStep = (step > 0 && step.isFinite)
        ? math.min(step, 100.0)
        : md.step;
    final safeAmount = (amount >= 0 && amount.isFinite)
        ? math.min(amount, 9999.0)
        : md.amount;
    final maxValue = math.max(
      math.max((safeAmount * 3).ceilToDouble(), md.max),
      safeAmount + safeStep,
    );
    final updated = CustomCategory(
      id: old.id,
      label: name,
      icon: icon,
      color: color,
      measure: measure,
      unit: unitText,
      amount: safeAmount,
      step: safeStep,
      minValue: 0,
      maxValue: maxValue,
      decimals: safeStep < 1 ? 1 : 0,
      span: span && measure == 'duration',
      home: home,
      sortOrder: old.sortOrder,
      presets: normalizeCustomPresets(
        presets,
        amount: safeAmount,
        step: safeStep,
        min: 0,
        max: maxValue,
      ),
      createdAt: old.createdAt,
      updatedAt: now.millisecondsSinceEpoch,
    );
    await _customDao.update(updated);
    _customList = await _customDao.all();
    notifyListeners();
    return null;
  }

  /// 只删类别本身，历史记录原样保留，时间线仍能显示与编辑。
  Future<void> deleteCustomCategory(String id) async {
    await _customDao.delete(id);
    _customList = await _customDao.all();
    // 类别没了，进行中的计时再也结束不了，一并清掉。
    await _runningDao.deleteByCategoryAll('custom:$id');
    final current = _baby;
    _running = current == null ? const [] : await _runningDao.byBaby(current.id);
    notifyListeners();
  }

  // ---- 自定义属性选项 ----

  List<AttrOption> _liveOptions(String categoryKey, String attrId) {
    final list = [
      for (final o in _attrOptionList)
        if (o.categoryKey == categoryKey && o.attrId == attrId && !o.deleted) o,
    ];
    list.sort((a, b) {
      final bySort = a.sortOrder.compareTo(b.sortOrder);
      return bySort != 0 ? bySort : a.createdAt.compareTo(b.createdAt);
    });
    return list;
  }

  /// 某个属性组下用户新增的选项（内置项不在这里）。
  List<String> customAttrOptions(String categoryKey, String attrId) => [
    for (final o in _liveOptions(categoryKey, attrId)) o.value,
  ];

  /// 内置 + 自定义，表单直接渲染。
  List<String> attrOptionsFor(String categoryKey, AttrDef def) => [
    ...def.options,
    ...customAttrOptions(categoryKey, def.id),
  ];

  /// 同类别里所有已占用的选项文本（内置 + 生效中的自定义）。
  /// 记录里只存选项文本，所以唯一性必须按整个类别校验。
  Set<String> _optionTexts(String categoryKey) {
    final out = <String>{};
    final def = categoryDef(categoryKey);
    if (def != null) {
      for (final group in attrDefsOf(def)) {
        out.addAll(group.options);
        if (group.exclusive.isNotEmpty) out.add(group.exclusive);
      }
    }
    for (final o in _attrOptionList) {
      if (o.categoryKey == categoryKey && !o.deleted) out.add(o.value);
    }
    return out;
  }

  bool _isBuiltinOption(String categoryKey, String attrId, String value) {
    final def = categoryDef(categoryKey);
    if (def == null) return false;
    for (final group in attrDefsOf(def)) {
      if (group.id == attrId &&
          (group.options.contains(value) || group.exclusive == value)) {
        return true;
      }
    }
    return false;
  }

  Future<String?> addAttrOption({
    required String categoryKey,
    required String attrId,
    required String value,
  }) async {
    final text = value.trim();
    if (text.isEmpty) return tr('请填写选项内容');
    if (text.length > 12) return tr('选项最多 12 个字');
    final live = _liveOptions(categoryKey, attrId);
    if (live.length >= 20) return tr('每组属性最多 20 个自定义选项');
    final nowMs = now.millisecondsSinceEpoch;
    final deleted = _attrOptionList.where(
      (o) =>
          o.categoryKey == categoryKey &&
          o.attrId == attrId &&
          o.value == text &&
          o.deleted,
    );
    if (deleted.isNotEmpty) {
      await _database.db.update(
        'attr_options',
        {'deleted': 0, 'sort_order': live.length, 'updated_at': nowMs},
        where: 'category_key = ? AND attr_id = ? AND value = ?',
        whereArgs: [categoryKey, attrId, text],
      );
      _attrOptionList = await _attrOptionDao.all();
      notifyListeners();
      return null;
    }
    if (_optionTexts(categoryKey).contains(text)) {
      return tr('这个类别里已经有「{value}」了', {'value': text});
    }
    await _attrOptionDao.insert(
      AttrOption(
        categoryKey: categoryKey,
        attrId: attrId,
        value: text,
        sortOrder: live.length,
        createdAt: nowMs,
        updatedAt: nowMs,
      ),
    );
    _attrOptionList = await _attrOptionDao.all();
    notifyListeners();
    return null;
  }

  /// 改名会同步改写历史记录的属性值，旧记录不会丢掉这一项。
  Future<String?> renameAttrOption({
    required String categoryKey,
    required String attrId,
    required String oldValue,
    required String newValue,
  }) async {
    final text = newValue.trim();
    if (text == oldValue) return null;
    if (text.isEmpty) return tr('请填写选项内容');
    if (text.length > 12) return tr('选项最多 12 个字');
    if (_isBuiltinOption(categoryKey, attrId, oldValue)) {
      return tr('内置选项不能改名');
    }
    final live = _liveOptions(categoryKey, attrId);
    final existing = live.where((o) => o.value == oldValue).toList();
    if (existing.isEmpty) return tr('这个选项已经不在了');
    if (_optionTexts(categoryKey).contains(text)) {
      return tr('这个类别里已经有「{value}」了', {'value': text});
    }
    final nowMs = now.millisecondsSinceEpoch;
    final isCustom = categoryKey.startsWith('custom:');
    final entryWhere = isCustom
        ? 'category = ? AND custom_category_id = ?'
        : 'category = ?';
    final entryArgs = isCustom
        ? ['custom', categoryKey.substring(7)]
        : [categoryKey];
    await _database.db.transaction((txn) async {
      await txn.delete(
        'attr_options',
        where: 'category_key = ? AND attr_id = ? AND value = ?',
        whereArgs: [categoryKey, attrId, text],
      );
      await txn.delete(
        'attr_options',
        where: 'category_key = ? AND attr_id = ? AND value = ?',
        whereArgs: [categoryKey, attrId, oldValue],
      );
      await txn.insert('attr_options', AttrOption(
        categoryKey: categoryKey,
        attrId: attrId,
        value: text,
        sortOrder: existing.first.sortOrder,
        createdAt: existing.first.createdAt,
        updatedAt: nowMs,
      ).toMap());
      await txn.rawUpdate(
        'UPDATE entry_attrs SET attr_key = ?, attr_value = ? '
        'WHERE attr_key = ? AND entry_id IN '
        '(SELECT id FROM entries WHERE $entryWhere)',
        [text, text, oldValue, ...entryArgs],
      );
      await txn.rawUpdate(
        'UPDATE last_used_attrs SET attr_key = ?, attr_value = ? '
        'WHERE attr_key = ? AND (category = ? OR category LIKE ?)',
        [text, text, oldValue, categoryKey, '$categoryKey:%'],
      );
    });
    _attrOptionList = await _attrOptionDao.all();
    await _reloadEntries();
    notifyListeners();
    return null;
  }

  /// 软删除：只从候选里拿掉，历史记录里的这一项原样保留。
  Future<String?> deleteAttrOption({
    required String categoryKey,
    required String attrId,
    required String value,
  }) async {
    if (_isBuiltinOption(categoryKey, attrId, value)) {
      return tr('内置选项不能删除');
    }
    await _attrOptionDao.setDeleted(categoryKey, attrId, value, true);
    _attrOptionList = await _attrOptionDao.all();
    notifyListeners();
    return null;
  }

  // ---- 加号面板排序（全局一份，不分宝宝） ----

  /// 所有可选类别 key：内置顺序 + 用户自定义类别。
  List<String> get allCategoryKeys => [
    ...kCategoryOrder,
    for (final c in _customList) 'custom:${c.id}',
  ];

  List<String> get _manualPickerOrder {
    final raw = _settingMap['pickerOrder'] ?? '';
    if (raw.isEmpty) return const [];
    try {
      final data = jsonDecode(raw);
      if (data is List) {
        return [
          for (final v in data)
            if (v is String && v.isNotEmpty) v,
        ];
      }
    } catch (_) {
      // 坏数据按自动排序处理，不阻塞面板打开。
    }
    return const [];
  }

  bool get hasManualPickerOrder => _manualPickerOrder.isNotEmpty;

  /// 面板顺序：手动顺序优先；未列出的类别（新增内置类别）追加在后面，
  /// 追加段仍按最近使用排序。手动顺序里已被删掉的自定义类别自动跳过。
  List<String> get pickerKeys {
    final all = allCategoryKeys;
    final recent = categoryRecency;
    final base = {for (var i = 0; i < all.length; i++) all[i]: i};
    int compare(String a, String b) {
      final ra = recent[a] ?? 0;
      final rb = recent[b] ?? 0;
      if (ra != rb) return rb.compareTo(ra);
      return (base[a] ?? 0).compareTo(base[b] ?? 0);
    }

    final manual = _manualPickerOrder;
    if (manual.isEmpty) return [...all]..sort(compare);
    final known = all.toSet();
    final listed = <String>[];
    for (final key in manual) {
      if (known.contains(key) && !listed.contains(key)) listed.add(key);
    }
    final unlisted = [
      for (final key in all)
        if (!listed.contains(key)) key,
    ]..sort(compare);
    return [...listed, ...unlisted];
  }

  Future<void> setPickerOrder(List<String> keys) async {
    final known = allCategoryKeys.toSet();
    final clean = <String>[];
    for (final key in keys) {
      if (known.contains(key) && !clean.contains(key)) clean.add(key);
    }
    if (clean.isEmpty) {
      await clearPickerOrder();
      return;
    }
    final raw = jsonEncode(clean);
    _settingMap = {..._settingMap, 'pickerOrder': raw};
    notifyListeners();
    await _settings.put('pickerOrder', raw);
  }

  Future<void> clearPickerOrder() async {
    _settingMap = {..._settingMap}..remove('pickerOrder');
    notifyListeners();
    await _settings.remove('pickerOrder');
  }

  Future<void> setVaxLeadDays(int days) async {
    final value = vaxLeadDaysOf('$days').toString();
    _settingMap = {..._settingMap, 'leadDays': value};
    notifyListeners();
    await _settings.put('leadDays', value);
  }

  Future<void> setVaxOverdueDays(int days) async {
    final value = vaxOverdueDaysOf('$days').toString();
    _settingMap = {..._settingMap, 'vaxOverdueDays': value};
    notifyListeners();
    await _settings.put('vaxOverdueDays', value);
  }

  /// 修改育儿日换日时间（分钟）。历史记录的 day_key 会按新起点整体重算，
  /// 保证今日概览、历史详情、统计、分享与导出看到的是同一天。
  Future<int> changeDayStart(int minutes) async {
    final value = dayStartMinutesOf('$minutes');
    if (value == dayStartMinutes) return 0;
    setDayStartMinutes(value);
    _settingMap = {..._settingMap, 'dayStartMin': '$value'};
    await _settings.put('dayStartMin', '$value');
    final updated = await _recomputeDayKeys();
    await load();
    return updated;
  }

  /// 时长类记录统一以起止时间为唯一事实来源。
  ///
  /// 老版本可能把「时长」输入框里的数值直接落库，与起止时间对不上。
  /// 这里做一次性对账（`spanFix` 标记，只执行一次）：
  /// - 同时有起止时间的记录，按 `(end - start)` 重算 amount 与 duration_min；
  /// - 时间戳、day_key、左右侧秒数一律不动；
  /// - 只有时长、没有起止时间的老记录保持原样（打开编辑时会按记录时刻反推一段）。
  Future<int> _fixSpanDurations({bool force = false}) async {
    if (!force && _settingMap['spanFix'] == '1') return 0;
    final db = _database.db;
    final rows = await db.query(
      'entries',
      columns: ['id', 'start_ts', 'end_ts', 'amount', 'duration_min'],
      where: 'start_ts IS NOT NULL AND end_ts IS NOT NULL',
    );
    final updates = <(String, double, int)>[];
    for (final row in rows) {
      final start = row['start_ts'] as int?;
      final end = row['end_ts'] as int?;
      if (start == null || end == null || end <= start) continue;
      final minutes = ((end - start) / 60000).round();
      if (minutes <= 0) continue;
      final amount = (row['amount'] as num?)?.toDouble() ?? 0;
      if ((amount - minutes).abs() < 0.001 &&
          (row['duration_min'] as int?) == minutes) {
        continue;
      }
      updates.add((row['id'] as String, minutes.toDouble(), minutes));
    }
    if (updates.isNotEmpty) {
      await db.transaction((txn) async {
        for (final (id, amount, minutes) in updates) {
          await txn.update(
            'entries',
            {'amount': amount, 'duration_min': minutes},
            where: 'id = ?',
            whereArgs: [id],
          );
        }
      });
    }
    _settingMap = {..._settingMap, 'spanFix': '1'};
    await _settings.put('spanFix', '1');
    return updates.length;
  }

  Future<int> _recomputeDayKeys() async {
    final db = _database.db;
    final rows = await db.query('entries', columns: ['id', 'ts', 'day_key']);
    final updates = <(String, String)>[];
    for (final row in rows) {
      final ts = (row['ts'] as int?) ?? 0;
      final key = parentingDayKey(DateTime.fromMillisecondsSinceEpoch(ts));
      if (key != row['day_key']) updates.add((row['id'] as String, key));
    }
    if (updates.isEmpty) return 0;
    await db.transaction((txn) async {
      for (final (id, key) in updates) {
        await txn.update(
          'entries',
          {'day_key': key},
          where: 'id = ?',
          whereArgs: [id],
        );
      }
    });
    return updates.length;
  }

  Future<void> load() async {
    try {
      // 头像用同步路径渲染，先把私有目录解析好；测试环境没有 path_provider 时忽略。
      await attachmentStore.base();
    } catch (_) {
      // 头像退回首字，不影响其余数据。
    }
    _settingMap = await _settings.all();
    // 先应用换日偏移：后面所有 day_key / 今日判断都依赖它。
    setDayStartMinutes(dayStartMinutesOf(_settingMap['dayStartMin']));
    await _fixSpanDurations();
    _customList = await _customDao.all();
    _attrOptionList = await _attrOptionDao.all();
    _babyList = await _babies.all();
    await _normalizeUnbornBabies();
    final currentId = _settingMap['currentBabyId'];
    final idx = _babyList.indexWhere((b) => b.id == currentId);
    Baby? current = idx >= 0 ? _babyList[idx] : null;
    current ??= _babyList.isEmpty ? null : _babyList.first;

    _baby = current;
    _familyList = await _familyDao.all();
    _sampleCount = await _countSampleEntries();
    await _reloadEntries();
    _loadedDayKey = todayKey;
    _loaded = true;
    notifyListeners();
  }

  /// 跨过换日时刻后才需要重读：否则界面会继续把昨天的记录当成今天。
  /// 回到前台、或前台每分钟检查一次时调用，平常是零开销的早退。
  Future<void> reloadIfDayChanged() async {
    if (!_loaded) return;
    if (_loadedDayKey == todayKey) return;
    await load();
  }

  /// 成长相册：当前宝宝所有记录里的照片，不参与统计区间。
  Future<List<BabyPhoto>> babyPhotos() async {
    final current = _baby;
    if (current == null) return const [];
    return _attachmentsDao.photosByBaby(current.id);
  }

  /// 导出 / 导入共用一份实现：导入后必须重新 load，界面数字才不会停在旧值。
  BackupService get backup => BackupService(_database.db, attachmentStore);

  Future<ImportReport> importBackup(String text) async {
    final report = await backup.importJson(text, now: now);
    await _refreshAfterImport();
    return report;
  }

  /// 从本地文件导入：支持完整备份（zip，含照片）与纯数据（JSON）。
  Future<ImportReport> importBackupFile(String path) async {
    final report = await backup.importFile(path, now: now);
    await _refreshAfterImport();
    return report;
  }

  /// 导入会带上对方的换日设置；重新加载后再按本机换日重算一次 day_key，
  /// 防止跨设备备份把记录落到错误的育儿日。
  Future<void> _refreshAfterImport() async {
    await load();
    final updated = await _recomputeDayKeys();
    // 备份可能来自旧版本，时长与起止时间对不上的要按同一口径拉齐。
    final spans = await _fixSpanDurations(force: true);
    if (updated > 0 || spans > 0) await load();
  }

  /// 打包完整备份（含照片）时，把临时 zip 直接交给系统分享。
  Future<BundleExport> exportBundle() => backup.exportBundle(now: now);

  /// 新示例用 `sample-` 前缀，旧版开发种子沿用 seed/hist；
  /// 用户真实记录 id 为 `e<微秒时间戳>`，不会被误判为示例。
  static const String _sampleEntryWhere =
      "id LIKE 'sample-%' OR id LIKE 'seed%' OR id LIKE 'hist%'";

  Future<int> _countSampleEntries() async {
    final rows = await _database.db.rawQuery(
      'SELECT COUNT(*) AS c FROM entries WHERE $_sampleEntryWhere',
    );
    return (rows.first['c'] as int?) ?? 0;
  }

  /// 加载一份完整示例数据：没有宝宝时先建一个，再把各类记录铺到当前宝宝上。
  /// 已存在示例数据时先清掉再重建，保证不会叠加；用户自己的记录、档案、
  /// 里程碑、家人与设置都不受影响。
  Future<int> loadSampleData() async {
    if (_babyList.isEmpty) {
      final id = 'baby-${now.microsecondsSinceEpoch}';
      await _babies.insert(
        Baby(
          id: id,
          name: '芽芽',
          gender: '女宝',
          birth: calendarKey(now.subtract(const Duration(days: 250))),
          color: kBabyColors.first,
          sortOrder: 0,
        ),
      );
      await _settings.put('currentBabyId', id);
      _babyList = await _babies.all();
    }
    final target = _baby ?? _babyList.first;
    // 用户自己设的头像不能被示例头像覆盖；清除时也只删示例头像。
    final previousSampleAvatar = setting('sampleAvatar');
    final keepOwnAvatar = target.avatarPath.isNotEmpty &&
        target.avatarPath != previousSampleAvatar;

    // 先清旧示例，再按剩余自定义类别额度决定是否写入示例「拍嗝」类别。
    // 满额（12 个）时不写类别定义，只保留示例条目自带的拍嗝快照名称，绝不挤占或覆盖用户类别。
    await _clearSampleRows();
    final existingCustom = await CustomCategoryDao(_database.db).all();
    final canInsertCustomCategory = existingCustom.length < 12 &&
        !existingCustom.any((c) => c.id == SampleData.customCategoryId);

    final count = await SampleData.apply(
      _database.db,
      now: now,
      babyId: target.id,
      store: attachmentStore,
      operator: defaultOperator.isEmpty ? '妈妈' : defaultOperator,
      insertCustomCategory: canInsertCustomCategory,
    );
    await _ensureFamilyMembers();
    if (!keepOwnAvatar) await _saveSampleAvatar(target);
    await _settings.put('seeded', 'sample');
    await _settings.put('sampleOn', '1');
    await load();
    return count;
  }

  /// 「先不用示例数据」：建一份空白档案，保证记录表单随时可用。
  Future<void> startBlankData() async {
    if (_babyList.isNotEmpty) return;
    final id = 'baby-${now.microsecondsSinceEpoch}';
    await _babies.insert(
      Baby(
        id: id,
        name: '我的宝宝',
        gender: '女宝',
        birth: '',
        color: kBabyColors.first,
        sortOrder: 0,
      ),
    );
    await _settings.put('currentBabyId', id);
    await _ensureFamilyMembers();
    await _settings.put('seeded', 'blank');
    await _settings.put('sampleOn', '0');
    await load();
  }

  Future<void> _ensureFamilyMembers() async {
    if ((await _familyDao.all()).isNotEmpty) return;
    final stamp = now.microsecondsSinceEpoch;
    await _familyDao.insert(
      FamilyMember(id: 'fam-$stamp-1', name: '妈妈', role: '妈妈', share: 50, sortOrder: 0),
    );
    await _familyDao.insert(
      FamilyMember(id: 'fam-$stamp-2', name: '爸爸', role: '爸爸', share: 50, sortOrder: 1),
    );
  }

  Future<void> _saveSampleAvatar(Baby baby) async {
    try {
      final bytes = SampleData.avatarBytes();
      final relative = await attachmentStore.putAvatar(
        bytes: bytes,
        babyId: baby.id,
        now: now,
      );
      await _babies.update(
        Baby(
          id: baby.id,
          name: baby.name,
          gender: baby.gender,
          birth: baby.birth,
          dueDate: baby.dueDate,
          avatarPath: relative,
          color: baby.color,
          sortOrder: baby.sortOrder,
        ),
      );
      await _settings.put('sampleAvatar', relative);
      _settingMap = {..._settingMap, 'sampleAvatar': relative};
    } catch (_) {
      // 没有可写目录时保留首字头像，不影响示例数据本身。
    }
  }

  /// 清除示例数据：只删带标记的记录、里程碑与自定义类别，
  /// 真实记录、宝宝、家人、设置都保留。
  Future<int> clearSampleData() async {
    final removed = await _clearSampleRows();
    await _settings.put('sampleOn', '0');
    await load();
    return removed;
  }

  Future<int> _clearSampleRows() async {
    final db = _database.db;
    // 先记下附件路径：记录删掉后文件就没法反查了。
    final rows = await db.rawQuery(
      'SELECT path, thumb_path FROM attachments WHERE entry_id IN '
      "(SELECT id FROM entries WHERE $_sampleEntryWhere)",
    );
    final files = <String>[
      for (final row in rows)
        for (final key in ['path', 'thumb_path'])
          if (((row[key] as String?) ?? '').isNotEmpty) row[key] as String,
    ];

    var removed = 0;
    await db.transaction((txn) async {
      removed = await txn.delete('entries', where: _sampleEntryWhere);
      await txn.delete(
        'milestones',
        where: "id LIKE 'sample-%' OR id IN ('ms-1','ms-2','ms-3')",
      );
      await txn.delete('custom_categories', where: "id LIKE 'sample-%'");
    });

    for (final file in files) {
      try {
        await attachmentStore.deletePath(file);
      } catch (_) {
        // 文件已不在就跳过。
      }
    }
    await _removeSampleAvatar();
    return removed;
  }

  Future<void> _removeSampleAvatar() async {
    final relative = setting('sampleAvatar');
    if (relative.isEmpty) return;
    // 只有当前头像仍是示例头像时才清空，避免误删用户后来换上的头像。
    for (final baby in _babyList) {
      if (baby.avatarPath != relative) continue;
      await _babies.update(
        Baby(
          id: baby.id,
          name: baby.name,
          gender: baby.gender,
          birth: baby.birth,
          dueDate: baby.dueDate,
          color: baby.color,
          sortOrder: baby.sortOrder,
        ),
      );
    }
    try {
      await attachmentStore.deletePath(relative);
    } catch (_) {
      // 忽略文件删除失败。
    }
    await _settings.put('sampleAvatar', '');
    _settingMap = {..._settingMap, 'sampleAvatar': ''};
  }

  /// 重新读今日 / 近 7 天 / 最新测量 / 总条数。所有写操作之后都走这里，
  /// 保证界面上的数字永远来自数据库，而不是「内存里加一条」。
  Future<void> _reloadEntries() async {
    _dataRev++;
    final current = _baby;
    if (current == null) {
      _todayEntries = const [];
      _todayAround = const [];
      _healthEntries = const [];
      _weekEntries = const [];
      _monthEntries = const [];
      _measureEntries = const [];
      _vaxEntries = const [];
      _toothEntries = const [];
      _milestoneList = const [];
      _latestMeasure = null;
      _totalEntries = 0;
      _lastUsed = const {};
      _lastUsedTs = const {};
      _running = const [];
      return;
    }
    _todayEntries = await _entries.byDay(current.id, todayKey);
    _todayAround = await _entries.byDayKeys(current.id, [
      shiftDayKey(todayKey, -1),
      todayKey,
      shiftDayKey(todayKey, 1),
    ]);
    _healthEntries = await _entries.byCategories(
      current.id,
      kHealthEventCategories,
    );
    _milestoneList = await _milestones.byBaby(current.id);
    _latestMeasure = await _entries.latestByCategory(current.id, 'measure');
    _measureEntries = await _entries.byCategory(current.id, 'measure');
    _vaxEntries = await _entries.byCategory(current.id, 'vax');
    _toothEntries = await _entries.byCategory(current.id, 'tooth');
    _totalEntries = await _entries.count(current.id);
    final from = dayStartOf(shiftDayKey(todayKey, -6));
    final to = dayStartOf(shiftDayKey(todayKey, 1));
    _weekEntries = await _entries.between(
      current.id,
      from.millisecondsSinceEpoch,
      to.millisecondsSinceEpoch,
    );
    final monthFrom = dayStartOf(shiftDayKey(todayKey, -29));
    _monthEntries = await _entries.between(
      current.id,
      monthFrom.millisecondsSinceEpoch,
      to.millisecondsSinceEpoch,
    );
    _lastUsed = await _lastUsedDao.readAll(current.id);
    _lastUsedTs = await _entries.lastTsByKey(current.id);
    // 计时状态全部落在库里：进程被杀、退出重进都从这里恢复。
    _running = await _runningDao.byBaby(current.id);
  }

  Future<void> switchBaby(String id) async {
    if (id == _baby?.id) return;
    await _settings.put('currentBabyId', id);
    _settingMap = {..._settingMap, 'currentBabyId': id};
    await load();
  }

  Future<void> setTheme(String choice) async {
    if (themeChoice == choice) return;
    _settingMap = {..._settingMap, 'theme': choice};
    notifyListeners();
    await _settings.put('theme', choice);
  }

  Future<void> setUnits(String value) async {
    if (units == value) return;
    _settingMap = {..._settingMap, 'units': value};
    notifyListeners();
    await _settings.put('units', value);
  }

  /// 切换首页日期滑动方向，只影响左右滑动；日期条箭头语义不变。
  Future<void> setDateSwipe(String value) async {
    final next = value == 'left' ? 'left' : 'right';
    if (dateSwipe == next) return;
    _settingMap = {..._settingMap, 'dateSwipe': next};
    notifyListeners();
    await _settings.put('dateSwipe', next);
  }

  List<String> get weekDayKeys => recentDayKeys(7, now: now);

  /// 最近 [days] 个育儿日，从旧到新，最后一项是今天。
  List<String> dayKeysOf(int days) => recentDayKeys(days, now: now);

  /// 全库检索：当前宝宝、按筛选条件，结果按时间倒序。
  Future<List<Entry>> searchEntries(EntrySearchFilter filter) async {
    final current = _baby;
    if (current == null) return const [];
    return _entries.search(current.id, filter);
  }

  /// 任意育儿日区间（含起止两天）的记录，自由统计用。
  Future<List<Entry>> entriesBetweenKeys(String fromKey, String toKey) async {
    final current = _baby;
    if (current == null) return const [];
    final from = dayStartOf(fromKey);
    final to = dayStartOf(shiftDayKey(toKey, 1));
    return _entries.between(
      current.id,
      from.millisecondsSinceEpoch,
      to.millisecondsSinceEpoch,
    );
  }

  /// 某指标在区间里的每日值（缺失的日期不出现）。
  ///
  /// 只在数据库里按天聚合出一个小结果集，供长区间的上一周期对比使用，
  /// 不会把区间内的整条记录读进内存。
  Future<Map<String, double>> metricDailyValues(
    String metricKey,
    String fromKey,
    String toKey,
  ) async {
    final current = _baby;
    if (current == null) return const {};
    return _entries.dailyMetricSums(
      babyId: current.id,
      fromKey: fromKey,
      toKey: toKey,
      metricKey: metricKey,
    );
  }

  DayTotals totalsOn(String dayKey) {
    return DayTotals.of(_monthEntries.where((e) => e.dayKey == dayKey));
  }

  Entry? get latestMeasure => _latestMeasure;

  int get totalEntries => _totalEntries;

  List<FamilyMember> get familyMembers => _familyList;

  /// 记录人候选：家庭成员名字；一个都没有时退化为「我」。
  List<String> get operatorOptions {
    final names = _familyList
        .map((m) => m.name)
        .where((n) => n.isNotEmpty)
        .toList();
    return names.isEmpty ? const ['我'] : names;
  }

  /// 默认记录人：设置里的人在列表里才生效，否则取列表第一位。
  String get defaultOperator {
    final saved = setting('defaultOperator');
    final options = operatorOptions;
    if (saved.isNotEmpty && options.contains(saved)) return saved;
    return options.first;
  }

  Future<void> setDefaultOperator(String name) async {
    _settingMap = {..._settingMap, 'defaultOperator': name};
    notifyListeners();
    await _settings.put('defaultOperator', name);
  }

  /// 新增家庭成员。名字必填、去重、最多 8 位；返回错误文案，成功返回 null。
  Future<String?> addFamilyMember(String name, {String role = '家人'}) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return tr('请填写名字');
    if (trimmed.length > 12) return tr('名字最多 12 个字');
    if (_familyList.any((m) => m.name == trimmed)) {
      return tr('已经有「{name}」了', {'name': trimmed});
    }
    if (_familyList.length >= maxFamilyMembers) {
      return tr('最多 {n} 位家庭成员', {'n': maxFamilyMembers});
    }
    await _familyDao.insert(
      FamilyMember(
        id: 'fam-${DateTime.now().microsecondsSinceEpoch}',
        name: trimmed,
        role: role.trim(),
        sortOrder: _familyList.length,
      ),
    );
    _familyList = await _familyDao.all();
    notifyListeners();
    return null;
  }

  /// 删除家庭成员：至少留一位；删的是默认记录人则清空设置；历史记录不动。
  Future<String?> removeFamilyMember(String id) async {
    if (_familyList.length <= 1) return tr('至少保留一位家庭成员');
    final idx = _familyList.indexWhere((m) => m.id == id);
    if (idx < 0) return null;
    final removed = _familyList[idx];
    await _familyDao.delete(id);
    _familyList = await _familyDao.all();
    if (setting('defaultOperator') == removed.name) {
      _settingMap = {..._settingMap, 'defaultOperator': ''};
      await _settings.put('defaultOperator', '');
    }
    notifyListeners();
    return null;
  }

  /// 当前宝宝 + 颜色取色位。出生日期用 yyyy-MM-dd，空串表示未填。
  /// 已出生填 birth（不得晚于今天），未出生只填 dueDate（birth 留空），两者互斥。
  Future<String?> addBaby({
    required String name,
    required String birth,
    String dueDate = '',
    String gender = '女宝',
  }) async {
    final trimmed = name.trim();
    final birthKey = birth.trim();
    final dueKey = dueDate.trim();
    if (trimmed.isEmpty) return tr('请填写宝宝名字');
    if (trimmed.length > 12) return tr('名字最多 12 个字');
    if (_babyList.length >= maxBabies) {
      return tr('最多 {n} 个宝宝档案', {'n': maxBabies});
    }
    final dateErr = _validateBabyDates(birth: birthKey, dueDate: dueKey);
    if (dateErr != null) return dateErr;
    if (_isDuplicateBaby(name: trimmed, birth: birthKey, excludeId: '')) {
      return tr('已存在同名或同出生日期的宝宝档案');
    }
    final id = 'baby-${DateTime.now().microsecondsSinceEpoch}';
    await _babies.insert(
      Baby(
        id: id,
        name: trimmed,
        gender: gender,
        birth: birthKey,
        dueDate: dueKey,
        color: kBabyColors[_babyList.length % kBabyColors.length],
        sortOrder: _babyList.length,
      ),
    );
    // 与旧版一致：新建后自动切到新宝宝。
    await _settings.put('currentBabyId', id);
    _settingMap = {..._settingMap, 'currentBabyId': id};
    await load();
    return null;
  }

  Future<String?> updateBaby(Baby baby) async {
    final trimmed = baby.name.trim();
    if (trimmed.isEmpty) return tr('请填写宝宝名字');
    if (trimmed.length > 12) return tr('名字最多 12 个字');
    final birthKey = baby.birth.trim();
    final dueKey = baby.dueDate.trim();
    final dateErr = _validateBabyDates(birth: birthKey, dueDate: dueKey);
    if (dateErr != null) return dateErr;
    if (_isDuplicateBaby(name: trimmed, birth: birthKey, excludeId: baby.id)) {
      return tr('已存在同名或同出生日期的宝宝档案');
    }
    await _babies.update(
      Baby(
        id: baby.id,
        name: trimmed,
        gender: baby.gender,
        birth: birthKey,
        dueDate: dueKey,
        avatarPath: baby.avatarPath,
        color: baby.color,
        sortOrder: baby.sortOrder,
      ),
    );
    await load();
    return null;
  }

  /// 旧版选预产期会隐式把预产期写进 birth，导致 birth == dueDate 且晚于今天；
  /// 这里自动归位为「未出生」（birth 置空、保留 dueDate），不删除任何档案。
  Future<void> _normalizeUnbornBabies() async {
    final today = DateTime(now.year, now.month, now.day);
    for (var i = 0; i < _babyList.length; i++) {
      final b = _babyList[i];
      if (b.birth.isEmpty || b.birth != b.dueDate) continue;
      final d = DateTime.tryParse(b.birth);
      if (d == null || d.isBefore(today)) continue;
      final fixed = Baby(
        id: b.id,
        name: b.name,
        gender: b.gender,
        birth: '',
        dueDate: b.dueDate,
        avatarPath: b.avatarPath,
        color: b.color,
        sortOrder: b.sortOrder,
      );
      await _babies.update(fixed);
      _babyList[i] = fixed;
    }
  }

  String? _validateBabyDates({required String birth, required String dueDate}) {
    final now = this.now;
    final today = DateTime(now.year, now.month, now.day);
    DateTime? parse(String key) {
      if (key.isEmpty) return null;
      if (!RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(key)) return DateTime(1970);
      return DateTime.tryParse(key);
    }

    final bDate = parse(birth);
    final due = parse(dueDate);
    if ((birth.isNotEmpty && (bDate == null || calendarKey(bDate) != birth)) ||
        (dueDate.isNotEmpty && (due == null || calendarKey(due) != dueDate))) {
      return tr('日期格式不正确');
    }
    if (bDate != null && bDate.isAfter(today)) {
      return tr('出生日期不能晚于今天');
    }
    if (bDate != null && due != null && !due.isBefore(bDate)) {
      return tr('预产期须早于出生日期');
    }
    return null;
  }

  bool _isDuplicateBaby({required String name, required String birth, required String excludeId}) {
    for (final b in _babyList) {
      if (b.id == excludeId) continue;
      if (b.name.trim() == name) return true;
      if (birth.isNotEmpty && b.birth == birth) return true;
    }
    return false;
  }

  /// 保存头像：先写文件再改库，写失败时旧头像原样保留。
  Future<String?> saveBabyAvatar(Baby baby, Uint8List bytes) async {
    try {
      final relative = await attachmentStore.putAvatar(
        bytes: bytes,
        babyId: baby.id,
        now: now,
      );
      await _babies.update(
        Baby(
          id: baby.id,
          name: baby.name,
          gender: baby.gender,
          birth: baby.birth,
          dueDate: baby.dueDate,
          avatarPath: relative,
          color: baby.color,
          sortOrder: baby.sortOrder,
        ),
      );
      if (baby.avatarPath.isNotEmpty) {
        await attachmentStore.deletePath(baby.avatarPath);
      }
      await load();
      return null;
    } catch (_) {
      return tr('头像保存失败，请换一张图片再试');
    }
  }

  Future<void> removeBabyAvatar(Baby baby) async {
    if (baby.avatarPath.isEmpty) return;
    await _babies.update(
      Baby(
        id: baby.id,
        name: baby.name,
        gender: baby.gender,
        birth: baby.birth,
        dueDate: baby.dueDate,
        color: baby.color,
        sortOrder: baby.sortOrder,
      ),
    );
    await attachmentStore.deletePath(baby.avatarPath);
    await load();
  }

  /// 删除宝宝：至少留一个；删当前则切到第一个；关联记录随外键级联删除。
  Future<String?> deleteBaby(String id) async {
    if (_babyList.length <= 1) return tr('至少保留一个宝宝档案');
    final idx = _babyList.indexWhere((b) => b.id == id);
    final removedAvatar = idx >= 0 ? _babyList[idx].avatarPath : '';
    await _babies.delete(id);
    if (removedAvatar.isNotEmpty) {
      await attachmentStore.deletePath(removedAvatar);
    }
    // 记录随外键级联删除，但照片/视频文件不在库里，要整目录清掉。
    await attachmentStore.deleteBabyDir(id);
    if (_baby?.id == id) {
      final next = _babyList.firstWhere((b) => b.id != id);
      await _settings.put('currentBabyId', next.id);
      _settingMap = {..._settingMap, 'currentBabyId': next.id};
    }
    await load();
    return null;
  }

  Baby _requireBaby() {
    final current = _baby;
    if (current == null) throw StateError('还没有宝宝档案');
    return current;
  }

  /// 快记按类别读「上次用的类型」；没有历史时取该类别默认类型。
  EntryType quickTypeFor(CategoryDef def) {
    final plain = _lastUsed[def.key];
    final hit = plain == null ? null : def.byValue(plain.type);
    return hit ?? def.quickType();
  }

  /// 上次记过的类型（不分桶），用于新表单预选类型。
  LastUsed? lastUsedPlain(CategoryDef def) => _lastUsed[def.key];

  /// 上次同类型的用量快照（用于首页提示与表单默认值）。
  LastUsed? lastUsedFor(CategoryDef def, EntryType type) {
    final plain = _lastUsed[def.key];
    final bucket = _lastUsed[lastUsedBucket(def.key, type)];
    if (bucket != null && bucket.type == type.value) return bucket;
    if (plain != null && plain.type == type.value) return plain;
    return null;
  }

  // ---- 奶粉品牌记忆（按宝宝，选填） ----

  /// 上一次给这个宝宝填过的品牌 / 段位；没填过时为空。
  String get formulaBrand => setting('formulaBrand:${_baby?.id ?? ''}');

  String get formulaStage => setting('formulaStage:${_baby?.id ?? ''}');

  /// 保存配方奶记录后调用：用户换成 B 品牌后，之后默认一直用 B。
  Future<void> rememberFormula({String? brand, String? stage}) async {
    final id = _baby?.id;
    if (id == null) return;
    if (brand != null && brand != formulaBrand) {
      await setSetting('formulaBrand:$id', brand);
    }
    if (stage != null && stage != formulaStage) {
      await setSetting('formulaStage:$id', stage);
    }
  }

  /// 生成一个不会与种子数据冲突的记录 id。
  String nextEntryId() {
    _idSeq += 1;
    return 'e${DateTime.now().microsecondsSinceEpoch}$_idSeq';
  }

  /// 按上次用量 / 默认值直接入账。首页快记已改为「点开填表」，
  /// 这里只供通知栏的快记动作使用；写库失败会抛出，调用方负责提示。
  Future<Entry> quickAdd(CategoryDef def) async {
    final current = _baby;
    if (current == null) {
      throw StateError('还没有宝宝档案');
    }
    final type = quickTypeFor(def);
    final entry = buildQuickEntry(
      def: def,
      type: type,
      last: lastUsedFor(def, type),
      babyId: current.id,
      id: nextEntryId(),
      now: now,
      operator: defaultOperator,
      customOptions: {
        for (final group in attrDefsOf(def))
          group.id: customAttrOptions(def.key, group.id),
      },
    );
    await _entries.insert(entry);
    await _remember(def, entry);
    await _reloadEntries();
    notifyListeners();
    return entry;
  }

  Future<List<Attachment>> attachmentsOf(String entryId) =>
      _attachmentsDao.byEntry(entryId);

  /// 表单保存：记录、属性与附件引用同一事务，要么全落盘，要么一条都不落。
  /// 文件写入/引用失败时由调用方负责删除刚写入的文件（回滚，不留孤儿）。
  Future<void> saveEntry(
    Entry entry, {
    bool isNew = true,
    List<Attachment> addAttachments = const [],
    List<Attachment> removeAttachments = const [],
  }) async {
    await _database.db.transaction((txn) async {
      await _entries.save(entry, isNew: isNew, executor: txn);
      await _attachmentsDao.insertAll(addAttachments, executor: txn);
      for (final ref in removeAttachments) {
        await txn.delete(
          'attachments',
          where: 'id = ?',
          whereArgs: [ref.id],
        );
      }
    });
    final def = categoryDefForEntry(entry);
    if (def != null) await _remember(def, entry);
    await _reloadEntries();
    notifyListeners();
  }

  /// 删除记录：先取附件路径，记录确实删掉后再清文件。
  Future<void> deleteEntry(String id) async {
    final refs = await _attachmentsDao.byEntry(id);
    await _entries.delete(id);
    for (final ref in refs) {
      await attachmentStore.deleteRef(ref);
    }
    await _reloadEntries();
    notifyListeners();
  }

  /// 记下 / 修改一条里程碑。沿用现有的里程碑表，
  /// 不新增字段，导出与导入格式保持不变。
  Future<void> saveMilestone({
    String? id,
    required String name,
    bool done = true,
    String date = '',
    String note = '',
  }) async {
    final current = _requireBaby();
    final target = Milestone(
      id: id ?? 'ms-${now.microsecondsSinceEpoch}',
      babyId: current.id,
      name: name,
      done: done,
      date: date,
      note: note,
    );
    await _milestones.upsert(target);
    _milestoneList = await _milestones.byBaby(current.id);
    notifyListeners();
  }

  /// 取消达成：删掉这一条，内置参考项会自动回到「待记录」。
  Future<void> deleteMilestone(String id) async {
    final current = _requireBaby();
    await _milestones.remove(id);
    _milestoneList = await _milestones.byBaby(current.id);
    notifyListeners();
  }

  Future<void> _remember(CategoryDef def, Entry entry) async {
    // 自定义类别记录里存的是类别名（用于历史快照），沿用判断改用定义里的类型。
    final type =
        def.byValue(entry.type) ??
        (def.customId.isEmpty ? null : def.types.first);
    final storedType = type?.value ?? entry.type;
    final attrs = entry.attrs;
    final snapshot = LastUsed(
      type: storedType,
      amount: entry.amount,
      unit: entry.unit,
      attrs: attrs,
    );
    final bucket = lastUsedBucket(def.key, type);
    _lastUsed = {..._lastUsed, def.key: snapshot, bucket: snapshot};
    final babyId = entry.babyId;
    try {
      await _lastUsedDao.write(
        babyId,
        bucket,
        type: storedType,
        amount: entry.amount,
        unit: entry.unit,
        attrs: attrs,
        nowMs: now.millisecondsSinceEpoch,
      );
      await _lastUsedDao.write(
        babyId,
        def.key,
        type: storedType,
        amount: entry.amount,
        unit: entry.unit,
        attrs: attrs,
        nowMs: now.millisecondsSinceEpoch,
      );
    } catch (_) {
      // 「上次用量」只是输入便利，写失败不影响已经落盘的记录。
    }
  }
}
