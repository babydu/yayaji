import 'package:flutter/material.dart';

import '../../core/health/health_rules.dart';
import '../../core/format/entry_text.dart';
import '../../core/theme/tokens.dart';
import '../../core/theme/yaya_theme.dart';
import '../../core/time/day_window.dart';
import '../../data/models/entry.dart';
import '../../l10n/formats.dart';
import '../../l10n/names.dart';
import '../../l10n/tr.dart';
import '../../state/app_scope.dart';
import '../../widgets/m_card.dart';
import '../../widgets/m_note.dart';
import '../../widgets/m_toast.dart';
import '../record/category_picker.dart';
import '../record/record_sheet.dart';
import 'health_events_card.dart';

class HealthPage extends StatelessWidget {
  const HealthPage({super.key});

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final t = context.tokens;
    final health = evaluateHealth(
      todayEntries: state.todayEntries,
      vaxEntries: state.vaxEntries,
      birth: state.baby?.birth ?? '',
      ageDays: state.ageDays,
      now: state.now,
      leadDays: state.vaxLeadDays,
      overdueDays: state.vaxOverdueDays,
    );
    final birthFilled = (state.baby?.birth ?? '').isNotEmpty;

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(13, 13, 13, 56),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          MCard(
            title: tr('健康信号'),
            meta: birthFilled
                ? tr('{age} · {band}', {
                    'age': state.ageLabel,
                    'band': health.young
                        ? fmtMonthRange(0, 3)
                        : tr('3 月龄以上'),
                  })
                : state.ageLabel,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (!health.hasData)
                  _EmptyState(
                    onRecord: () async {
                      await openCategoryPicker(context);
                    },
                  )
                else ...[
                  if (!birthFilled)
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: t.accentSoft,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            tr('还没填出生日期'),
                            style: YayaText.body(t, 13,
                                weight: FontWeight.w600),
                          ),
                          const SizedBox(height: 5),
                          Text(
                            tr(
                              '体温、尿量与睡眠的阈值会随月龄不同，补上出生日期后'
                              '才能按年龄段提示；补全前不做婴儿档的默认判断。'
                              '大便性状不受月龄影响，仍会照常提示。'
                              '可以在「我的 → 宝宝档案」里补上。',
                            ),
                            style: YayaText.body(t, 11.5,
                                color: t.muted, height: 1.5),
                          ),
                        ],
                      ),
                    )
                  else if (health.signals.isEmpty)
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: t.accentSoft,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(tr('今天没有触发提醒'),
                              style: YayaText.body(t, 13,
                                  weight: FontWeight.w600)),
                          const SizedBox(height: 5),
                          Text(
                            tr(
                              '{checked}。不出现提醒不代表绝对健康，'
                              '宝宝状态以现场观察和医生判断为准。',
                              {'checked': health.checkedText},
                            ),
                            style: YayaText.body(t, 11.5,
                                color: t.muted, height: 1.5),
                          ),
                        ],
                      ),
                    )
                  else
                    for (var i = 0; i < health.signals.length; i++)
                      _SignalRow(
                        signal: health.signals[i],
                        showDivider: i > 0,
                        onTap: () =>
                            _openSignal(context, health.signals[i]),
                      ),
                  if (health.signals.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Text(
                      health.checkedText,
                      style:
                          YayaText.body(t, 11, color: t.muted, height: 1.45),
                    ),
                  ],
                ],
                const SizedBox(height: 4),
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton(
                    onPressed: () => _showRules(context),
                    child: Text(tr('判断标准与依据')),
                  ),
                ),
              ],
            ),
          ),
          Gap.v9,
          MCard(
            title: tr('疫苗计划'),
            meta: birthFilled
                ? tr(
                    '已接种 {done} · 已预约 {booked} · 待接种 {upcoming} · 已逾期 {overdue}',
                    {
                      'done': health.plan.done.length,
                      'booked': health.plan.booked.length,
                      'upcoming': health.plan.upcoming.length,
                      'overdue': health.plan.overdue.length,
                    },
                  )
                : tr('等待出生日期'),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (!birthFilled)
                  Text(
                    tr(
                      '出生日期还没填，填好后才能按应种月龄推算疫苗计划。'
                      '可以在「我的 → 宝宝档案」里补上。',
                    ),
                    style: YayaText.body(t, 12, color: t.muted, height: 1.5),
                  )
                else ...[
                  if (health.plan.booked.isNotEmpty)
                    _VaxGroup(
                      title: tr('已预约'),
                      items: health.plan.booked,
                      onTap: (item) => _openVax(context, item),
                    ),
                  if (health.plan.overdue.isNotEmpty)
                    _VaxGroup(
                      title: tr('已逾期'),
                      items: health.plan.overdue,
                      onTap: (item) => _openVax(context, item),
                    ),
                  if (health.plan.upcoming.isNotEmpty)
                    _VaxGroup(
                      title: tr('待接种'),
                      items: health.plan.upcoming,
                      onTap: (item) => _openVax(context, item),
                    ),
                  if (health.plan.delayed.isNotEmpty)
                    _VaxGroup(
                      title: tr('已推迟'),
                      items: health.plan.delayed,
                      onTap: (item) => _openVax(context, item),
                    ),
                  if (health.plan.done.isNotEmpty)
                    _VaxGroup(
                      title: tr('已接种'),
                      items: health.plan.done,
                      onTap: (item) => _openVax(context, item),
                    ),
                  const SizedBox(height: 8),
                  MNote(
                    tr(
                      '建议提前 {lead} 天安排；逾期超过 '
                      '{over} 天会升级为「建议咨询医生」。'
                      '疫苗提醒只按出生日期推算，不替代接种门诊的安排。',
                      {
                        'lead': state.vaxLeadDays,
                        'over': state.vaxOverdueDays,
                      },
                    ),
                    hintId: 'health.vax',
                  ),
                ],
              ],
            ),
          ),
          Gap.v9,
          const _VisitCard(),
          Gap.v9,
          const HealthEventsCard(),
        ],
      ),
    );
  }

  Future<void> _openSignal(BuildContext context, HealthSignal signal) async {
    final state = AppScope.of(context);
    bool? saved;
    if (signal.vaxName.isNotEmpty) {
      saved = await openRecordSheet(
        context,
        category: 'vax',
        vaxName: signal.vaxName,
        vaxDose: signal.doseNo,
      );
    } else if (signal.entryId.isNotEmpty) {
      final entry = state.entryById(signal.entryId);
      if (entry != null) {
        saved = await openRecordSheet(
          context,
          category: entry.category,
          entry: entry,
        );
      } else {
        saved = await openRecordSheet(
          context,
          category: signal.kind == 'urine' ? 'diaper' : signal.kind,
        );
      }
    } else {
      saved = await openRecordSheet(
        context,
        category: signal.kind == 'urine' ? 'diaper' : signal.kind,
      );
    }
    if (saved == true && context.mounted) {
      showToast(context, tr('已保存记录'));
    }
  }

  Future<void> _openVax(BuildContext context, VaxItem item) async {
    final state = AppScope.of(context);
    final entry =
        item.sourceId.isEmpty ? null : state.entryById(item.sourceId);
    final saved = entry != null
        ? await openRecordSheet(
            context,
            category: 'vax',
            entry: entry,
          )
        : await openRecordSheet(
            context,
            category: 'vax',
            vaxName: item.name,
            vaxDose: item.dose,
          );
    if (saved == true && context.mounted) {
      showToast(context, tr('已保存记录'));
    }
  }

  void _showRules(BuildContext context) {
    final t = context.tokens;
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(tr('判断标准与依据')),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              _rulesSection(t, tr('体温'), [
                tr('0–3 月龄：37.2°C 起留意，37.5°C 起建议咨询医生，低于 35.5°C 也要关注。'),
                tr('3 月龄以上：37.5°C 起留意，38.5°C 起建议咨询医生。'),
                tr('耳温减 0.3°C、额温加 0.1°C、肛温减 0.5°C 后，统一按腋温比较。'),
              ]),
              _rulesSection(t, tr('尿裤与大便'), [
                tr('0–3 月龄每天少于 6 次尿裤、3 月龄以上少于 5 次会提示；'
                    '比参考少 2 次及以上升级为建议咨询医生。'),
                tr('一天 3 次及以上「偏稀」大便提示观察；出现「有血丝」或「有黏液」直接建议咨询医生。'),
              ]),
              _rulesSection(t, tr('睡眠'), [
                tr('0–3 月龄：低于 12 小时留意，低于 10 小时建议咨询医生。'),
                tr('3 月龄以上：低于 11 小时留意，低于 9 小时建议咨询医生。'),
              ]),
              _rulesSection(t, tr('疫苗'), [
                tr('按国家免疫规划常见程序与出生日期推算应种日。'),
                tr('提前 1 / 3 / 7 天进入提醒期；已推迟记录会标注原因。'),
                tr('超过设定的逾期天数会升级为建议咨询医生，具体安排以接种门诊为准。'),
              ]),
              _rulesSection(t, tr('出牙'), [
                tr('出牙是正常发育，不是异常信号，所以这里不会因为它给提醒。'),
                tr('第一颗牙大多在 4–10 个月之间出，一岁半还没有出牙建议看儿保医生；'
                    '出牙时间与顺序可以在「成长 → 出牙」里记。'),
                tr('出牙期流口水、爱咬东西、轻微烦躁都常见；如果发热到 38°C 以上，按体温那条判断。'),
              ]),
              const SizedBox(height: 4),
              Text(tr('数据来源'),
                  style: YayaText.body(t, 12, weight: FontWeight.w600)),
              const SizedBox(height: 4),
              for (final s in kHealthSources)
                Padding(
                  padding: const EdgeInsets.only(bottom: 5),
                  child: Text(
                    tr('· {label}：{note}', {
                      'label': s.label,
                      'note': tr(s.note),
                    }),
                    style: YayaText.body(t, 11, color: t.muted, height: 1.45),
                  ),
                ),
              const SizedBox(height: 2),
              Text(
                tr('这些提示只根据本机记录做粗略提醒，不构成诊断，也不能替代医生。'),
                style: YayaText.body(t, 11, color: t.muted, height: 1.45),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text(tr('知道了')),
          ),
        ],
      ),
    );
  }

  Widget _rulesSection(AppTokens t, String title, List<String> lines) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: YayaText.body(t, 12, weight: FontWeight.w600)),
          const SizedBox(height: 3),
          for (final line in lines)
            Padding(
              padding: const EdgeInsets.only(bottom: 2),
              child: Text(
                '· $line',
                style: YayaText.body(t, 11, color: t.muted, height: 1.45),
              ),
            ),
        ],
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({required this.onRecord});

  final VoidCallback onRecord;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          tr(
            '今天还没有体温、尿裤或睡眠记录，暂时无从判断。'
            '补一条体温或尿裤后，这里会自动给出提示。',
          ),
          style: YayaText.body(t, 12, color: t.muted, height: 1.5),
        ),
        const SizedBox(height: 10),
        OutlinedButton(onPressed: onRecord, child: Text(tr('去记一条'))),
      ],
    );
  }
}

