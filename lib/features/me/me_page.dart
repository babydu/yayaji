import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/app_info.dart';
import '../../core/media/avatar_image.dart';

import '../../core/notify/custom_reminder.dart';
import '../../core/notify/reminder_rules.dart';
import '../../core/theme/tokens.dart';
import '../../core/theme/yaya_theme.dart';
import '../../core/time/day_window.dart';
import '../../data/models/baby.dart';
import '../../data/models/custom_category.dart';
import '../../data/models/family_member.dart';
import '../../data/transfer/backup_service.dart';
import '../../l10n/app_lang.dart';
import '../../l10n/names.dart';
import '../../l10n/tr.dart';
import '../../state/app_scope.dart';
import '../../state/app_state.dart';
import '../../state/reminder_controller.dart';
import '../../widgets/baby_avatar.dart';
import '../../widgets/m_card.dart';
import '../../widgets/m_note.dart';
import '../../widgets/m_toast.dart';
import '../record/custom_category_sheet.dart';
import '../growth/growth_peek.dart';
import '../history/history_search_page.dart';
import 'about_page.dart';
import 'custom_reminder_sheet.dart';
import 'widget_settings_card.dart';
import 'avatar_editor_sheet.dart';

class MePage extends StatelessWidget {
  const MePage({super.key});

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final t = context.tokens;
    final baby = state.baby;

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(13, 13, 13, 56),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          MCard(
            title: tr('宝宝档案'),
            meta: tr('{a} / {b} 个档案', {
              'a': state.babies.length,
              'b': AppState.maxBabies,
            }),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    BabyAvatar(baby: baby, size: 56),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            baby?.name ?? tr('未建档案'),
                            style: YayaText.display(t, 20, height: 1.2),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            baby == null
                                ? tr('先建立宝宝档案')
                                : '${state.ageLabel} · '
                                      '${displayAttr(baby.gender)}',
                            style: YayaText.body(t, 12, color: t.muted),
                          ),
                          if (baby != null && baby.birth.isNotEmpty) ...[
                            const SizedBox(height: 2),
                            Text(
                              tr('出生 {date}', {'date': baby.birth}),
                              style: YayaText.mono(t, 10.5, color: t.muted),
                            ),
                          ],
                        ],
                      ),
                    ),
                    if (baby != null)
                      OutlinedButton(
                        onPressed: () =>
                            _openBabyDialog(context, state, baby: baby),
                        style: OutlinedButton.styleFrom(
                          side: BorderSide(color: t.border),
                          foregroundColor: t.fg,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 8,
                          ),
                        ),
                        child: Text(
                          tr('编辑'),
                          style: YayaText.body(t, 12),
                        ),
                      ),
                  ],
                ),
                if (baby != null) ...[
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      OutlinedButton.icon(
                        onPressed: () => _pickAvatar(context, state, baby),
                        icon: Icon(
                          baby.avatarPath.isEmpty
                              ? Icons.add_a_photo_outlined
                              : Icons.swap_horiz,
                          size: 15,
                        ),
                        label: Text(
                          baby.avatarPath.isEmpty
                              ? tr('上传照片')
                              : tr('更换照片'),
                        ),
                        style: _avatarButtonStyle(t),
                      ),
                      if (baby.avatarPath.isNotEmpty)
                        OutlinedButton.icon(
                          onPressed: () => _editAvatar(context, state, baby),
                          icon: const Icon(Icons.crop_rotate, size: 15),
                          label: Text(tr('编辑照片')),
                          style: _avatarButtonStyle(t),
                        ),
                      OutlinedButton.icon(
                        onPressed: () => _openAlbum(context, state),
                        icon: const Icon(Icons.photo_library_outlined, size: 15),
                        label: Text(tr('成长相册')),
                        style: _avatarButtonStyle(t),
                      ),
                      if (baby.avatarPath.isNotEmpty)
                        TextButton(
                          onPressed: () => _removeAvatar(context, state, baby),
                          child: Text(tr('移除照片')),
                        ),
                    ],
                  ),
                  const SizedBox(height: 3),
                  Text(
                    tr(
                      '选图后可拖动、双指缩放并左右转 90°，保存时裁成正方形并压缩为 '
                      '256×256 JPEG，只保存在本机。',
                    ),
                    style: YayaText.body(t, 11, color: t.muted, height: 1.45),
                  ),
                ],
                const SizedBox(height: 12),
                Divider(height: 1, color: t.border),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: _Fact(
                        label: tr('全部记录'),
                        value: trn(
                          state.totalEntries,
                          '1 条',
                          '{n} 条',
                        ),
                      ),
                    ),
                    Expanded(
                      child: _Fact(
                        label: tr('今日记录'),
                        value: trn(
                          state.todayEntries.length,
                          '1 条',
                          '{n} 条',
                        ),
                      ),
                    ),
                    Expanded(
                      child: _Fact(
                        label: tr('家庭成员'),
                        value: trn(
                          state.familyMembers.length,
                          '1 人',
                          '{n} 人',
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Divider(height: 1, color: t.border),
                const SizedBox(height: 6),
                for (final b in state.babies)
                  InkWell(
                    borderRadius: BorderRadius.circular(10),
                    onTap: () => state.switchBaby(b.id),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 7),
                      child: Row(
                        children: [
                          BabyAvatar(baby: b, size: 26),
                          const SizedBox(width: 9),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  b.name,
                                  style: YayaText.body(
                                    t,
                                    13,
                                    weight: b.id == baby?.id
                                        ? FontWeight.w600
                                        : FontWeight.w400,
                                  ),
                                ),
                                Text(
                                  b.birth.isEmpty
                                      ? '${displayAttr(b.gender)} · '
                                            '${tr('未填出生日期')}'
                                      : '${displayAttr(b.gender)} · '
                                            '${tr('出生 {date}', {'date': b.birth})}',
                                  style: YayaText.mono(t, 10, color: t.muted),
                                ),
                              ],
                            ),
                          ),
                          if (b.id == baby?.id)
                            Padding(
                              padding: const EdgeInsets.only(right: 2),
                              child: Icon(
                                Icons.check,
                                size: 17,
                                color: t.accent,
                              ),
                            )
                          else
                            Text(
                              tr('切换'),
                              style: YayaText.body(t, 11.5, color: t.muted),
                            ),
                          if (state.babies.length > 1)
                            PopupMenuButton<String>(
                              tooltip: tr('删除档案'),
                              icon: Icon(
                                Icons.more_horiz,
                                size: 18,
                                color: t.muted,
                              ),
                              padding: EdgeInsets.zero,
                              onSelected: (_) =>
                                  _confirmDeleteBaby(context, state, b),
                              itemBuilder: (_) => [
                                PopupMenuItem(
                                  value: 'delete',
                                  child: Text(tr('删除档案')),
                                ),
                              ],
                            ),
                        ],
                      ),
                    ),
                  ),
                const SizedBox(height: 6),
                OutlinedButton.icon(
                  onPressed: state.babies.length >= AppState.maxBabies
                      ? () => showToast(
                          context,
                          tr('最多 {n} 个宝宝档案', {
                            'n': AppState.maxBabies,
                          }),
                        )
                      : () => _openBabyDialog(context, state),
                  icon: const Icon(Icons.add, size: 16),
                  label: Text(tr('新建宝宝档案')),
                  style: OutlinedButton.styleFrom(
                    side: BorderSide(color: t.border),
                    foregroundColor: t.fg,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                    padding: const EdgeInsets.symmetric(vertical: 9),
                  ),
                ),
                const SizedBox(height: 7),
                Text(
                  tr(
                    '记录、里程碑与上次用量都按宝宝隔离；新建后自动切换过去。',
                  ),
                  style: YayaText.body(t, 11, color: t.muted, height: 1.5),
                ),
              ],
            ),
          ),
          Gap.v9,
          _FoldCard(
            title: tr('家庭成员'),
            meta: tr('{a} / {b} 位', {
              'a': state.familyMembers.length,
              'b': AppState.maxFamilyMembers,
            }),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final m in state.familyMembers)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                m.name,
                                style: YayaText.body(
                                  t,
                                  13,
                                  weight: m.name == state.defaultOperator
                                      ? FontWeight.w600
                                      : FontWeight.w400,
                                ),
                              ),
                              Text(
                                m.role.isEmpty ? tr('家人') : m.role,
                                style: YayaText.body(t, 10.5, color: t.muted),
                              ),
                            ],
                          ),
                        ),
                        if (m.name == state.defaultOperator)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: t.accentSoft,
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              tr('默认记录人'),
                              style: YayaText.mono(
                                t,
                                9.5,
                                color: t.accentStrong,
                              ),
                            ),
                          )
                        else
                          TextButton(
                            onPressed: () async {
                              await state.setDefaultOperator(m.name);
                              if (context.mounted) {
                                showToast(
                                  context,
                                  tr('默认记录人：{name}', {'name': m.name}),
                                );
                              }
                            },
                            child: Text(tr('设为默认')),
                          ),
                        IconButton(
                          tooltip: tr('删除成员'),
                          onPressed: () =>
                              _confirmDeleteMember(context, state, m),
                          icon: Icon(Icons.close, size: 16, color: t.muted),
                        ),
                      ],
                    ),
                  ),
                const SizedBox(height: 6),
                OutlinedButton.icon(
                  onPressed:
                      state.familyMembers.length >= AppState.maxFamilyMembers
                      ? () => showToast(
                          context,
                          tr('最多 {n} 位家庭成员', {
                            'n': AppState.maxFamilyMembers,
                          }),
                        )
                      : () => _openMemberDialog(context, state),
                  icon: const Icon(Icons.person_add_alt, size: 16),
                  label: Text(tr('添加家庭成员')),
                  style: OutlinedButton.styleFrom(
                    side: BorderSide(color: t.border),
                    foregroundColor: t.fg,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                    padding: const EdgeInsets.symmetric(vertical: 9),
                  ),
                ),
                const SizedBox(height: 7),
                Text(
                  tr('记录表单里的记录人 chips 就是这份列表；删除成员不影响历史记录。'),
                  style: YayaText.body(t, 11, color: t.muted, height: 1.5),
                ),
              ],
            ),
          ),
          Gap.v9,
          _SectionTitle(tr('语言')),
          MCard(
            title: tr('界面语言'),
            meta: tr('默认简体中文'),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: _SegmentButton(
                        label: tr('跟随系统'),
                        selected:
                            state.langSetting == AppLangSetting.system,
                        onTap: () => state.setLang(AppLangSetting.system),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _SegmentButton(
                        label: '简体中文',
                        selected: state.langSetting == AppLangSetting.zh,
                        onTap: () => state.setLang(AppLangSetting.zh),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: _SegmentButton(
                        label: '繁體中文',
                        selected: state.langSetting == AppLangSetting.zhTw,
                        onTap: () => state.setLang(AppLangSetting.zhTw),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _SegmentButton(
                        label: 'English',
                        selected: state.langSetting == AppLangSetting.en,
                        onTap: () => state.setLang(AppLangSetting.en),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                MNote(
                  tr('界面文字、日期与单位随语言切换；已记录的内容按写入时的名称保存，不会被改写。'),
                  plain: true,
                ),
              ],
            ),
          ),
          Gap.v9,
          _SectionTitle(tr('提醒与通知')),
          _notifyCard(context, state),
          Gap.v9,
          _FoldCard(
            title: tr('健康提醒数值'),
            meta: tr('提前 {lead} 天 · 逾期 {overdue} 天', {
              'lead': state.vaxLeadDays,
              'overdue': state.vaxOverdueDays,
            }),
            child: _vaxSettings(context, state),
          ),
          Gap.v9,
          _SectionTitle(tr('桌面小部件')),
          const WidgetSettingsCard(),
          Gap.v9,
          _SectionTitle(tr('显示与单位')),
          MCard(
            title: tr('显示'),
            meta: tr('本机生效'),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  tr('主题'),
                  style: YayaText.body(t, 12, color: t.muted),
                ),
                const SizedBox(height: 7),
                Row(
                  children: [
                    for (var i = 0; i < kThemeOptions.length; i++) ...[
                      if (i > 0) const SizedBox(width: 6),
                      Expanded(
                        child: _ThemeChip(
                          option: kThemeOptions[i],
                          selected: state.themeChoice == kThemeOptions[i].$1,
                          onTap: () => state.setTheme(kThemeOptions[i].$1),
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  _themeNote(state),
                  style: YayaText.body(t, 11, color: t.muted, height: 1.5),
                ),
                const SizedBox(height: 12),
                Text(
                  tr('单位'),
                  style: YayaText.body(t, 12, color: t.muted),
                ),
                const SizedBox(height: 7),
                Row(
                  children: [
                    Expanded(
                      child: _SegmentButton(
                        label: tr('ml · 公制'),
                        selected: !state.isImperial,
                        onTap: () => state.setUnits('metric'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _SegmentButton(
                        label: tr('fl oz · 英制'),
                        selected: state.isImperial,
                        onTap: () => state.setUnits('imperial'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                MNote(
                  tr('四套主题与跟随系统已全部接入；切换只改显示，数据与统计结果不受影响。'),
                  plain: true,
                ),
                const SizedBox(height: 12),
                Text(
                  tr('日期滑动'),
                  style: YayaText.body(t, 12, color: t.muted),
                ),
                const SizedBox(height: 7),
                Row(
                  children: [
                    Expanded(
                      child: _SegmentButton(
                        label: tr('右滑看前一天'),
                        selected: state.dateSwipeRightForPrev,
                        onTap: () => state.setDateSwipe('right'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _SegmentButton(
                        label: tr('左滑看前一天'),
                        selected: !state.dateSwipeRightForPrev,
                        onTap: () => state.setDateSwipe('left'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                MNote(
                  tr('只影响首页左右滑动；日期条上的箭头始终是「左＝前一天」。'),
                  plain: true,
                ),
              ],
            ),
          ),
          Gap.v9,
          MCard(
            title: tr('育儿日'),
            meta: tr('每天 {time} 换日', {
              'time': _hhmm(state.dayStartMinutes),
            }),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  tr(
                    '早于换日时间的记录算前一天。例如设成 05:00，'
                    '18 日 05:00 换的尿裤会记在 17 日。',
                  ),
                  style: YayaText.body(t, 11.5, color: t.muted, height: 1.55),
                ),
                const SizedBox(height: 9),
                OutlinedButton.icon(
                  onPressed: () => _pickDayStart(context, state),
                  icon: const Icon(Icons.schedule, size: 16),
                  label: Text(tr('修改换日时间')),
                  style: _dataButtonStyle(t),
                ),
              ],
            ),
          ),
          Gap.v9,
          _SectionTitle(tr('数据')),
          _FoldCard(
            title: tr('自定义类别'),
            meta: tr('{a} / {b} 个', {
              'a': state.customCategories.length,
              'b': kMaxCustomCategories,
            }),
            child: _customCategories(context, state),
          ),
          Gap.v9,
          MCard(
            title: tr('示例数据'),
            meta: state.hasSampleData
                ? tr('已加载 {n} 条', {'n': state.sampleEntryCount})
                : tr('未加载'),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  tr(
                    '示例记录覆盖近 45 天的全部类别，并带两张示例照片和头像，'
                    '方便体验统计图表。\n'
                    '示例记录都带独立标记，导入不会覆盖已有记录，清除时也只删这一批，'
                    '自己记的内容、宝宝档案、里程碑和设置都会保留。',
                  ),
                  style: YayaText.body(t, 11, color: t.muted, height: 1.55),
                ),
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  onPressed: () => _importSample(context, state),
                  icon: const Icon(Icons.auto_awesome_outlined, size: 16),
                  label: Text(
                    tr(state.hasSampleData ? '重新加载示例数据' : '导入示例数据'),
                  ),
                  style: _dataButtonStyle(t),
                ),
                const SizedBox(height: 7),
                OutlinedButton.icon(
                  onPressed: state.hasSampleData
                      ? () => _clearSample(context, state)
                      : null,
                  icon: const Icon(Icons.cleaning_services_outlined, size: 16),
                  label: Text(tr('清除示例数据')),
                  style: _dataButtonStyle(t).copyWith(
                    foregroundColor: WidgetStatePropertyAll(t.alert),
                  ),
                ),
              ],
            ),
          ),
          Gap.v9,
          MCard(
            title: tr('记录检索'),
            meta: tr('跨年搜索 · 按类别筛选'),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                OutlinedButton.icon(
                  onPressed: () => openHistorySearch(context),
                  icon: const Icon(Icons.search, size: 16),
                  label: Text(tr('打开记录检索')),
                  style: _dataButtonStyle(t),
                ),
                const SizedBox(height: 9),
                Text(
                  tr('按关键词、类别、日期范围查找全部历史记录，结果可直接点开编辑。'),
                  style: YayaText.body(t, 11, color: t.muted, height: 1.55),
                ),
              ],
            ),
          ),
          Gap.v9,
          MCard(
            title: tr('备份与导出'),
            meta: tr('完整备份 · JSON · CSV'),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                OutlinedButton.icon(
                  onPressed: () => _exportBundle(context, state),
                  icon: const Icon(Icons.inventory_2_outlined, size: 16),
                  label: Text(tr('导出完整备份（zip，含照片）')),
                  style: _dataButtonStyle(t),
                ),
                const SizedBox(height: 7),
                OutlinedButton.icon(
                  onPressed: () => _exportJson(context, state),
                  icon: const Icon(Icons.archive_outlined, size: 16),
                  label: Text(tr('只导出数据（JSON，不含照片）')),
                  style: _dataButtonStyle(t),
                ),
                const SizedBox(height: 7),
                OutlinedButton.icon(
                  onPressed: () => _exportCsv(context, state),
                  icon: const Icon(Icons.table_chart_outlined, size: 16),
                  label: Text(tr('导出 CSV 表格')),
                  style: _dataButtonStyle(t),
                ),
                const SizedBox(height: 7),
                OutlinedButton.icon(
                  onPressed: () => _importBackup(context, state),
                  icon: const Icon(Icons.file_upload_outlined, size: 16),
                  label: Text(tr('导入备份（zip 或 JSON）')),
                  style: _dataButtonStyle(t),
                ),
                const SizedBox(height: 9),
                Text(
                  tr(
                    '完整备份把照片、缩略图与头像一起打进 zip，换机导入后图片会一起回来；'
                    '只导出数据则只有文字记录与附件引用。'
                    '早期版本的导出文件也可直接导入：无法识别的条目会跳过并告知数量；'
                    '导入失败时原数据保持不动。',
                  ),
                  style: YayaText.body(t, 11, color: t.muted, height: 1.55),
                ),
              ],
            ),
          ),
          Gap.v9,
          _SectionTitle(tr('关于')),
          MCard(
            title: tr('关于芽芽记'),
            meta: kAppVersionLabel,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  tr(
                    '芽芽记帮你把喂奶、睡眠、尿裤、成长与健康记录都留在本机。'
                    '没有账号，也不需要联网，数据只保存在这台设备上。',
                  ),
                  style: YayaText.body(t, 12, color: t.muted, height: 1.55),
                ),
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  onPressed: () => _openAbout(context),
                  icon: const Icon(Icons.info_outline, size: 16),
                  label: Text(tr('简介、隐私政策与用户协议')),
                  style: _dataButtonStyle(t),
                ),
              ],
            ),
          ),
          Gap.v9,
          MCard(
            title: tr('口径与说明'),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  tr(
                    '各页说明可在那一条旁边就地关闭；这里保留全文供事后查阅，'
                    '「先关掉」的可以随时恢复。',
                  ),
                  style: YayaText.body(t, 10.5, color: t.muted, height: 1.5),
                ),
                const SizedBox(height: 8),
                for (final (id, line) in _hintItems(state))
                  Padding(
                    padding: const EdgeInsets.only(bottom: 5),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Text(
                            '· $line',
                            style: YayaText.body(
                              t,
                              11.5,
                              color: t.muted,
                              height: 1.5,
                            ),
                          ),
                        ),
                        // 两种关闭都允许在关于里恢复：永久不再提示只是别处不再出现，
                        // 这里仍作为事后查阅与反悔入口。
                        if (id != null && !state.hintVisible(id))
                          TextButton(
                            onPressed: () => state.restoreHint(id),
                            style: TextButton.styleFrom(
                              minimumSize: Size.zero,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 2,
                              ),
                              tapTargetSize:
                                  MaterialTapTargetSize.shrinkWrap,
                            ),
                            child: Text(
                              tr('恢复显示'),
                              style: TextStyle(fontSize: 10.5),
                            ),
                          ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  void _openAbout(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => const AboutPage()),
    );
  }

  /// 「关于」里的口径全文；第一项是说明 id，可在关闭后恢复。
  List<(String?, String)> _hintItems(AppState state) => [
    (
      'today.overview',
      tr('今日数字由全部记录实时汇总，不设任何隐藏基数；长按概览可分享当天。'),
    ),
    (
      'today.footer',
      tr('育儿日每天 {time} 换日；跨夜记录按结束时刻归属。', {
        'time': _hhmm(state.dayStartMinutes),
      }),
    ),
    ('today.summary', tr('小结只算当前宝宝的记录，没记的类别不显示。')),
    (null, tr('亲喂、睡眠、日晒、抚触的时长以起止时间为唯一依据，自动计算。')),
    ('trend.chart', tr('趋势里只有当天有记录才计入；没有记录的日期按 0 计。')),
    (
      'trend.compare',
      tr('对比基线为 0 时用「—」代替百分比；近 7 天均值取今天之前 7 天。'),
    ),
    (
      'trend.sleepStrip',
      tr('睡眠条带按实际发生时段绘制，和今日按醒来日累计会差一天。'),
    ),
    ('growth.curve', tr('生长百分位按 WHO P3–P97 近似值估算，只作趋势参考。')),
    ('growth.milestone', tr('里程碑月龄区间只是大致时间，早晚都正常。')),
    ('growth.tooth', tr('出牙时间个体差异大，一岁半还没出牙再咨询医生。')),
    ('health.vax', tr('疫苗提醒只按出生日期推算，不替代接种门诊安排。')),
    (
      null,
      tr('瓶喂只算奶液毫升；亲喂按分钟另算；日晒只有户外计入；睡眠跨夜记在醒来那天。'),
    ),
    (null, tr('主题切换只改显示，数据与统计结果不受影响。')),
  ];

  Widget _notifyCard(BuildContext context, AppState state) {
    final t = context.tokens;
    final reminders = AppScope.remindersOf(context);
    return MCard(
      title: tr('提醒与通知'),
      meta: tr('夜间静默 {range}', {
        'range': quietRangeText(state.quietStartHour, state.quietEndHour),
      }),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _NotifySwitch(
            title: tr('喂养间隔提醒'),
            note: tr(
              '只按亲喂与瓶喂计算两顿奶间隔 150 分钟，辅食记录不算；'
              '超过时间 20 分钟后不再补推。',
            ),
            value: state.feedRemindOn,
            onChanged: (v) => state.setToggle('feedRemindOn', v),
          ),
          _NotifySwitch(
            title: tr('疫苗提醒'),
            note: tr('提前 {n} 天，早上 8 点后提醒一次。', {
              'n': state.vaxLeadDays,
            }),
            value: state.vaxNotifyOn,
            onChanged: (v) => state.setToggle('vaxNotify', v),
          ),
          _NotifySwitch(
            title: tr('用药提醒'),
            note: tr('每天 20:00 后，若常规补剂还没记，提醒一次。'),
            value: state.medRemindOn,
            onChanged: (v) => state.setToggle('medRemindOn', v),
          ),
          _NotifySwitch(
            title: tr('夜间静默'),
            note: tr(
              '{range} 不推送喂养、疫苗、用药提醒；计时通知不受影响。',
              {
                'range': quietRangeText(
                  state.quietStartHour,
                  state.quietEndHour,
                ),
              },
            ),
            value: state.quietOn,
            onChanged: (v) => state.setToggle('quietOn', v),
          ),
          const SizedBox(height: 8),
          Divider(height: 1, color: t.border),
          const SizedBox(height: 8),
          _customRulesSection(context, state, t),
          const SizedBox(height: 6),
          Divider(height: 1, color: t.border),
          const SizedBox(height: 8),
          if (reminders == null)
            MNote(
              tr(
                '当前环境没有系统通知能力；在手机上由下方按钮主动申请权限，'
                '不会自动弹窗，也不会跳转系统设置。',
              ),
              plain: true,
            )
          else
            ListenableBuilder(
              listenable: reminders,
              builder: (context, _) =>
                  _permissionRow(context, reminders, t),
            ),
        ],
      ),
    );
  }

  static const Map<int, String> _weekdayLabels = {
    1: '周一',
    2: '周二',
    3: '周三',
    4: '周四',
    5: '周五',
    6: '周六',
    7: '周日',
  };

  Widget _customRulesSection(
    BuildContext context,
    AppState state,
    AppTokens t,
  ) {
    final rules = state.customReminders;
    final canAdd = rules.length < AppState.kMaxCustomReminders;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                tr('自定义提醒'),
                style: YayaText.body(t, 13, weight: FontWeight.w600),
              ),
            ),
            TextButton.icon(
              onPressed: canAdd
                  ? () => _editCustomRule(context, state, null)
                  : null,
              icon: const Icon(Icons.add, size: 15),
              label: Text(tr('新增'), style: YayaText.body(t, 12)),
              style: TextButton.styleFrom(
                foregroundColor: t.accent,
                padding: const EdgeInsets.symmetric(horizontal: 8),
                minimumSize: const Size(0, 32),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
            ),
          ],
        ),
        if (rules.isEmpty)
          Text(
            tr('按自己的节奏配置间隔或每天固定时刻，最多 12 条。'),
            style: YayaText.body(t, 11, color: t.muted, height: 1.55),
          )
        else
          for (final rule in rules) _customRuleTile(context, state, t, rule),
      ],
    );
  }

  Widget _customRuleTile(
    BuildContext context,
    AppState state,
    AppTokens t,
    CustomReminder rule,
  ) {
    final name = _customRuleName(state, rule);
    final trigger = rule.trigger == ReminderTrigger.interval
        ? tr('每 {n} 分钟', {'n': rule.intervalMinutes})
        : tr('每天 {time}', {'time': _fmtRuleTime(rule)});
    final repeat = rule.weekdays.isEmpty
        ? tr('每天')
        : tr('每周 {days}', {
            'days': (rule.weekdays.toList()..sort())
                .map((d) => _weekdayLabels[d] ?? '')
                .join('、'),
          });
    return Padding(
      padding: const EdgeInsets.only(bottom: 2),
      child: Row(
        children: [
          Switch(
            value: rule.enabled,
            onChanged: (v) =>
                state.saveCustomReminder(rule.copyWith(enabled: v)),
          ),
          Expanded(
            child: InkWell(
              borderRadius: BorderRadius.circular(8),
              onTap: () => _editCustomRule(context, state, rule),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name,
                      style: YayaText.body(
                        t,
                        12.5,
                        color: rule.enabled ? t.fg : t.muted,
                      ),
                    ),
                    const SizedBox(height: 1),
                    Text(
                      rule.enabled
                          ? '$trigger · $repeat'
                          : tr('已关闭 · {summary}', {'summary': trigger}),
                      style: YayaText.body(t, 10.5, color: t.muted),
                    ),
                  ],
                ),
              ),
            ),
          ),
          IconButton(
            visualDensity: VisualDensity.compact,
            icon: Icon(Icons.delete_outline, size: 17, color: t.muted),
            onPressed: () => _deleteCustomRule(context, state, rule),
          ),
        ],
      ),
    );
  }

  Future<void> _editCustomRule(
    BuildContext context,
    AppState state,
    CustomReminder? rule,
  ) async {
    final saved = await showCustomReminderSheet(
      context,
      state: state,
      initial: rule,
    );
    if (saved != null) await state.saveCustomReminder(saved);
  }

  Future<void> _deleteCustomRule(
    BuildContext context,
    AppState state,
    CustomReminder rule,
  ) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(tr('删除提醒')),
        content: Text(
          tr('确定删除「{name}」这条提醒吗？', {
            'name': _customRuleName(state, rule),
          }),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(tr('取消')),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(tr('删除')),
          ),
        ],
      ),
    );
    if (ok == true) await state.removeCustomReminder(rule.id);
  }

  String _customRuleName(AppState state, CustomReminder rule) {
    final base = rule.isCustomCategory
        ? (state.customCategoryById(rule.customCategoryId)?.label ??
              tr('自定义记录'))
        : displayCategoryLabel(rule.category);
    return rule.type.isEmpty ? base : '$base · ${displayType(rule.type)}';
  }

  String _fmtRuleTime(CustomReminder rule) =>
      '${rule.hour.toString().padLeft(2, '0')}:'
      '${rule.minute.toString().padLeft(2, '0')}';

  Widget _permissionRow(
    BuildContext context,
    ReminderController reminders,
    AppTokens t,
  ) {
    final granted = reminders.permissionGranted;
    final text = switch (reminders.permission) {
      ReminderController.stateGranted => tr('系统通知 已允许'),
      ReminderController.stateDenied => tr(
        '系统通知 未允许：提醒不会弹出，记录照常可用。',
      ),
      ReminderController.stateUnsupported => tr('当前环境不支持系统通知。'),
      _ => tr('系统通知 尚未检查。'),
    };
    return Row(
      children: [
        Icon(
          granted
              ? Icons.notifications_active_outlined
              : Icons.notifications_off_outlined,
          size: 16,
          color: granted ? t.accent : t.muted,
        ),
        const SizedBox(width: 7),
        Expanded(
          child: Text(
            text,
            style: YayaText.body(t, 11.5, color: t.muted, height: 1.5),
          ),
        ),
        if (!granted && reminders.permissionSupported)
          TextButton(
            onPressed: () => _askPermission(context, reminders),
            style: TextButton.styleFrom(
              foregroundColor: t.accent,
              padding: const EdgeInsets.symmetric(horizontal: 8),
              minimumSize: const Size(0, 32),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            child: Text(
              tr('允许系统通知'),
              style: YayaText.body(t, 12),
            ),
          ),
      ],
    );
  }

  /// 只有这个按钮会触发系统权限弹窗，其他路径一律只读检查。
  Future<void> _askPermission(
    BuildContext context,
    ReminderController reminders,
  ) async {
    final result = await reminders.requestPermission();
    if (!context.mounted) return;
    showToast(
      context,
      result == ReminderController.stateGranted
          ? tr('系统通知已允许')
          : tr('未获得通知权限，可稍后再试'),
    );
  }

  ButtonStyle _dataButtonStyle(AppTokens t) => OutlinedButton.styleFrom(
    side: BorderSide(color: t.border),
    foregroundColor: t.fg,
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
  );

  /// 完整备份：zip 里带照片、缩略图与头像，直接分享；照片在磁盘上流式打包。
  Future<void> _exportBundle(BuildContext context, AppState state) async {
    try {
      final bundle = await _withProgress(
        context,
        tr('正在打包照片与记录…'),
        () => state.exportBundle(),
      );
      if (!context.mounted) return;
      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(bundle.path)],
          subject: tr('芽芽记完整备份'),
        ),
      );
      if (!context.mounted) return;
      final size = (bundle.bytes / 1024 / 1024).toStringAsFixed(1);
      showToast(
        context,
        bundle.missingFiles > 0
            ? tr(
                '备份已生成（{size} MB，{files} 个文件）；'
                '有 {missing} 张照片已不在本机，未能打进包',
                {
                  'size': size,
                  'files': bundle.files,
                  'missing': bundle.missingFiles,
                },
              )
            : tr('备份已生成（{size} MB，{files} 个文件）', {
                'size': size,
                'files': bundle.files,
              }),
      );
    } on BackupException catch (e) {
      if (context.mounted) showToast(context, e.message);
    } catch (e) {
      if (context.mounted) {
        showToast(context, tr('导出失败：{error}', {'error': e}));
      }
    }
  }

  /// 只导数据：体积小，换机需要另行拷贝照片。
  Future<void> _exportJson(BuildContext context, AppState state) async {
    try {
      final now = state.now;
      final text = await state.backup.exportJson(now: now);
      await _shareText(
        'yayaji-backup-${_fileStamp(now)}.json',
        text,
        tr('芽芽记 JSON 备份'),
      );
      if (context.mounted) {
        showToast(context, tr('JSON 备份已生成（不含照片）'));
      }
    } catch (e) {
      if (context.mounted) {
        showToast(context, tr('导出失败：{error}', {'error': e}));
      }
    }
  }

  Future<void> _exportCsv(BuildContext context, AppState state) async {
    try {
      final now = state.now;
      final text = await state.backup.exportCsv();
      await _shareText(
        'yayaji-records-${_fileStamp(now)}.csv',
        text,
        tr('芽芽记 CSV 表格'),
      );
      if (context.mounted) showToast(context, tr('CSV 表格已生成'));
    } catch (e) {
      if (context.mounted) {
        showToast(context, tr('导出失败：{error}', {'error': e}));
      }
    }
  }

  Future<void> _shareText(
    String name,
    String text,
    String subject,
  ) async {
    final dir = await getTemporaryDirectory();
    final file = File('${dir.path}/$name');
    await file.writeAsString(text, flush: true);
    await SharePlus.instance.share(
      ShareParams(files: [XFile(file.path)], subject: subject),
    );
  }

  Future<void> _importBackup(BuildContext context, AppState state) async {
    PlatformFile? picked;
    try {
      picked = await FilePicker.pickFile(dialogTitle: tr('选择备份文件'));
    } catch (e) {
      if (context.mounted) {
        showToast(context, tr('无法打开文件选择器：{error}', {'error': e}));
      }
      return;
    }
    if (picked == null) return;

    final path = await _materialize(picked);
    if (path == null) {
      if (context.mounted) {
        showToast(context, tr('读取文件失败，请换一个位置再试'));
      }
      return;
    }

    if (!context.mounted) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(tr('导入 {name}？', {'name': picked!.name})),
        content: Text(
          tr(
            '导入会用文件里的数据替换本机全部记录、宝宝档案与设置。'
            'zip 完整备份会同时还原照片；也支持早期版本导出的文件。'
            '如果文件无法识别，导入会整体取消，原数据不会丢失。',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(tr('取消')),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(tr('导入')),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    if (!context.mounted) return;

    try {
      final report = await _withProgress(
        context,
        tr('正在校验并还原备份…'),
        () => state.importBackupFile(path),
      );
      if (!context.mounted) return;
      await _showImportReport(context, report);
    } on BackupException catch (e) {
      if (context.mounted) showToast(context, e.message);
    } catch (e) {
      if (context.mounted) {
        showToast(context, tr('导入失败，原数据已保留：{error}', {'error': e}));
      }
    }
  }

  /// 文件选择器给的是 content:// 时，先流式复制到临时文件，避免整包读进内存。
  Future<String?> _materialize(PlatformFile picked) async {
    final path = picked.path;
    if (path != null && path.isNotEmpty) return path;
    try {
      final dir = await getTemporaryDirectory();
      final stamp = DateTime.now().microsecondsSinceEpoch;
      final file = File('${dir.path}/yayaji-import-$stamp-${picked.name}');
      final sink = file.openWrite();
      await for (final chunk in picked.readAsByteStream()) {
        sink.add(chunk);
      }
      await sink.flush();
      await sink.close();
      return file.path;
    } catch (_) {
      return null;
    }
  }

  static String _hhmm(int minutes) {
    final h = (minutes ~/ 60).toString().padLeft(2, '0');
    final m = (minutes % 60).toString().padLeft(2, '0');
    return '$h:$m';
  }

  /// 修改育儿日换日时间。历史记录的 day_key 会整体重算。
  Future<void> _pickDayStart(BuildContext context, AppState state) async {
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(
        hour: state.dayStartMinutes ~/ 60,
        minute: state.dayStartMinutes % 60,
      ),
      helpText: tr('选择每天换日时间'),
      cancelText: tr('取消'),
      confirmText: tr('确定'),
    );
    if (picked == null || !context.mounted) return;
    final minutes = picked.hour * 60 + picked.minute;
    if (minutes == state.dayStartMinutes) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(tr('改为 {time} 换日？', {'time': _hhmm(minutes)})),
        content: Text(
          tr(
            '已有记录会按新起点重新归日，统计、历史日详情、分享与导出会一起更新。'
            '记录本身与时间戳不会改变。',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(tr('取消')),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(tr('确定')),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      final updated = await state.changeDayStart(minutes);
      if (!context.mounted) return;
      showToast(
        context,
        updated > 0
            ? tr('已改为 {time} 换日，重算 {n} 条记录', {
                'time': _hhmm(minutes),
                'n': updated,
              })
            : tr('已改为 {time} 换日', {'time': _hhmm(minutes)}),
      );
    } catch (e) {
      if (context.mounted) {
        showToast(context, tr('修改失败：{error}', {'error': e}));
      }
    }
  }

  Future<void> _importSample(BuildContext context, AppState state) async {
    final reload = state.hasSampleData;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(tr(reload ? '重新加载示例数据？' : '导入示例数据？')),
        content: Text(
          tr(
            reload
                ? '会先清掉当前这批示例记录，再按今天重新生成一份完整示例。'
                      '自己记的内容、宝宝档案、里程碑与设置不受影响。'
                : '会在当前宝宝档案下生成近 45 天的示例记录（没有档案时自动新建），'
                      '不会删除或修改你已有的记录。之后可随时在这里清除。',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(tr('取消')),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(tr(reload ? '重新加载' : '导入示例数据')),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;
    try {
      final count = await _withProgress(
        context,
        tr('正在生成示例数据…'),
        () => state.loadSampleData(),
      );
      if (!context.mounted) return;
      showToast(context, tr('已加载 {n} 条示例记录', {'n': count}));
    } catch (e) {
      if (context.mounted) {
        showToast(context, tr('加载失败：{error}', {'error': e}));
      }
    }
  }

  Future<void> _clearSample(BuildContext context, AppState state) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(tr('清除示例数据？')),
        content: Text(
          tr(
            '只会删掉示例记录、示例里程碑、示例照片与示例头像，'
            '你自己记的内容、宝宝档案、家人与设置都会保留。此操作不能撤销。',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(tr('取消')),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(tr('清除')),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;
    try {
      final removed = await _withProgress(
        context,
        tr('正在清除示例数据…'),
        () => state.clearSampleData(),
      );
      if (!context.mounted) return;
      showToast(
        context,
        removed > 0
            ? tr('已清除 {n} 条示例记录', {'n': removed})
            : tr('没有需要清除的示例记录'),
      );
    } catch (e) {
      if (context.mounted) {
        showToast(context, tr('清除失败：{error}', {'error': e}));
      }
    }
  }

  /// 长任务弹一个不可取消的进度框；用路由本身移除，避免把别的页面弹掉。
  Future<T> _withProgress<T>(
    BuildContext context,
    String label,
    Future<T> Function() task,
  ) async {
    final navigator = Navigator.of(context, rootNavigator: true);
    final route = DialogRoute<void>(
      context: context,
      barrierDismissible: false,
      builder: (context) => PopScope(
        canPop: false,
        child: AlertDialog(
          content: Row(
            children: [
              const SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(strokeWidth: 2.2),
              ),
              const SizedBox(width: 14),
              Expanded(child: Text(label)),
            ],
          ),
        ),
      ),
    );
    navigator.push(route);
    try {
      return await task();
    } finally {
      if (route.isActive) navigator.removeRoute(route);
    }
  }

  Future<void> _showImportReport(
    BuildContext context,
    ImportReport report,
  ) async {
    final details = report.skippedText.trim();
    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(tr('导入完成')),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                report.legacy
                    ? tr('来源：早期版本备份（数据版本 v{version}）', {
                        'version': report.sourceVersion,
                      })
                    : tr('来源：芽芽记备份'),
              ),
              const SizedBox(height: 6),
              Text(report.summary),
              if (report.restoredFiles > 0) ...[
                const SizedBox(height: 6),
                Text(
                  tr('已把 {n} 个照片 / 头像文件还原到本机', {
                    'n': report.restoredFiles,
                  }),
                ),
              ],
              const SizedBox(height: 6),
              Text(tr('今日概览与每日小结已按导入数据重新计算。')),
              if (details.isNotEmpty) ...[
                const SizedBox(height: 10),
                Text(details, style: const TextStyle(height: 1.5)),
              ],
            ],
          ),
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(tr('知道了')),
          ),
        ],
      ),
    );
  }

  static String _fileStamp(DateTime d) {
    String two(int n) => n.toString().padLeft(2, '0');
    return '${d.year}${two(d.month)}${two(d.day)}-'
        '${two(d.hour)}${two(d.minute)}';
  }

  Widget _vaxSettings(BuildContext context, AppState state) {
    final t = context.tokens;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          tr('疫苗提前几天提醒'),
          style: YayaText.body(t, 12, color: t.muted),
        ),
        const SizedBox(height: 6),
        Row(
          children: [
            for (var i = 0; i < const [1, 3, 7].length; i++) ...[
              if (i > 0) const SizedBox(width: 6),
              Expanded(
                child: _SegmentButton(
                  label: tr('提前 {n} 天', {'n': const [1, 3, 7][i]}),
                  selected: state.vaxLeadDays == const [1, 3, 7][i],
                  onTap: () => state.setVaxLeadDays(const [1, 3, 7][i]),
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 12),
        Text(
          tr('逾期几天后建议咨询'),
          style: YayaText.body(t, 12, color: t.muted),
        ),
        const SizedBox(height: 6),
        Row(
          children: [
            _stepButton(context, '−', () {
              state.setVaxOverdueDays(state.vaxOverdueDays - 1);
            }),
            Expanded(
              child: Center(
                child: Text(
                  tr('{n} 天', {'n': state.vaxOverdueDays}),
                  style: YayaText.mono(t, 14, weight: FontWeight.w600),
                ),
              ),
            ),
            _stepButton(context, '＋', () {
              state.setVaxOverdueDays(state.vaxOverdueDays + 1);
            }),
          ],
        ),
        const SizedBox(height: 8),
        MNote(tr('健康页的提醒与疫苗计划都直接读这两个数字，改完立即生效。'), plain: true),
      ],
    );
  }

  Widget _stepButton(BuildContext context, String label, VoidCallback onTap) {
    final t = context.tokens;
    return InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: onTap,
      child: Container(
        width: 34,
        height: 30,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: t.bg,
          border: Border.all(color: t.border),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Text(label, style: YayaText.body(t, 15, color: t.fg)),
      ),
    );
  }

  Widget _customCategories(BuildContext context, AppState state) {
    final t = context.tokens;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (state.customCategories.isEmpty)
          Text(
            tr(
              '还没有自定义类别。可以建「拍嗝」「黄疸观察」这类自带类别里没有的记录。',
            ),
            style: YayaText.body(t, 11.5, color: t.muted, height: 1.5),
          )
        else
          for (final c in state.customCategories) ...[
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 5),
              child: Row(
                children: [
                  Container(
                    width: 30,
                    height: 30,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: t.category(c.color).withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(9),
                    ),
                    child: Text(c.icon, style: const TextStyle(fontSize: 15)),
                  ),
                  const SizedBox(width: 9),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          c.label,
                          style: YayaText.body(t, 13, weight: FontWeight.w500),
                        ),
                        Text(
                          '${tr(c.measureLabel)} · ${tr('默认')} '
                          '${_num(c.amount)} ${displayUnit(c.unit)}'
                          '${c.home ? ' · ${tr('首页')}' : ''}',
                          style: YayaText.mono(t, 10, color: t.muted),
                        ),
                      ],
                    ),
                  ),
                  TextButton(
                    onPressed: () async {
                      final ok = await openCustomCategorySheet(
                        context,
                        state: state,
                        category: c,
                      );
                      if (ok == true && context.mounted) {
                        showToast(context, tr('已保存类别'));
                      }
                    },
                    child: Text(tr('编辑')),
                  ),
                  IconButton(
                    tooltip: tr('删除类别'),
                    onPressed: () => _confirmDeleteCustom(context, state, c),
                    icon: Icon(Icons.close, size: 16, color: t.muted),
                  ),
                ],
              ),
            ),
          ],
        const SizedBox(height: 6),
        OutlinedButton.icon(
          onPressed: state.customCategories.length >= kMaxCustomCategories
              ? () => showToast(
                  context,
                  tr('最多 {n} 个自定义类别', {'n': kMaxCustomCategories}),
                )
              : () async {
                  final ok = await openCustomCategorySheet(
                    context,
                    state: state,
                  );
                  if (ok == true && context.mounted) {
                    showToast(context, tr('已创建自定义类别'));
                  }
                },
          icon: const Icon(Icons.add, size: 16),
          label: Text(tr('新建类别')),
          style: OutlinedButton.styleFrom(
            side: BorderSide(color: t.border),
            foregroundColor: t.fg,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
            padding: const EdgeInsets.symmetric(vertical: 9),
          ),
        ),
        const SizedBox(height: 7),
        Text(
          tr('最多 {n} 个，重名会被拦下；删除类别不会删掉已经记过的条目。', {
            'n': kMaxCustomCategories,
          }),
          style: YayaText.body(t, 11, color: t.muted, height: 1.5),
        ),
      ],
    );
  }

  Future<void> _confirmDeleteCustom(
    BuildContext context,
    AppState state,
    CustomCategory category,
  ) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(tr('删除这个类别？')),
        content: Text(
          tr(
            '「{name}」会从记录入口里消失，已经记过的条目不删，'
            '仍能在时间线里查看和编辑。',
            {'name': category.label},
          ),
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
    if (ok != true || !context.mounted) return;
    await state.deleteCustomCategory(category.id);
    if (!context.mounted) return;
    showToast(context, tr('已删除类别：{name}', {'name': category.label}));
  }

  String _num(double v) =>
      v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(1);

  ButtonStyle _avatarButtonStyle(AppTokens t) => OutlinedButton.styleFrom(
    side: BorderSide(color: t.border),
    foregroundColor: t.fg,
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
  );

  /// 个人中心的相册入口：只展示标记了「计入相册」的照片。
  Future<void> _openAlbum(BuildContext context, AppState state) async {
    final photos = await state.babyPhotos();
    if (!context.mounted) return;
    if (photos.isEmpty) {
      showToast(context, tr('还没有计入相册的照片'));
      return;
    }
    await showGrowthAlbum(
      context,
      photos: photos,
      store: state.attachmentStore,
    );
  }

  /// 相册选图 → 可裁剪/旋转的编辑器 → 256×256 JPEG → 私有目录；库里只存相对路径。
  Future<void> _pickAvatar(
    BuildContext context,
    AppState state,
    Baby baby,
  ) async {
    final picked = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      maxWidth: 1200,
      maxHeight: 1200,
      imageQuality: 90,
    );
    if (picked == null || !context.mounted) return;
    Uint8List raw;
    try {
      raw = await picked.readAsBytes();
    } catch (_) {
      if (context.mounted) {
        showToast(context, tr('这张图片读不出来，请换一张'), error: true);
      }
      return;
    }
    final source = await compute(
      prepareAvatarSourceTask,
      AvatarPrepRequest(raw),
    );
    if (!context.mounted) return;
    if (source == null) {
      showToast(context, tr('这张图片读不出来，请换一张'), error: true);
      return;
    }
    await _openAvatarEditor(context, state, baby, source);
  }

  /// 对已有头像再裁剪/旋转；取消不改动原图。
  Future<void> _editAvatar(
    BuildContext context,
    AppState state,
    Baby baby,
  ) async {
    final path = state.attachmentStore.absolutePathSync(baby.avatarPath);
    if (path.isEmpty) return;
    Uint8List raw;
    try {
      raw = await File(path).readAsBytes();
    } catch (_) {
      if (context.mounted) {
        showToast(context, tr('这张图片读不出来，请换一张'), error: true);
      }
      return;
    }
    final source = await compute(
      prepareAvatarSourceTask,
      AvatarPrepRequest(raw, maxSide: 512),
    );
    if (!context.mounted) return;
    if (source == null) {
      showToast(context, tr('这张图片读不出来，请换一张'), error: true);
      return;
    }
    await _openAvatarEditor(context, state, baby, source);
  }

  Future<void> _openAvatarEditor(
    BuildContext context,
    AppState state,
    Baby baby,
    AvatarSourceImage source,
  ) async {
    final bytes = await showAvatarEditor(
      context,
      source: source.bytes,
      imageWidth: source.width,
      imageHeight: source.height,
    );
    if (bytes == null || !context.mounted) return;
    final err = await state.saveBabyAvatar(baby, bytes);
    if (!context.mounted) return;
    showToast(context, err ?? tr('头像已更新'), error: err != null);
  }

  Future<void> _removeAvatar(
    BuildContext context,
    AppState state,
    Baby baby,
  ) async {
    await state.removeBabyAvatar(baby);
    if (context.mounted) showToast(context, tr('已移除照片'));
  }

  /// 新建 / 编辑宝宝档案。已出生填出生日期，未出生只填预产期，二者互斥。
  Future<void> _openBabyDialog(
    BuildContext context,
    AppState state, {
    Baby? baby,
  }) async {
    final nameCtrl = TextEditingController(text: baby?.name ?? '');
    var gender = baby?.gender ?? '女宝';
    var unborn = baby != null &&
        baby.birth.isEmpty &&
        baby.dueDate.isNotEmpty &&
        DateTime.tryParse(baby.dueDate) != null &&
        !DateTime.tryParse(baby.dueDate)!.isBefore(
          DateTime(state.now.year, state.now.month, state.now.day),
        );
    var birth = baby?.birth ?? '';
    var dueDate = baby?.dueDate ?? '';
    if (unborn) birth = '';
    var error = '';
    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) {
          final t = ctx.tokens;
          return AlertDialog(
            title: Text(
              baby == null ? tr('新建宝宝档案') : tr('编辑宝宝档案'),
            ),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextField(
                    controller: nameCtrl,
                    autofocus: baby == null,
                    decoration: InputDecoration(
                      labelText: tr('名字'),
                      hintText: tr('如：芽芽'),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      for (final g in const ['女宝', '男宝']) ...[
                        ChoiceChip(
                          label: Text(displayAttr(g)),
                          selected: gender == g,
                          onSelected: (_) => setLocal(() => gender = g),
                        ),
                        const SizedBox(width: 8),
                      ],
                    ],
                  ),
                  const SizedBox(height: 12),
                  SegmentedButton<bool>(
                    segments: [
                      ButtonSegment(value: false, label: Text(tr('已出生'))),
                      ButtonSegment(value: true, label: Text(tr('未出生'))),
                    ],
                    selected: {unborn},
                    onSelectionChanged: (sel) => setLocal(() {
                      unborn = sel.first;
                      error = '';
                      birth = '';
                      dueDate = '';
                    }),
                  ),
                  const SizedBox(height: 8),
                  if (!unborn)
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            birth.isEmpty
                                ? tr('未填出生日期')
                                : tr('出生 {date}', {'date': birth}),
                            style: YayaText.body(t, 12.5, color: t.muted),
                          ),
                        ),
                        TextButton(
                          onPressed: () async {
                            final now = state.now;
                            final picked = await showDatePicker(
                              context: ctx,
                              initialDate: parseDayKey(birth) ?? now,
                              firstDate: DateTime(now.year - 10),
                              lastDate: now,
                              helpText: tr('选择出生日期'),
                            );
                            if (picked != null) {
                              setLocal(() => birth = calendarKey(picked));
                            }
                          },
                          child: Text(tr('选择日期')),
                        ),
                        if (birth.isNotEmpty)
                          TextButton(
                            onPressed: () => setLocal(() {
                              birth = '';
                            }),
                            child: Text(tr('清除')),
                          ),
                      ],
                    ),
                  const SizedBox(height: 2),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          dueDate.isEmpty
                              ? (unborn
                                  ? tr('请选择预产期')
                                  : tr('未填预产期（早产儿可填）'))
                              : tr('预产期 {date}', {'date': dueDate}),
                          style: YayaText.body(t, 12.5, color: t.muted),
                        ),
                      ),
                      TextButton(
                        onPressed: () async {
                          final now = state.now;
                          final today = DateTime(now.year, now.month, now.day);
                          final bDate = DateTime.tryParse(birth);
                          final DateTime first;
                          final DateTime last;
                          if (unborn) {
                            first = today;
                            last = DateTime(now.year + 1, 12, 31);
                          } else {
                            // 已出生时预产期仅作早产补充，必须早于出生日期。
                            final ref = bDate ?? today;
                            first = DateTime(ref.year - 2, ref.month, ref.day);
                            last = ref.subtract(const Duration(days: 1));
                          }
                          final currentDue = DateTime.tryParse(dueDate);
                          var initial = currentDue ?? last;
                          if (initial.isBefore(first)) initial = first;
                          if (initial.isAfter(last)) initial = last;
                          final picked = await showDatePicker(
                            context: ctx,
                            initialDate: initial,
                            firstDate: first,
                            lastDate: last,
                            helpText: tr('选择预产期'),
                          );
                          if (picked != null) {
                            setLocal(() => dueDate = calendarKey(picked));
                          }
                        },
                        child: Text(tr('选择日期')),
                      ),
                      if (dueDate.isNotEmpty)
                        TextButton(
                          onPressed: () => setLocal(() => dueDate = ''),
                          child: Text(tr('清除')),
                        ),
                    ],
                  ),
                  if (error.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Text(
                      error,
                      style: TextStyle(
                        color: Theme.of(ctx).colorScheme.error,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: Text(tr('取消')),
              ),
              FilledButton(
                onPressed: () async {
                  final name = nameCtrl.text.trim();
                  String? err;
                  if (unborn && dueDate.isEmpty) {
                    err = tr('请选择预产期');
                  } else if (baby == null) {
                    err = await state.addBaby(
                      name: name,
                      birth: unborn ? '' : birth,
                      dueDate: dueDate,
                      gender: gender,
                    );
                  } else {
                    err = await state.updateBaby(
                      Baby(
                        id: baby.id,
                        name: name,
                        gender: gender,
                        birth: unborn ? '' : birth,
                        dueDate: dueDate,
                        avatarPath: baby.avatarPath,
                        color: baby.color,
                        sortOrder: baby.sortOrder,
                      ),
                    );
                  }
                  if (!ctx.mounted) return;
                  if (err != null) {
                    setLocal(() => error = err!);
                    return;
                  }
                  Navigator.pop(ctx, true);
                },
                child: Text(tr('保存')),
              ),
            ],
          );
        },
      ),
    );
    nameCtrl.dispose();
    if (saved == true && context.mounted) {
      showToast(
        context,
        baby == null ? tr('已新建宝宝档案') : tr('已保存宝宝档案'),
      );
    }
  }

  Future<void> _confirmDeleteBaby(
    BuildContext context,
    AppState state,
    Baby baby,
  ) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(tr('删除宝宝档案？')),
        content: Text(
          tr('「{name}」的记录、里程碑与上次用量会一并删除，无法恢复。', {
            'name': baby.name,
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
    if (ok != true || !context.mounted) return;
    final err = await state.deleteBaby(baby.id);
    if (!context.mounted) return;
    showToast(
      context,
      err ?? tr('已删除：{name}', {'name': baby.name}),
      error: err != null,
    );
  }

  Future<void> _openMemberDialog(BuildContext context, AppState state) async {
    final nameCtrl = TextEditingController();
    final roleCtrl = TextEditingController(text: tr('家人'));
    var error = '';
    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          title: Text(tr('添加家庭成员')),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextField(
                  controller: nameCtrl,
                  autofocus: true,
                  decoration: InputDecoration(
                    labelText: tr('名字'),
                    hintText: tr('如：奶奶'),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: roleCtrl,
                  decoration: InputDecoration(
                    labelText: tr('称呼 / 分工'),
                    hintText: tr('如：主带、夜班'),
                  ),
                ),
                if (error.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text(
                    error,
                    style: TextStyle(
                      color: Theme.of(ctx).colorScheme.error,
                      fontSize: 12,
                    ),
                  ),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(tr('取消')),
            ),
            FilledButton(
              onPressed: () async {
                final err = await state.addFamilyMember(
                  nameCtrl.text,
                  role: roleCtrl.text,
                );
                if (!ctx.mounted) return;
                if (err != null) {
                  setLocal(() => error = err);
                  return;
                }
                Navigator.pop(ctx, true);
              },
              child: Text(tr('添加')),
            ),
          ],
        ),
      ),
    );
    nameCtrl.dispose();
    roleCtrl.dispose();
    if (saved == true && context.mounted) {
      showToast(context, tr('已添加家庭成员'));
    }
  }

  Future<void> _confirmDeleteMember(
    BuildContext context,
    AppState state,
    FamilyMember member,
  ) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(tr('删除家庭成员？')),
        content: Text(
          tr('删除「{name}」不影响历史记录，只从记录人列表移除。', {
            'name': member.name,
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
    if (ok != true || !context.mounted) return;
    final err = await state.removeFamilyMember(member.id);
    if (!context.mounted) return;
    showToast(
      context,
      err ?? tr('已删除：{name}', {'name': member.name}),
      error: err != null,
    );
  }

  String _themeNote(AppState state) {
    final choice = state.themeChoice;
    if (choice == 'auto') {
      final dark =
          WidgetsBinding.instance.platformDispatcher.platformBrightness ==
          Brightness.dark;
      return tr('跟随系统：{desc}。', {
        'desc': dark ? tr('系统深色 → 夜览') : tr('系统浅色 → 暖砂'),
      });
    }
    final tokens = AppTokens.byId(choice);
    return tr('当前：{name}。四套主题共用同一组组件令牌。', {
      'name': tr(tokens.name),
    });
  }
}

class _Fact extends StatelessWidget {
  const _Fact({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(value, style: YayaText.mono(t, 15, weight: FontWeight.w600)),
        const SizedBox(height: 2),
        Text(label, style: YayaText.body(t, 10.5, color: t.muted)),
      ],
    );
  }
}

