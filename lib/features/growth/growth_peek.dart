import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/media/attachment_limits.dart';
import '../../core/theme/tokens.dart';
import '../../core/theme/yaya_theme.dart';
import '../../data/attachment/attachment_store.dart';
import '../../data/models/baby_photo.dart';
import '../../l10n/formats.dart';
import '../../l10n/names.dart';
import '../../services/widget_bridge.dart';
import '../../state/app_scope.dart';
import '../../l10n/tr.dart';

/// 长按 logo 的「成长一瞥」：先长一棵小芽，有照片时随机翻到一张。
/// 返回值 true 表示用户点了「看成长相册」。
Future<bool?> showGrowthPeek(
  BuildContext context, {
  required List<BabyPhoto> photos,
  required AttachmentStore store,
}) {
  return showGeneralDialog<bool>(
    context: context,
    barrierDismissible: true,
    barrierLabel: tr('关闭'),
    barrierColor: Colors.black.withValues(alpha: 0.42),
    transitionDuration: const Duration(milliseconds: 180),
    pageBuilder: (context, _, _) =>
        _PeekDialog(photos: photos, store: store),
    transitionBuilder: (context, animation, _, child) {
      final curved = CurvedAnimation(
        parent: animation,
        curve: Curves.easeOutCubic,
      );
      return FadeTransition(
        opacity: curved,
        child: ScaleTransition(
          scale: Tween<double>(begin: 0.94, end: 1).animate(curved),
          child: child,
        ),
      );
    },
  );
}

/// 成长相册：当前宝宝所有记录附带的照片，按时间倒序。
Future<void> showGrowthAlbum(
  BuildContext context, {
  required List<BabyPhoto> photos,
  required AttachmentStore store,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => FractionallySizedBox(
      heightFactor: 0.84,
      child: _AlbumSheet(photos: photos, store: store),
    ),
  );
}

class _PeekDialog extends StatefulWidget {
  const _PeekDialog({required this.photos, required this.store});

  final List<BabyPhoto> photos;
  final AttachmentStore store;

  @override
  State<_PeekDialog> createState() => _PeekDialogState();
}

