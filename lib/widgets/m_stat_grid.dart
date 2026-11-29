import 'package:flutter/material.dart';

import '../core/theme/tokens.dart';
import '../core/theme/yaya_theme.dart';

class MStat extends StatelessWidget {
  const MStat({super.key, required this.value, required this.label});

  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).extension<TokensExtension>()?.tokens ??
        AppTokens.sand;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
      decoration: BoxDecoration(
        // 统计格用底色区分层级，不再画框，减少卡片里的线条。
        color: t.fgSoft,
        borderRadius: BorderRadius.circular(11),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              value,
              maxLines: 1,
              style: YayaText.mono(t, 17.5, weight: FontWeight.w600, height: 1.15),
            ),
          ),
          const SizedBox(height: 3),
          Text(
            label,
            textAlign: TextAlign.center,
            maxLines: 2,
            style: YayaText.body(t, 10.5, color: t.muted, height: 1.3),
          ),
        ],
      ),
    );
  }
}

class MStatGrid extends StatelessWidget {
  const MStatGrid({super.key, required this.stats});

  final List<MStat> stats;

  @override
  Widget build(BuildContext context) {
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < stats.length; i++) ...[
            if (i > 0) const SizedBox(width: 6),
            Expanded(child: stats[i]),
          ],
        ],
      ),
    );
  }
}
