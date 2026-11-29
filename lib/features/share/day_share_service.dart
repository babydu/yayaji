import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/share/day_share_options.dart';
import '../../core/share/day_share_text.dart';
import '../../data/models/baby.dart';
import '../../data/models/entry.dart';
import 'day_share_card.dart';

/// 长图渲染的目标上限：超过这个像素高度就降低像素比，
/// 避免低端机在 `toImage` 时申请过大的纹理。
const double _kMaxImagePixels = 9000;

/// 分享一天：文字 + 长图一起交给系统分享面板。
///
/// 图片在离屏 Overlay 里按内容完整展开后渲染成 PNG，临时文件放缓存目录，
/// 分享面板关闭后立即删除；图片失败时自动降级为只分享文字。
/// 返回值表示这次分享是否带上了图片。
Future<bool> shareDayReport({
  required BuildContext context,
  required Baby? baby,
  required String dayKey,
  required List<Entry> entries,
  required bool isToday,
  required bool imperial,
  required Map<String, String> customLabels,
  required DayShareOptions options,
}) async {
  final text = buildDayShareText(
    dayKey: dayKey,
    babyName: baby?.name ?? '',
    entries: entries,
    isToday: isToday,
    imperial: imperial,
    customLabels: customLabels,
    options: options,
  );

  File? temp;
  final files = <XFile>[];
  final bytes = await _renderCard(
    context,
    baby: baby,
    dayKey: dayKey,
    entries: entries,
    isToday: isToday,
    imperial: imperial,
    customLabels: customLabels,
    options: options,
  );
  if (bytes != null) {
    try {
      final dir = await getTemporaryDirectory();
      temp = File(
        '${dir.path}/yayangji-share-$dayKey-'
        '${DateTime.now().millisecondsSinceEpoch}.png',
      );
      await temp.writeAsBytes(bytes, flush: true);
      files.add(XFile(temp.path, mimeType: 'image/png'));
    } catch (_) {
      temp = null;
      files.clear();
    }
  }

  final subject = text.split('\n').first;
  try {
    await SharePlus.instance.share(
      ShareParams(text: text, subject: subject, files: files),
    );
  } finally {
    try {
      if (temp != null && await temp.exists()) await temp.delete();
    } catch (_) {
      // 缓存文件清理尽力而为。
    }
  }
  return files.isNotEmpty;
}

/// 离屏渲染分享卡。失败返回 null，调用方自动降级为纯文字。
Future<Uint8List?> _renderCard(
  BuildContext context, {
  required Baby? baby,
  required String dayKey,
  required List<Entry> entries,
  required bool isToday,
  required bool imperial,
  required Map<String, String> customLabels,
  required DayShareOptions options,
}) async {
  final overlay = Overlay.maybeOf(context, rootOverlay: true);
  if (overlay == null) return null;

  final boundaryKey = GlobalKey();
  OverlayEntry? entry;
  try {
    // 先把页脚的应用图标解码进缓存，避免离屏截图时图标还没画出来。
    try {
      await precacheImage(
        const AssetImage('assets/images/app_icon.png'),
        context,
      );
    } catch (_) {
      // 图标资源缺失时不影响分享卡其余内容。
    }
    entry = OverlayEntry(
      // 只给 left/top，让高度不受屏幕限制：卡片内容多长就渲染多长。
      builder: (_) => Positioned(
        left: -10000,
        top: 0,
        child: Material(
          type: MaterialType.transparency,
          child: RepaintBoundary(
            key: boundaryKey,
            child: DayShareCard(
              baby: baby,
              dayKey: dayKey,
              entries: entries,
              isToday: isToday,
              imperial: imperial,
              customLabels: customLabels,
              options: options,
            ),
          ),
        ),
      ),
    );
    overlay.insert(entry);
    await _afterLayout();

    final boundary =
        boundaryKey.currentContext?.findRenderObject()
            as RenderRepaintBoundary?;
    if (boundary == null) return null;
    final height = boundary.size.height;
    // 内容越长，像素比越低：优先保证长图完整，而不是一屏的锐度。
    final ratio = height <= 0
        ? 2.0
        : (_kMaxImagePixels / height).clamp(1.0, 2.0).toDouble();
    ui.Image image;
    try {
      image = await boundary.toImage(pixelRatio: ratio);
    } catch (_) {
      image = await boundary.toImage(pixelRatio: 1);
    }
    try {
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      return data?.buffer.asUint8List();
    } finally {
      image.dispose();
    }
  } catch (_) {
    return null;
  } finally {
    entry?.remove();
    entry?.dispose();
  }
}

/// 等布局完成，再给头像等本地图片一点解码时间。
Future<void> _afterLayout() async {
  await WidgetsBinding.instance.endOfFrame.timeout(
    const Duration(seconds: 2),
    onTimeout: () {},
  );
  await Future<void>.delayed(const Duration(milliseconds: 40));
  WidgetsBinding.instance.scheduleFrame();
  await WidgetsBinding.instance.endOfFrame.timeout(
    const Duration(seconds: 2),
    onTimeout: () {},
  );
}