class _PeekDialogState extends State<_PeekDialog>
    with SingleTickerProviderStateMixin {
  late final AnimationController _grow = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1500),
  );

  late final BabyPhoto? _photo = widget.photos.isEmpty
      ? null
      : widget.photos[math.Random().nextInt(widget.photos.length)];

  @override
  void initState() {
    super.initState();
    _grow.forward();
  }

  @override
  void dispose() {
    _grow.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final photo = _photo;
    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 26, vertical: 24),
      backgroundColor: Colors.transparent,
      child: Container(
        padding: const EdgeInsets.fromLTRB(18, 14, 18, 16),
        decoration: BoxDecoration(
          color: t.surface,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: t.border.withValues(alpha: 0.6)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Text(tr('成长一瞥'), style: YayaText.display(t, 16)),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    widget.photos.isEmpty
                        ? tr('还没有照片')
                        : trn(
                            widget.photos.length,
                            '共 1 张照片',
                            '共 {n} 张照片',
                          ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: YayaText.body(t, 11, color: t.muted),
                  ),
                ),
                IconButton(
                  tooltip: tr('关闭'),
                  visualDensity: VisualDensity.compact,
                  onPressed: () => Navigator.of(context).pop(false),
                  icon: Icon(Icons.close, size: 18, color: t.muted),
                ),
              ],
            ),
            SizedBox(
              height: 116,
              child: AnimatedBuilder(
                animation: _grow,
                builder: (context, _) => CustomPaint(
                  painter: _SproutPainter(
                    accent: t.accent,
                    sprout: t.fg,
                    progress: _grow.value,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 6),
            if (photo == null)
              Text(
                tr(
                  '在记录里附上照片，就能在这里回看宝宝的成长瞬间——'
                  '照片只按时间整理，不受统计区间限制。',
                ),
                style: YayaText.body(t, 12, color: t.muted, height: 1.55),
              )
            else ...[
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: AspectRatio(
                  aspectRatio: 16 / 10,
                  child: _Photo(
                    photo: photo,
                    store: widget.store,
                    cacheWidth: 720,
                    fit: BoxFit.cover,
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                tr('{date} · {category}', {
                  'date': fmtFullDate(photo.dateTime),
                  'category': displayCategoryLabel(photo.category),
                }),
                style: YayaText.body(t, 12, height: 1.4),
              ),
            ],
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: Text(
                    photo == null
                        ? tr('先从记录里附一张照片吧。')
                        : tr('这是随机的旧照片，每次长按都可能不一样。'),
                    maxLines: 2,
                    style: YayaText.body(t, 10.5, color: t.muted, height: 1.4),
                  ),
                ),
                const SizedBox(width: 10),
                if (photo != null)
                  FilledButton(
                    onPressed: () => Navigator.of(context).pop(true),
                    child: Text(tr('看成长相册')),
                  )
                else
                  TextButton(
                    onPressed: () => Navigator.of(context).pop(false),
                    child: Text(tr('知道了')),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _AlbumSheet extends StatelessWidget {
  const _AlbumSheet({required this.photos, required this.store});

  final List<BabyPhoto> photos;
  final AttachmentStore store;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Container(
      decoration: BoxDecoration(
        color: t.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(18)),
      ),
      child: Column(
        children: [
          const SizedBox(height: 8),
          Container(
            width: 36,
            height: 4,
            decoration: BoxDecoration(
              color: t.border,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 8, 6),
            child: Row(
              children: [
                Text(tr('成长相册'), style: YayaText.display(t, 16)),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    trn(
                      photos.length,
                      '1 张 · 按记录时间倒序',
                      '{n} 张 · 按记录时间倒序',
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: YayaText.body(t, 11, color: t.muted),
                  ),
                ),
                IconButton(
                  tooltip: tr('关闭'),
                  visualDensity: VisualDensity.compact,
                  onPressed: () => Navigator.of(context).pop(),
                  icon: Icon(Icons.close, size: 18, color: t.muted),
                ),
              ],
            ),
          ),
          Expanded(
            child: photos.isEmpty
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text(
                        tr('还没有照片。记录时附上一张照片，就会出现在这里。'),
                        textAlign: TextAlign.center,
                        style: YayaText.body(
                          t,
                          12,
                          color: t.muted,
                          height: 1.5,
                        ),
                      ),
                    ),
                  )
                : GridView.builder(
                    padding: const EdgeInsets.fromLTRB(13, 4, 13, 24),
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 3,
                      mainAxisSpacing: 6,
                      crossAxisSpacing: 6,
                    ),
                    itemCount: photos.length,
                    itemBuilder: (context, index) {
                      final photo = photos[index];
                      return GestureDetector(
                        onTap: () => _openPhoto(context, photo, store),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              _Photo(
                                photo: photo,
                                store: store,
                                cacheWidth: 360,
                                fit: BoxFit.cover,
                              ),
                              Positioned(
                                left: 4,
                                bottom: 4,
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 4,
                                    vertical: 1,
                                  ),
                                  decoration: BoxDecoration(
                                    color: Colors.black.withValues(alpha: 0.5),
                                    borderRadius: BorderRadius.circular(4),
                                  ),
                                  child: Text(
                                    '${photo.dateTime.month}/${photo.dateTime.day}',
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 9,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

Future<void> _openPhoto(
  BuildContext context,
  BabyPhoto photo,
  AttachmentStore store,
) {
  final path = store.absolutePathSync(photo.attachment.path);
  final d = photo.dateTime;
  return showDialog<void>(
    context: context,
    barrierColor: Colors.black87,
    builder: (_) => Dialog.fullscreen(
      backgroundColor: Colors.black,
      child: Stack(
        children: [
          Positioned.fill(
            child: InteractiveViewer(
              minScale: 0.8,
              maxScale: 4,
              child: Center(
                child: Image.file(
                  File(path),
                  fit: BoxFit.contain,
                  errorBuilder: (_, _, _) => Text(
                    tr('这张照片打不开了'),
                    style: const TextStyle(color: Colors.white),
                  ),
                ),
              ),
            ),
          ),
          SafeArea(
            child: Column(
              children: [
                Align(
                  alignment: Alignment.topRight,
                  child: IconButton(
                    tooltip: tr('关闭'),
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close, color: Colors.white),
                  ),
                ),
                const Spacer(),
                TextButton.icon(
                  onPressed: () async {
                    final appState = AppScope.maybeOf(context);
                    if (appState == null) return;
                    final messenger = ScaffoldMessenger.of(context);
                    await appState.setSetting(
                      WidgetBridge.coverSettingKey,
                      photo.attachment.id,
                    );
                    if (context.mounted) {
                      Navigator.of(context).pop();
                    }
                    messenger
                      ..hideCurrentSnackBar()
                      ..showSnackBar(
                        SnackBar(
                          content: Text(tr('已设为桌面小部件封面')),
                          duration: const Duration(seconds: 2),
                        ),
                      );
                  },
                  icon: const Icon(Icons.widgets_outlined, color: Colors.white, size: 18),
                  label: Text(
                    tr('设为桌面小部件封面'),
                    style: const TextStyle(color: Colors.white),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
                  child: Text(
                    tr('{date} · {category}', {
                      'date': fmtFullDate(d),
                      'category': displayCategoryLabel(photo.category),
                    }),
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: Colors.white70, fontSize: 12),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}

class _Photo extends StatelessWidget {
  const _Photo({
    required this.photo,
    required this.store,
    required this.cacheWidth,
    required this.fit,
  });

  final BabyPhoto photo;
  final AttachmentStore store;
  final int cacheWidth;
  final BoxFit fit;

  @override
  Widget build(BuildContext context) {
    final relative = photo.attachment.thumbPath.isNotEmpty
        ? photo.attachment.thumbPath
        : thumbPathOf(photo.attachment.path);
    final path = store.absolutePathSync(relative);
    final t = context.tokens;
    return Image.file(
      File(path),
      fit: fit,
      cacheWidth: cacheWidth,
      gaplessPlayback: true,
      errorBuilder: (_, _, _) => Container(
        color: t.fgSoft,
        alignment: Alignment.center,
        child: Icon(Icons.broken_image_outlined, size: 18, color: t.muted),
      ),
    );
  }
}

/// 一株从土里长出来的小芽：茎先长，叶子随后弹出，最后轻轻摇一下。
class _SproutPainter extends CustomPainter {
  const _SproutPainter({
    required this.accent,
    required this.sprout,
    required this.progress,
  });

  final Color accent;
  final Color sprout;
  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    final p = progress.clamp(0.0, 1.0);
    final cx = size.width / 2;
    final ground = size.height * 0.82;
    final maxStem = size.height * 0.5;
    final stemP = Curves.easeOutCubic.transform(
      ((p - 0.05) / 0.55).clamp(0.0, 1.0),
    );
    final leafP = Curves.elasticOut.transform(
      ((p - 0.45) / 0.55).clamp(0.0, 1.0),
    );

    canvas.drawCircle(
      Offset(cx, size.height * 0.5),
      size.height * 0.42,
      Paint()..color = accent.withValues(alpha: 0.10),
    );

    final stemTop = Offset(cx, ground - maxStem * stemP);
    canvas.drawLine(
      Offset(cx, ground),
      stemTop,
      Paint()
        ..color = sprout
        ..strokeWidth = 2.4
        ..strokeCap = StrokeCap.round,
    );

    if (leafP <= 0.01) return;
    // 生长结束后（p>0.9）让叶子轻轻摆一下，一次就停，避免持续重绘。
    final sway = p > 0.9 ? math.sin((p - 0.9) * math.pi * 4) * 0.06 : 0.0;
    _leaf(
      canvas,
      stemTop.translate(-7.5 * leafP, 1.0),
      23 * leafP,
      18 * leafP,
      -0.45 + sway,
    );
    _leaf(
      canvas,
      stemTop.translate(7.5 * leafP, 1.0),
      23 * leafP,
      18 * leafP,
      0.45 + sway,
    );
  }

  void _leaf(Canvas canvas, Offset center, double w, double h, double angle) {
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(angle);
    canvas.drawOval(
      Rect.fromCenter(center: Offset.zero, width: w, height: h),
      Paint()..color = sprout,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _SproutPainter old) =>
      old.progress != progress || old.accent != accent || old.sprout != sprout;
}