class _SignalRow extends StatelessWidget {
  const _SignalRow({
    required this.signal,
    required this.showDivider,
    required this.onTap,
  });

  final HealthSignal signal;
  final bool showDivider;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final color = signal.isConsult ? t.alert : t.sun;
    final fill = signal.isConsult
        ? t.alert.withValues(alpha: t.isDark ? 0.20 : 0.10)
        : t.sun.withValues(alpha: t.isDark ? 0.20 : 0.10);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
          border: showDivider ? Border(top: BorderSide(color: t.border)) : null,
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 3,
              height: 40,
              margin: const EdgeInsets.only(right: 9, top: 1),
              decoration: BoxDecoration(
                color: color,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        signal.title,
                        style: YayaText.body(t, 13, weight: FontWeight.w600),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: fill,
                          borderRadius: BorderRadius.circular(5),
                        ),
                        child: Text(
                          signal.levelText,
                          style: YayaText.body(t, 10, color: color),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    signal.body,
                    style: YayaText.body(t, 11.5, height: 1.5),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    signal.sourceText,
                    style: YayaText.mono(t, 10, color: t.muted),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 6),
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Icon(Icons.chevron_right, size: 18, color: t.muted),
            ),
          ],
        ),
      ),
    );
  }
}

class _VaxGroup extends StatelessWidget {
  const _VaxGroup({
    required this.title,
    required this.items,
    required this.onTap,
  });

