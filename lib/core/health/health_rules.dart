import '../../data/models/entry.dart';
import '../../l10n/formats.dart';
import '../../l10n/names.dart';
import '../../l10n/tr.dart';
import '../time/day_window.dart';

/// 健康信号：逐项对齐旧版 `js/health-rules.js`（0.7.2）。
/// 只做提示，不做诊断；所有需要就医的文案统一写「建议咨询医生」。
class HealthRules {
  static const int youngMaxDays = 90;

  /// 不同测量部位统一换算成腋温再比较。
  static const Map<String, double> siteAdjustC = {
    '腋温': 0,
    '耳温': -0.3,
    '额温': 0.1,
    '肛温': -0.5,
  };

  static const TempRule youngTemp = TempRule(
    observeC: 37.2,
    consultC: 37.5,
    lowC: 35.5,
  );
  static const TempRule olderTemp = TempRule(
    observeC: 37.5,
    consultC: 38.5,
    lowC: 35.5,
  );

  static const int urineYoung = 6;
  static const int urineOlder = 5;
  static const int urineConsultDeficit = 2;

  static const List<String> stoolConsultAttrs = ['有血丝', '有黏液'];
  static const String stoolLooseAttr = '偏稀';
  static const int stoolObserveCount = 3;

  static const double sleepYoungObserveH = 12;
  static const double sleepYoungConsultH = 10;
  static const double sleepOlderObserveH = 11;
  static const double sleepOlderConsultH = 9;

  static const int vaxOverdueConsultDays = 14;

  static TempRule tempFor(bool young) => young ? youngTemp : olderTemp;
  static double sleepObserveH(bool young) =>
      young ? sleepYoungObserveH : sleepOlderObserveH;
  static double sleepConsultH(bool young) =>
      young ? sleepYoungConsultH : sleepOlderConsultH;
  static int urineFloor(bool young) => young ? urineYoung : urineOlder;
}

class TempRule {
  const TempRule({
    required this.observeC,
    required this.consultC,
    required this.lowC,
  });

  final double observeC;
  final double consultC;
  final double lowC;
}

class HealthSource {
  const HealthSource(this.label, this.note);

  final String label;
  final String note;
}

const List<HealthSource> kHealthSources = [
  HealthSource(
    'AAP · Fever in Babies Under 3 Months',
    '3 月龄以下婴儿发热应尽快由医生评估；腋温 ≥37.5°C 视为发热',
  ),
  HealthSource(
    'AAP · How to Take a Child’s Temperature',
    '不同测量部位读数有偏差，这里统一换算成腋温来比较',
  ),
  HealthSource(
    '中华医学会儿科学分会《儿童发热诊治专家共识（2020）》',
    '腋温 ≥37.5°C 定义为发热（文献，无稳定公开链接）',
  ),
  HealthSource(
    'AAP · How to Know if Your Baby Is Getting Enough Milk',
    '出生一周后每天 6 次以上湿尿裤；这里按经验取了偏保守的提醒数',
  ),
  HealthSource(
    'AASM · Recommended Amount of Sleep for Pediatric Populations (2016)',
    '0–3 月龄 14–17 小时；4–11 月龄 12–16 小时；这里按偏低的两个范围作参考',
  ),
  HealthSource(
    'WHO · Diarrhoea',
    '婴幼儿稀便、脱水与就医信号；稀便的判断界值来自经验',
  ),
  HealthSource(
    '国家卫生健康委《国家免疫规划疫苗儿童免疫程序及说明（2021 年版）》',
    '疫苗应种月龄依据；具体接种以接种门诊安排为准',
  ),
  HealthSource(
    'WHO · Child Growth Standards',
    'P3–P97 参考范围来源；图表用的是近似取整值，只作示意',
  ),
];

class VaxScheduleItem {
  const VaxScheduleItem(this.name, this.dose, this.month);

  final String name;
  final int dose;
  final int month;
}

