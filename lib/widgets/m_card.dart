import 'package:flutter/material.dart';

import '../core/theme/tokens.dart';
import '../core/theme/yaya_theme.dart';

/// 卡片：surface 底 + 极淡描边 + 16 圆角 + 15 内边距。
class MCard extends StatelessWidget {
  const MCard({
    super.key,
    this.title,
    this.meta,
    this.trailing,
    this.child,
    this.padding = const EdgeInsets.all(15),
  });

  final String? title;
  final String? meta;

  /// 标题右侧的轻量动作（如「搜索」），比 meta 更靠右。
  final Widget? trailing;
  final Widget? child;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final t =
        Theme.of(context).extension<TokensExtension>()?.tokens ??
        AppTokens.sand;
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: t.surface,
        // 描边比正文线更淡，卡片靠留白分块，不靠硬线切割。
        border: Border.all(color: t.border.withValues(alpha: 0.5)),
        borderRadius: BorderRadius.circular(16),
      ),
      padding: padding,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (title != null) ...[
            // meta 只做补充说明，宽度不够时省略，不能把标题挤溢出。
            LayoutBuilder(
              builder: (context, box) => Row(
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: [
                  Expanded(
                    child: Text(
                      title!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: YayaText.display(t, 15),
                    ),
                  ),
                  if (meta != null)
                    ConstrainedBox(
                      // 留出标题的位置：0.8 让常规字号下的长 meta 完整显示，
                      // 只有大字体放不下时才省略，不把整行撑溢出。
                      constraints: BoxConstraints(
                        maxWidth: box.maxWidth * 0.8,
                      ),
                      child: Text(
                        meta!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: YayaText.mono(t, 10.5, color: t.muted),
                      ),
                    ),
                  if (trailing != null) ...[
                    const SizedBox(width: 4),
                    trailing!,
                  ],
                ],
              ),
            ),
            const SizedBox(height: 9),
          ],
          ?child,
        ],
      ),
    );
  }
}

/// 间距：卡片之间统一 9。
class Gap {
  static const SizedBox v9 = SizedBox(height: 9);
  static const SizedBox v6 = SizedBox(height: 6);
  static const SizedBox v4 = SizedBox(height: 4);
  static const SizedBox v12 = SizedBox(height: 12);
  static const SizedBox h6 = SizedBox(width: 6);
  static const SizedBox h9 = SizedBox(width: 9);
}