  final String title;
  final List<VaxItem> items;
  final void Function(VaxItem) onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final shown = items.take(4).toList();
    return Padding(
      padding: const EdgeInsets.only(bottom: 9),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            '$title · ${items.length}',
            style: YayaText.body(t, 11, color: t.muted),
          ),
          for (var i = 0; i < shown.length; i++)
            InkWell(
              onTap: () => onTap(shown[i]),
              borderRadius: BorderRadius.circular(8),
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 7),
                decoration: BoxDecoration(
                  border: i == 0
                      ? null
                      : Border(top: BorderSide(color: t.border)),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            tr('{name} 第 {dose} 剂', {
                              'name': displayVax(shown[i].name),
                              'dose': shown[i].dose,
                            }),
                            style: YayaText.body(t, 12,
                                weight: FontWeight.w600),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${tr('应种 {due}', {'due': shortDate(shown[i].due)})}'
                            '${shown[i].lastDate.isNotEmpty ? tr(' · 上次 {last}', {'last': shown[i].lastDate}) : ''}',
                            style: YayaText.mono(t, 10, color: t.muted),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      shown[i].status == 'done'
                          ? tr('{date} 已接种', {'date': shown[i].date})
                          : shown[i].status == 'delayed'
                              ? tr('已推迟')
                              : shown[i].statusText,
                      style: YayaText.body(
                        t,
                        10.5,
                        color: shown[i].status == 'delayed' ||
                                (shown[i].status == 'upcoming' &&
                                    shown[i].dueDays < 0)
                            ? t.alertText
                            : t.muted,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          if (items.length > 4)
            Padding(
              padding: const EdgeInsets.only(top: 3),
              child: Text(
                trn(
                  items.length - 4,
                  '另有 1 项，临近提醒时会显示在前面',
                  '另有 {n} 项，临近提醒时会显示在前面',
                ),
                style: YayaText.body(t, 10.5, color: t.muted),
              ),
            ),
        ],
      ),
    );
  }
}