/// 国家免疫规划（2021 年版）常见程序，只保留 0–24 月龄内项目。
const List<VaxScheduleItem> kVaxSchedule = [
  VaxScheduleItem('乙肝疫苗', 1, 0),
  VaxScheduleItem('卡介苗', 1, 0),
  VaxScheduleItem('乙肝疫苗', 2, 1),
  VaxScheduleItem('脊灰灭活', 1, 2),
  VaxScheduleItem('脊灰灭活', 2, 3),
  VaxScheduleItem('百白破', 1, 3),
  VaxScheduleItem('脊灰减毒', 3, 4),
  VaxScheduleItem('百白破', 2, 4),
  VaxScheduleItem('百白破', 3, 5),
  VaxScheduleItem('乙肝疫苗', 3, 6),
  VaxScheduleItem('A群流脑', 1, 6),
  VaxScheduleItem('麻腮风', 1, 8),
  VaxScheduleItem('乙脑减毒', 1, 8),
  VaxScheduleItem('A群流脑', 2, 9),
  VaxScheduleItem('麻腮风', 2, 18),
  VaxScheduleItem('百白破', 4, 18),
  VaxScheduleItem('甲肝减毒', 1, 18),
  VaxScheduleItem('乙脑减毒', 2, 24),
];

class HealthSignal {
  const HealthSignal({
    required this.kind,
    required this.level,
    required this.title,
    required this.body,
    required this.sourceText,
    required this.ts,
    this.entryId = '',
    this.vaxName = '',
    this.doseNo,
  });

  final String kind;

  /// consult / observe
  final String level;
  final String title;
  final String body;
  final String sourceText;
  final int ts;
  final String entryId;
  final String vaxName;
  final int? doseNo;

  bool get isConsult => level == 'consult';
  String get levelText => isConsult ? tr('建议咨询医生') : tr('观察');
}

class VaxItem {
  const VaxItem({
    required this.name,
    required this.dose,
    required this.due,
    required this.dueDays,
    required this.reminderDate,
    required this.lastDate,
    required this.sourceId,
    required this.status,
    this.date = '',
    this.reason = '',
    this.booked = false,
    this.ts = 0,
  });

  final String name;
  final int dose;
  final String due;
  final int dueDays;
  final String reminderDate;
  final String lastDate;
  final String sourceId;

  /// done / delayed / upcoming
  final String status;
  final String date;
  final String reason;
  final bool booked;
  final int ts;

  String get key => '$name#$dose';

  String get statusText {
    if (status == 'done') return tr('已接种');
    if (status == 'delayed') return tr('已推迟');
    if (booked) return tr('已预约');
    if (dueDays < 0) return trn(-dueDays, '已逾期 1 天', '已逾期 {n} 天');
    if (dueDays == 0) return tr('今天');
    return trn(dueDays, '还剩 1 天', '还剩 {n} 天');
  }
}

class VaxPlan {
  const VaxPlan({
    required this.items,
    required this.done,
    required this.delayed,
    required this.booked,
    required this.overdue,
    required this.upcoming,
    this.next,
  });

  final List<VaxItem> items;
  final List<VaxItem> done;
  final List<VaxItem> delayed;
  final List<VaxItem> booked;
  final List<VaxItem> overdue;
  final List<VaxItem> upcoming;
  final VaxItem? next;
}

class HealthResult {
  const HealthResult({
    required this.hasData,
    required this.signals,
    required this.plan,
    required this.young,
    required this.ageKnown,
    required this.checkedTemp,
    required this.checkedDiaper,
    required this.checkedPoop,
    required this.checkedSleepH,
  });

  final bool hasData;
  final List<HealthSignal> signals;
  final VaxPlan plan;
  final bool young;

  /// 是否填了出生日期。没填时无法判断年龄段，体温 / 尿量 / 睡眠的
  /// 年龄阈值与疫苗计划都不参与判断，界面给中性提示。
  final bool ageKnown;
  final int checkedTemp;
  final int checkedDiaper;
  final int checkedPoop;
  final double checkedSleepH;

  String get checkedText => tr(
    '已检查：体温 {t} 次 · 尿裤 {d} 次 · 大便 {p} 次 · 睡眠 {s} 小时',
    {
      't': checkedTemp,
      'd': checkedDiaper,
      'p': checkedPoop,
      's': checkedSleepH.toStringAsFixed(1),
    },
  );
}

int vaxLeadDaysOf(String raw) {
  final v = int.tryParse(raw);
  return v == 1 || v == 3 || v == 7 ? v! : 3;
}

int vaxOverdueDaysOf(String raw) {
  final v = int.tryParse(raw);
  return v != null && v >= 3 && v <= 30 ? v : 14;
}

String shortDate(String key) {
  final parts = key.split('-');
  if (parts.length != 3) return '—';
  return '${int.tryParse(parts[1]) ?? parts[1]}/${parts[2]}';
}

String _keyOfDate(DateTime d) => calendarKey(d);