class _SegmentButton extends StatelessWidget {
  const _SegmentButton({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 9),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected ? t.accentSoft : t.surface,
          border: Border.all(color: selected ? t.accentStrong : t.border),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Text(
          label,
          style: YayaText.body(
            t,
            12,
            weight: selected ? FontWeight.w600 : FontWeight.w400,
            color: selected ? t.accentStrong : t.fg,
          ),
        ),
      ),
    );
  }
}

typedef ThemeOption = (String, String);

const List<ThemeOption> kThemeOptions = [
  ('light', '暖砂'),
  ('cool', '青岚'),
  ('night', '夜览'),
  ('forest', '松影'),
  ('auto', '系统'),
];

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Padding(
      padding: const EdgeInsets.only(left: 3, bottom: 7, top: 2),
      child: Text(
        text,
        style: YayaText.body(t, 11.5, color: t.muted, weight: FontWeight.w600),
      ),
    );
  }
}

/// 设置页里默认收起的卡片，点标题展开；家庭成员、健康提醒数值等都用它。
class _FoldCard extends StatefulWidget {
  const _FoldCard({
    required this.title,
    required this.meta,
    required this.child,
  });

  final String title;
  final String meta;
  final Widget child;

  @override
  State<_FoldCard> createState() => _FoldCardState();
}