/// 就诊记录：最近几次就诊 + 复诊临期提示。
///
/// 就诊属于稀疏的健康事项，不进趋势统计；复诊日期只用来做健康页提示。
class _VisitCard extends StatelessWidget {
  const _VisitCard();

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final t = context.tokens;
    final visits = [
      for (final e in state.healthEntries)
        if (e.category == 'visit') e,
    ];
    final today = parseDayKey(state.todayKey) ?? state.now;

    Entry? notice;
    int? noticeDays;
    for (final e in visits) {
      final date = parseDayKey(e.followUp);
      if (date == null) continue;
      final days = date
          .difference(DateTime(today.year, today.month, today.day))
          .inDays;
      if (noticeDays == null) {
        notice = e;
        noticeDays = days;
      } else if (days >= 0 && (noticeDays < 0 || days < noticeDays)) {
        // 优先展示最近一次尚未到期的复诊。
        notice = e;
        noticeDays = days;
      } else if (days < 0 && noticeDays < 0 && days > noticeDays) {
        // 都已逾期时，展示最近那条。
        notice = e;
        noticeDays = days;
      }
    }

    return MCard(
      title: tr('就诊记录'),
      meta: tr('共 {n} 条', {'n': visits.length}),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (visits.isEmpty)
            MNote(tr('还没有就诊记录。就诊、复诊与复诊预约可以记在这里，复诊日期临近时会在上面提示。'))
          else ...[
            if (notice != null && noticeDays != null)
              _followUpNotice(t, notice, noticeDays),
            for (var i = 0; i < visits.length && i < 3; i++) ...[
              if (i > 0 || notice != null)
                Divider(height: 1, color: t.border.withValues(alpha: 0.6)),
              _visitRow(context, t, visits[i], today),
            ],
            if (visits.length > 3)
              Padding(
                padding: const EdgeInsets.only(top: 3),
                child: Text(
                  tr('另有 {n} 条，可在下方健康事项里查看', {'n': visits.length - 3}),
                  style: YayaText.body(t, 10.5, color: t.muted),
                ),
              ),
          ],
          const SizedBox(height: 6),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: () => _open(context, null),
              icon: const Icon(Icons.add, size: 15),
              label: Text(tr('记一次就诊')),
            ),
          ),
        ],
      ),
    );
  }

  Widget _followUpNotice(AppTokens t, Entry entry, int days) {
    final overdue = days < 0;
    final color = overdue || days == 0 ? t.alert : t.accent;
    final fill = color.withValues(alpha: t.isDark ? 0.20 : 0.10);
    final text = days < 0
        ? trn(-days, '复诊已逾期 1 天', '复诊已逾期 {n} 天')
        : days == 0
            ? tr('今天复诊')
            : trn(days, '复诊还剩 1 天', '复诊还剩 {n} 天');
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: fill,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        children: [
          Icon(Icons.event_available_outlined, size: 15, color: color),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              '$text · ${shortDate(entry.followUp)}',
              style: YayaText.body(t, 12, color: color, weight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }

  Widget _visitRow(
    BuildContext context,
    AppTokens t,
    Entry entry,
    DateTime today,
  ) {
    final date = parseDayKey(entry.dayKey) ??
        DateTime.fromMillisecondsSinceEpoch(entry.ts);
    final detail = [entry.clinic, entry.visitDiagnosis]
        .where((s) => s.isNotEmpty)
        .join(' · ');
    final follow = parseDayKey(entry.followUp);
    String tail = '';
    Color? tailColor;
    if (follow != null) {
      final days =
          follow.difference(DateTime(today.year, today.month, today.day)).inDays;
      tail = days < 0
          ? tr('已逾期 {n} 天', {'n': -days})
          : days == 0
              ? tr('今天')
              : tr('还剩 {n} 天', {'n': days});
      tailColor = days <= 0 ? t.alertText : t.muted;
    }

    return InkWell(
      onTap: () => _open(context, entry),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 7),
        child: Row(
          children: [
            SizedBox(
              width: 46,
              child: Text(
                fmtMonthDay(date),
                style: YayaText.mono(t, 10, color: t.muted),
              ),
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    entryTitle(entry),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: YayaText.body(
                      t,
                      12.5,
                      color: t.fg,
                      weight: FontWeight.w600,
                    ),
                  ),
                  if (detail.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(
                      detail,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style:
                          YayaText.body(t, 10.5, color: t.muted, height: 1.35),
                    ),
                  ],
                ],
              ),
            ),
            if (tail.isNotEmpty) ...[
              const SizedBox(width: 6),
              Text(
                tail,
                style: YayaText.body(t, 10.5, color: tailColor),
              ),
            ],
            Icon(Icons.chevron_right, size: 14, color: t.muted),
          ],
        ),
      ),
    );
  }

  Future<void> _open(BuildContext context, Entry? entry) async {
    final saved = await openRecordSheet(
      context,
      category: 'visit',
      entry: entry,
    );
    if (saved == true && context.mounted) {
      showToast(context, tr('已保存记录'));
    }
  }
}