DateTime _addMonths(DateTime date, int months) {
  final first = DateTime(date.year, date.month + months, 1);
  final daysInMonth = DateTime(first.year, first.month + 1, 0).day;
  final day = date.day < daysInMonth ? date.day : daysInMonth;
  return DateTime(first.year, first.month, day);
}

DateTime _birthDateOf(String birth, DateTime now) {
  final parsed = parseDayKey(birth);
  if (parsed != null) return parsed;
  return DateTime(now.year, now.month, now.day - ageDaysOf(birth, now: now));
}

/// 展示用属性文案：内置选项跟随语言，自定义选项原样。
String _attrDisplay(Entry e) =>
    e.attrs.values.map(displayAttr).join(' · ');

bool _hasLoose(Entry e) => e.attrs.keys.contains(HealthRules.stoolLooseAttr) ||
    e.attrs.values.any((v) => v.contains(HealthRules.stoolLooseAttr));

bool _hasAbnormal(Entry e) => HealthRules.stoolConsultAttrs.any(
      (a) => e.attrs.keys.contains(a) || e.attrs.values.any((v) => v.contains(a)),
    );

VaxPlan buildVaxPlan({
  required String birth,
  required List<Entry> vaxEntries,
  required DateTime now,
  int leadDays = 3,
}) {
  final birthDate = _birthDateOf(birth, now);
  final entries = vaxEntries
      .where((e) => e.category == 'vax' && e.vaxName.isNotEmpty)
      .toList()
    ..sort((a, b) => a.ts.compareTo(b.ts));
  final byName = <String, List<Entry>>{};
  for (final e in entries) {
    byName.putIfAbsent(e.vaxName, () => <Entry>[]).add(e);
  }
  final today = DateTime(now.year, now.month, now.day);
  final maxDose = <String, int>{};
  for (final it in kVaxSchedule) {
    final prev = maxDose[it.name] ?? 0;
    maxDose[it.name] = prev > it.dose ? prev : it.dose;
  }

  String lastDateOf(List<Entry> list) {
    if (list.isEmpty) return '';
    return shortDate(_keyOfDate(
      DateTime.fromMillisecondsSinceEpoch(list.last.ts),
    ));
  }

  final items = <VaxItem>[];
  for (final it in kVaxSchedule) {
    final dueDate = _addMonths(birthDate, it.month);
    final due = _keyOfDate(dueDate);
    final dueDays =
        (dueDate.difference(today).inMilliseconds / 86400000).round();
    final reminder =
        _keyOfDate(dueDate.subtract(Duration(days: leadDays)));
    final list = byName[it.name] ?? const <Entry>[];
    final doneList = list.where((e) => e.type == '已接种').toList();
    final delayedList = list.where((e) => e.type == '已推迟').toList();
    final bookedList = list.where((e) => e.type == '已预约').toList();
    final recordList = list.where((e) => e.type != '已预约').toList();
    final maxDoseOfName = maxDose[it.name] ?? it.dose;
    final doneCount =
        doneList.length < maxDoseOfName ? doneList.length : maxDoseOfName;

    final base = (
      due: due,
      dueDays: dueDays,
      reminderDate: reminder,
      lastDate: lastDateOf(recordList),
      sourceId: list.isEmpty ? '' : list.last.id,
    );

    if (it.dose <= doneCount) {
      final doneEntry = doneList[it.dose - 1];
      items.add(VaxItem(
        name: it.name,
        dose: it.dose,
        due: base.due,
        dueDays: base.dueDays,
        reminderDate: base.reminderDate,
        lastDate: base.lastDate,
        sourceId: base.sourceId,
        status: 'done',
        date: shortDate(_keyOfDate(
          DateTime.fromMillisecondsSinceEpoch(doneEntry.ts),
        )),
        ts: doneEntry.ts,
      ));
      continue;
    }

    final isNext = it.dose == doneCount + 1;
    if (isNext && delayedList.isNotEmpty) {
      final delayed = delayedList.last;
      items.add(VaxItem(
        name: it.name,
        dose: it.dose,
        due: base.due,
        dueDays: base.dueDays,
        reminderDate: base.reminderDate,
        lastDate: base.lastDate,
        sourceId: delayed.id,
        status: 'delayed',
        reason: _attrDisplay(delayed).isEmpty
            ? tr('已推迟')
            : _attrDisplay(delayed),
      ));
      continue;
    }
    if (isNext && bookedList.isNotEmpty) {
      final booked = bookedList.last;
      items.add(VaxItem(
        name: it.name,
        dose: it.dose,
        due: base.due,
        dueDays: base.dueDays,
        reminderDate: base.reminderDate,
        lastDate: base.lastDate,
        status: 'upcoming',
        booked: true,
        sourceId: booked.id,
        date: shortDate(_keyOfDate(
          DateTime.fromMillisecondsSinceEpoch(booked.ts),
        )),
      ));
      continue;
    }
    items.add(VaxItem(
      name: it.name,
      dose: it.dose,
      due: base.due,
      dueDays: base.dueDays,
      reminderDate: base.reminderDate,
      lastDate: base.lastDate,
      sourceId: '',
      status: 'upcoming',
    ));
  }

  final upcomingAll = items.where((x) => x.status == 'upcoming').toList();
  final booked = upcomingAll.where((x) => x.booked).toList()
    ..sort((a, b) => a.dueDays.compareTo(b.dueDays));
  final due = upcomingAll.where((x) => !x.booked).toList();
  final overdue = due.where((x) => x.dueDays < 0).toList()
    ..sort((a, b) => a.dueDays.compareTo(b.dueDays));
  final upcoming = due.where((x) => x.dueDays >= 0).toList()
    ..sort((a, b) => a.dueDays.compareTo(b.dueDays));
  final done = items.where((x) => x.status == 'done').toList()
    ..sort((a, b) => b.ts.compareTo(a.ts));

  return VaxPlan(
    items: items,
    done: done,
    delayed: items.where((x) => x.status == 'delayed').toList(),
    booked: booked,
    overdue: overdue,
    upcoming: upcoming,
    next: upcoming.isEmpty ? null : upcoming.first,
  );
}