class _FoldCardState extends State<_FoldCard> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Container(
      decoration: BoxDecoration(
        color: t.surface,
        border: Border.all(color: t.border),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: () => setState(() => _open = !_open),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(13, 12, 10, 12),
              child: Row(
                children: [
                  Expanded(
                    child: Text(widget.title, style: YayaText.display(t, 14.5)),
                  ),
                  Text(
                    widget.meta,
                    style: YayaText.mono(t, 10, color: t.muted),
                  ),
                  const SizedBox(width: 4),
                  Icon(
                    _open ? Icons.expand_less : Icons.expand_more,
                    size: 18,
                    color: t.muted,
                  ),
                ],
              ),
            ),
          ),
          if (_open)
            Padding(
              padding: const EdgeInsets.fromLTRB(13, 0, 13, 13),
              child: widget.child,
            ),
        ],
      ),
    );
  }
}

class _ThemeChip extends StatelessWidget {
  const _ThemeChip({
    required this.option,
    required this.selected,
    required this.onTap,
  });

  final ThemeOption option;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final preview = option.$1 == 'auto'
        ? AppTokens.sand
        : AppTokens.byId(option.$1);
    final previewDark = option.$1 == 'auto'
        ? AppTokens.night
        : AppTokens.byId(option.$1);
    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 7, horizontal: 4),
        decoration: BoxDecoration(
          color: selected ? t.accentSoft : t.surface,
          border: Border.all(
            color: selected ? t.accentStrong : t.border,
            width: selected ? 1.4 : 1,
          ),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 22,
              height: 22,
              decoration: BoxDecoration(
                gradient: option.$1 == 'auto'
                    ? LinearGradient(
                        colors: [preview.bg, previewDark.bg],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      )
                    : null,
                color: option.$1 == 'auto' ? null : preview.bg,
                shape: BoxShape.circle,
                border: Border.all(color: preview.border),
              ),
              alignment: Alignment.center,
              child: Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(
                  color: preview.accent,
                  shape: BoxShape.circle,
                ),
              ),
            ),
            const SizedBox(height: 4),
            Text(
              tr(option.$2),
              maxLines: 1,
              style: YayaText.body(
                t,
                10,
                color: selected ? t.accentStrong : t.muted,
                weight: selected ? FontWeight.w600 : FontWeight.w400,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 设置页的一行开关：标题 + 一句说明 + 开关。
class _NotifySwitch extends StatelessWidget {
  const _NotifySwitch({
    required this.title,
    required this.note,
    required this.value,
    required this.onChanged,
  });

  final String title;
  final String note;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: YayaText.body(t, 13)),
                const SizedBox(height: 1),
                Text(
                  note,
                  style: YayaText.body(t, 11, color: t.muted, height: 1.45),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Switch(
            value: value,
            onChanged: onChanged,
            materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
          ),
        ],
      ),
    );
  }
}
