import 'package:flutter/material.dart';

import '../core/theme/tokens.dart';
import '../l10n/tr.dart';

/// 轻提示：成功用短提示，带撤销时停留 4 秒，失败提示停留更久。
/// 统一走 ScaffoldMessenger，先把上一条顶掉，避免叠罗汉。
void showToast(
  BuildContext context,
  String text, {
  String? actionLabel,
  VoidCallback? onAction,
  bool error = false,
}) {
  final messenger = ScaffoldMessenger.of(context);
  messenger.hideCurrentSnackBar();
  final t = context.tokens;
  messenger.showSnackBar(
    SnackBar(
      content: Text(error ? tr('未保存：{text}', {'text': text}) : text),
      duration: Duration(seconds: error ? 6 : (actionLabel == null ? 2 : 4)),
      action: actionLabel == null
          ? null
          : SnackBarAction(
              label: actionLabel,
              textColor: t.surface,
              onPressed: onAction ?? () {},
            ),
    ),
  );
}
