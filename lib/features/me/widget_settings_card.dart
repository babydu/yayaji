import 'dart:io';

import 'package:flutter/material.dart';

import '../../core/theme/tokens.dart';
import '../../core/theme/yaya_theme.dart';
import '../../l10n/tr.dart';
import '../../services/widget_bridge.dart';
import '../../state/app_scope.dart';
import '../../widgets/m_card.dart';
import '../../widgets/m_note.dart';
import '../../widgets/m_toast.dart';

/// 「我的 → 桌面小部件」入口：解释各类小部件能力与一键引导添加。
class WidgetSettingsCard extends StatelessWidget {
  const WidgetSettingsCard({super.key});

  Future<void> _pin(BuildContext context, String type) async {
    final bridge = AppScope.widgetsOf(context);
    if (bridge == null) {
      showToast(context, tr('当前平台暂不支持桌面小部件'));
      return;
    }
    final ok = await bridge.requestPinWidget(type);
    if (context.mounted) {
      showToast(context, ok ? tr('请按系统提示确认添加到桌面') : tr('请回到桌面长按芽芽记图标添加小部件'));
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return MCard(
      title: tr('桌面小部件'),
      meta: tr('数据只来自本机快照，不申请额外权限'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _item(
            context,
            t,
            icon: Icons.bolt_outlined,
            title: tr('快捷记录与今日统计'),
            desc: tr('一键打开喂奶、睡眠、换尿裤记录表单，并查看今日次数与时长'),
            type: WidgetBridge.typeQuick,
          ),
          const SizedBox(height: 10),
          _item(
            context,
            t,
            icon: Icons.cake_outlined,
            title: tr('年龄与纪念节点'),
            desc: tr('显示当前年龄，以及距满月（自然月对日）、百天、周岁等最近节点的倒计时'),
            type: WidgetBridge.typeAge,
          ),
          const SizedBox(height: 10),
          _item(
            context,
            t,
            icon: Icons.photo_library_outlined,
            title: tr('成长相册封面'),
            desc: tr('在桌面直接展示相册照片；点开照片详情可「设为桌面小部件封面」，点桌面照片直达相册'),
            type: WidgetBridge.typeAlbum,
          ),
          const SizedBox(height: 8),
          MNote(
            tr('小部件随记录变化自动刷新，年龄节点在每日凌晨更新；未同意隐私政策前桌面只显示初始化提示。'),
            plain: true,
          ),
        ],
      ),
    );
  }

  Widget _item(
    BuildContext context,
    AppTokens t, {
    required IconData icon,
    required String title,
    required String desc,
    required String type,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 22, color: t.accentStrong),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: YayaText.body(t, 12.5, weight: FontWeight.w600),
              ),
              const SizedBox(height: 2),
              Text(
                desc,
                style: YayaText.body(t, 11, color: t.muted, height: 1.45),
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        OutlinedButton(
          onPressed: Platform.isAndroid ? () => _pin(context, type) : null,
          style: OutlinedButton.styleFrom(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            minimumSize: Size.zero,
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          ),
          child: Text(tr('添加'), style: YayaText.body(t, 11)),
        ),
      ],
    );
  }
}
