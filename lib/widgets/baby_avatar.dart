import 'dart:io';

import 'package:flutter/material.dart';

import '../core/theme/tokens.dart';
import '../core/theme/yaya_theme.dart';
import '../data/models/baby.dart';
import '../state/app_scope.dart';

Color colorFromHex(String hex, Color fallback) {
  final value = hex.replaceFirst('#', '');
  if (value.length != 6 && value.length != 8) return fallback;
  final parsed = int.tryParse(value, radix: 16);
  if (parsed == null) return fallback;
  return Color(value.length == 6 ? (parsed | 0xFF000000) : parsed);
}

/// 头像：有照片用照片，没有则用宝宝色 + 名字首字（对齐 .baby-avatar 的回退策略）。
class BabyAvatar extends StatelessWidget {
  const BabyAvatar({super.key, required this.baby, this.size = 32});

  final Baby? baby;
  final double size;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final base = colorFromHex(baby?.color ?? '', t.accent);
    final name = baby?.name ?? '芽';
    final relative = baby?.avatarPath ?? '';
    // 数据库只存相对路径（与附件一致），渲染前按私有目录解析成绝对路径。
    final path = relative.isEmpty
        ? ''
        : (AppScope.maybeOf(context)?.attachmentStore.absolutePathSync(
                relative,
              ) ??
              relative);
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: Color.alphaBlend(base.withValues(alpha: 0.18), t.surface),
        shape: BoxShape.circle,
        border: Border.all(color: base.withValues(alpha: 0.35)),
      ),
      clipBehavior: Clip.antiAlias,
      child: path.isNotEmpty
          ? Image.file(
              File(path),
              fit: BoxFit.cover,
              width: size,
              height: size,
              errorBuilder: (_, _, _) => _initial(t, name, base),
            )
          : _initial(t, name, base),
    );
  }

  Widget _initial(AppTokens t, String name, Color base) => Text(
        name.isEmpty ? '芽' : name.substring(0, 1),
        style: YayaText.display(
          t,
          size * 0.44,
          weight: FontWeight.w600,
          color: Color.alphaBlend(base.withValues(alpha: 0.9), t.fg),
        ),
      );
}