HealthResult evaluateHealth({
  required List<Entry> todayEntries,
  required List<Entry> vaxEntries,
  required String birth,
  required int ageDays,
  required DateTime now,
  required int leadDays,
  required int overdueDays,
}) {
  final young = ageDays < HealthRules.youngMaxDays;
  // 没填出生日期时不落默认婴儿档：年龄相关阈值与疫苗计划都不判断。
  final birthDate = DateTime.tryParse(birth.trim());
  final today = DateTime(now.year, now.month, now.day);
  final ageKnown = birthDate != null && !birthDate.isAfter(today);
  final tempRule = HealthRules.tempFor(young);
  final sleepObserve = HealthRules.sleepObserveH(young);
  final sleepConsult = HealthRules.sleepConsultH(young);
  final signals = <HealthSignal>[];

  final tempEntries = todayEntries.where((e) => e.category == 'temp').toList()
    ..sort((a, b) => b.ts.compareTo(a.ts));
  final poops = todayEntries
      .where((e) =>
          e.category == 'diaper' &&
          (e.type == '拉屎' || e.type == '混合'))
      .toList()
    ..sort((a, b) => b.ts.compareTo(a.ts));
  final loose = poops.where(_hasLoose).toList();
  final abnormalStool = poops.where(_hasAbnormal).toList();
  final diaperEntries = todayEntries.where((e) => e.category == 'diaper').toList()
    ..sort((a, b) => b.ts.compareTo(a.ts));
  final sleepEntries = todayEntries.where((e) => e.category == 'sleep').toList()
    ..sort((a, b) => b.ts.compareTo(a.ts));

  final sleepMin = todayEntries
      .where((e) => e.category == 'sleep')
      .where((e) => e.typeKind != 'wake' && e.typeKind != 'awake')
      .fold<int>(
        0,
        (sum, e) => sum +
            ((e.durationMin != null && e.durationMin! > 0)
                ? e.durationMin!
                : e.amount.round()),
      );
  final sleepH = sleepMin / 60;

  String sourceOf(Entry e, String what) => tr('来源：{clock} {what}', {
        'clock': clockOf(DateTime.fromMillisecondsSinceEpoch(e.ts)),
        'what': what,
      });

  if (ageKnown && tempEntries.isNotEmpty) {
    final e = tempEntries.first;
    final adjust = HealthRules.siteAdjustC[e.type] ?? 0;
    final eq = ((e.amount + adjust) * 10).round() / 10;
    final shown = e.amount.toStringAsFixed(1);
    final ageLabel = young ? fmtMonthRange(0, 3) : tr('3 月龄以上');
    String level = '';
    String title = '';
    String body = '';
    if (eq >= tempRule.consultC) {
      level = 'consult';
      title = tr('体温偏高，建议咨询医生');
      body = tr(
        young
            ? '{age}体温换算成腋温约 {eq}°C，达到 {consult}°C。'
                '建议咨询医生，3 月龄以下发热应尽快评估。'
            : '{age}体温换算成腋温约 {eq}°C，达到 {consult}°C。'
                '建议咨询医生；若精神反应差、拒奶或呼吸急促请尽快就医。',
        {
          'age': ageLabel,
          'eq': eq.toStringAsFixed(1),
          'consult': tempRule.consultC.toStringAsFixed(1),
        },
      );
    } else if (eq >= tempRule.observeC) {
      level = 'observe';
      title = tr('体温偏高，建议观察');
      body = tr(
        '{age}体温换算成腋温约 {eq}°C，高于 {observe}°C 的留意值。'
        '建议复测并观察精神状态、吃奶与尿量；持续升高请咨询医生。',
        {
          'age': ageLabel,
          'eq': eq.toStringAsFixed(1),
          'observe': tempRule.observeC.toStringAsFixed(1),
        },
      );
    } else if (eq <= tempRule.lowC) {
      level = 'consult';
      title = tr('体温偏低');
      body = tr(
        '体温换算成腋温约 {eq}°C，低于 {low}°C。注意保暖并复测；'
        '若伴随反应差或拒奶，建议咨询医生。',
        {
          'eq': eq.toStringAsFixed(1),
          'low': tempRule.lowC.toStringAsFixed(1),
        },
      );
    }
    if (level.isNotEmpty) {
      signals.add(HealthSignal(
        kind: 'temp',
        level: level,
        title: title,
        body: body,
        entryId: e.id,
        sourceText: '${sourceOf(e, displayType(e.type))} $shown °C',
        ts: e.ts,
      ));
    }
  }

  if (abnormalStool.isNotEmpty) {
    final e = abnormalStool.first;
    final attr = _attrDisplay(e);
    signals.add(HealthSignal(
      kind: 'stool',
      level: 'consult',
      title: tr('大便性状需要关注'),
      body: tr(
        '记录出现「{attr}」。建议保留尿裤并咨询医生；'
        '若伴随发热、频繁呕吐或精神差，请尽快就医。',
        {'attr': attr},
      ),
      entryId: e.id,
      sourceText: sourceOf(
        e,
        tr('大便 {text}', {
          'text': attr.isEmpty ? displayType(e.type) : attr,
        }),
      ),
      ts: e.ts,
    ));
  } else if (loose.length >= HealthRules.stoolObserveCount) {
    final e = loose.first;
    final attr = _attrDisplay(e);
    signals.add(HealthSignal(
      kind: 'stool',
      level: 'observe',
      title: tr('稀便次数偏多'),
      body: tr(
        '今天已记录 {n} 次偏稀大便（留意值 {threshold} 次）。'
        '建议留意尿量与精神状态，必要时咨询医生。',
        {'n': loose.length, 'threshold': HealthRules.stoolObserveCount},
      ),
      entryId: e.id,
      sourceText: sourceOf(
        e,
        tr('大便 {text}', {
          'text': attr.isEmpty ? displayType(e.type) : attr,
        }),
      ),
      ts: e.ts,
    ));
  }

  final diaper = diaperEntries.length;
  // 尿量看「湿」尿裤：干爽、只有大便的记录不能抵掉尿湿次数，
  // 否则会把尿量偏少误判为正常。
  final wetDiapers = diaperEntries
      .where((e) => e.typeKind == 'pee' || e.typeKind == 'mixed')
      .toList();
  final wet = wetDiapers.length;
  if (ageKnown && diaper > 0) {
    final floor = HealthRules.urineFloor(young);
    final deficit = floor - wet;
    if (deficit >= 1) {
      final level =
          deficit >= HealthRules.urineConsultDeficit ? 'consult' : 'observe';
      final lastDiaper = wetDiapers.isEmpty ? diaperEntries.first : wetDiapers.first;
      signals.add(HealthSignal(
        kind: 'urine',
        level: level,
        title: level == 'consult' ? tr('尿量可能偏少') : tr('尿裤次数偏少'),
        body: tr(
          '今天记录到 {wet} 次尿湿（尿尿或混合），少于{age}参考的 {floor} 次。'
          '建议增加喂养并观察尿液颜色；'
          '若尿量持续偏少或精神差，建议咨询医生。',
          {
            'wet': wet,
            'age': young ? fmtMonthRange(0, 3) : tr('3 月龄以上'),
            'floor': floor,
          },
        ),
        entryId: lastDiaper.id,
        sourceText: sourceOf(
          lastDiaper,
          tr('换尿裤 {type}', {'type': displayType(lastDiaper.type)}),
        ),
        ts: lastDiaper.ts,
      ));
    }
  }

  if (ageKnown && sleepH > 0) {
    final lastSleep = sleepEntries.isEmpty ? null : sleepEntries.first;
    final entryId = lastSleep?.id ?? '';
    final ageLabel = young ? fmtMonthRange(0, 3) : tr('3 月龄以上');
    final source = lastSleep == null
        ? tr('来源：今日睡眠记录')
        : sourceOf(
            lastSleep,
            tr('睡眠 {type}', {'type': displayType(lastSleep.type)}),
          );
    if (sleepH < sleepConsult) {
      signals.add(HealthSignal(
        kind: 'sleep',
        level: 'consult',
        title: tr('睡眠时长明显偏少'),
        body: tr(
          '今天累计睡眠 {h} 小时，低于{age}提示线 {limit} 小时。'
          '可先排查环境与喂养；持续偏少建议咨询医生。',
          {
            'h': sleepH.toStringAsFixed(1),
            'age': ageLabel,
            'limit': sleepConsult,
          },
        ),
        entryId: entryId,
        sourceText: source,
        ts: lastSleep?.ts ?? now.millisecondsSinceEpoch,
      ));
    } else if (sleepH < sleepObserve) {
      signals.add(HealthSignal(
        kind: 'sleep',
        level: 'observe',
        title: tr('睡眠时长偏少'),
        body: tr(
          '今天累计睡眠 {h} 小时，低于{age}留意值 {limit} 小时。'
          '建议观察接下来 24 小时的补觉情况。',
          {
            'h': sleepH.toStringAsFixed(1),
            'age': ageLabel,
            'limit': sleepObserve,
          },
        ),
        entryId: entryId,
        sourceText: source,
        ts: lastSleep?.ts ?? now.millisecondsSinceEpoch,
      ));
    }
  }

  final hasData = tempEntries.isNotEmpty || diaper > 0 || sleepH > 0;
  final plan = buildVaxPlan(
    birth: birth,
    vaxEntries: vaxEntries,
    now: now,
    leadDays: leadDays,
  );

  if (ageKnown && hasData && plan.next != null && plan.next!.dueDays <= leadDays) {
    final item = plan.next!;
    final overdue = item.dueDays < 0;
    final level =
        overdue && -item.dueDays > overdueDays ? 'consult' : 'observe';
    final name = displayVax(item.name);
    signals.add(HealthSignal(
      kind: 'vax',
      level: level,
      title: overdue ? tr('疫苗已过应种日') : tr('疫苗进入提醒期'),
      body: overdue
          ? tr(
              '{name} 第 {dose} 剂，应种日 {due}，已逾期 {n} 天。'
              '若已在其他门诊接种，请补记一条；具体安排请咨询接种门诊。',
              {
                'name': name,
                'dose': item.dose,
                'due': shortDate(item.due),
                'n': -item.dueDays,
              },
            )
          : tr(
              '{name} 第 {dose} 剂，应种日 {due}，提醒日 {reminder}。'
              '若已在其他门诊接种，请补记一条；具体安排请咨询接种门诊。',
              {
                'name': name,
                'dose': item.dose,
                'due': shortDate(item.due),
                'reminder': shortDate(item.reminderDate),
              },
            ),
      vaxName: item.name,
      doseNo: item.dose,
      entryId: item.sourceId,
      sourceText: item.sourceId.isNotEmpty
          ? tr('来源：{name} 接种记录', {'name': name})
          : tr('来源：疫苗计划（按出生日期推算）'),
      ts: now.millisecondsSinceEpoch,
    ));
  }

  signals.sort((a, b) {
    final rank = (b.isConsult ? 2 : 1) - (a.isConsult ? 2 : 1);
    return rank != 0 ? rank : b.ts.compareTo(a.ts);
  });

  return HealthResult(
    hasData: hasData,
    signals: signals,
    plan: plan,
    young: young,
    ageKnown: ageKnown,
    checkedTemp: tempEntries.length,
    checkedDiaper: diaper,
    checkedPoop: poops.length,
    checkedSleepH: sleepH,
  );
}
