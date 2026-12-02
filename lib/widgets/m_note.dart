import 'package:flutter/material.dart';

import '../core/theme/tokens.dart';
import '../core/theme/yaya_theme.dart';
import '../l10n/tr.dart';
import '../state/app_scope.dart';

/// 提示条：默认虚线提示的实线近似（bg 底 + 细边），
/// [plain] 用于说明条（透明底 + 强边）。
///
/// 带 [hintId] 时，说明条会就地出现一个关闭按钮（先关掉 / 永久不再提示），
/// 状态按 id 独立持久化；隐藏后整条不占位。
class MNote extends StatelessWidget {
  const MNote(this.text, {super.key, this.plain = false, this.hintId});

  final String text;
  final bool plain;

  /// 说明的唯一 id，如 `today.overview`。为空表示不可关闭。
  final String? hintId;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).extension<TokensExtension>()?.tokens ??
        AppTokens.sand;
    final id = hintId;
    if (id != null && !AppScope.of(context).hintVisible(id)) {
      return const SizedBox.shrink();
    }
    final body = Text(
      text,
      style: YayaText.body(t, 11.5, color: t.muted, height: 1.5),
    );
    return Container(
      width: double.infinity,
      padding: EdgeInsets.fromLTRB(10, plain ? 7 : 9, id == null ? 10 : 2, plain ? 7 : 9),
      decoration: BoxDecoration(
        color: plain ? Colors.transparent : t.bg,
        border: Border.all(color: plain ? t.borderStrong : t.border),
        borderRadius: BorderRadius.circular(10),
      ),
      child: id == null
          ? body
          : Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: body),
                const SizedBox(width: 4),
                HintDismissButton(id),
              ],
            ),
    );
  }
}

/// 说明条旁的关闭操作：点一下选「先关掉」或「永久不再提示」。
class HintDismissButton extends StatelessWidget {
  const HintDismissButton(this.hintId, {super.key});

  final String hintId;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).extension<TokensExtension>()?.tokens ??
        AppTokens.sand;
    final state = AppScope.of(context);
    return PopupMenuButton<String>(
      key: ValueKey('hint-close-$hintId'),
      tooltip: tr('关闭这条说明'),
      padding: EdgeInsets.zero,
      onSelected: (v) => state.dismissHint(hintId, forever: v == 'never'),
      itemBuilder: (_) => [
        PopupMenuItem(
          value: 'off',
          height: 40,
          child: Text(tr('先关掉')),
        ),
        PopupMenuItem(
          value: 'never',
          height: 40,
          child: Text(tr('永久不再提示')),
        ),
      ],
      child: Padding(
        padding: const EdgeInsets.all(4),
        child: Icon(Icons.close, size: 13, color: t.muted),
      ),
    );
  }
}

/// 尚未进入开发的功能占位：明确写出属于哪个阶段，避免「点了没反应」。
class PhaseNote extends StatelessWidget {
  const PhaseNote({super.key, required this.phase, required this.text});

  final String phase;
  final String text;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).extension<TokensExtension>()?.tokens ??
        AppTokens.sand;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
      decoration: BoxDecoration(
        color: t.bg,
        border: Border.all(color: t.border),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: t.accentSoft,
                  borderRadius: BorderRadius.circular(5),
                ),
                child: Text(
                  phase,
                  style: YayaText.mono(t, 9.5, color: t.accentStrong),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(text, style: YayaText.body(t, 12, color: t.muted, height: 1.55)),
        ],
      ),
    );
  }
}
