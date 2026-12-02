import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../core/media/avatar_image.dart';
import '../../core/theme/tokens.dart';
import '../../core/theme/yaya_theme.dart';
import '../../l10n/tr.dart';
import '../../widgets/m_toast.dart';

/// 打开头像编辑器。返回裁好的 256×256 JPEG；取消或读不出来时返回 null。
Future<Uint8List?> showAvatarEditor(
  BuildContext context, {
  required Uint8List source,
  required int imageWidth,
  required int imageHeight,
}) {
  return showModalBottomSheet<Uint8List>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    // 编辑区自己要处理拖动/缩放，别让面板跟着手指往下缩。
    enableDrag: false,
    backgroundColor: context.tokens.surface,
    builder: (_) => AvatarEditorSheet(
      source: source,
      imageWidth: imageWidth,
      imageHeight: imageHeight,
    ),
  );
}

/// 方形取景框 + 双指缩放（1–3×）+ 拖动 + 左右旋转 90° + 重置。
/// 预览排版与最终裁切共用 [avatarPreviewLayout] / [avatarSourceSquare]。
class AvatarEditorSheet extends StatefulWidget {
  const AvatarEditorSheet({
    super.key,
    required this.source,
    required this.imageWidth,
    required this.imageHeight,
  });

  final Uint8List source;
  final int imageWidth;
  final int imageHeight;

  @override
  State<AvatarEditorSheet> createState() => _AvatarEditorSheetState();
}

class _AvatarEditorSheetState extends State<AvatarEditorSheet> {
  AvatarCrop _crop = AvatarCrop.initial;
  AvatarCrop _gestureStart = AvatarCrop.initial;
  double _gestureZoom = 1;
  Offset _gestureFocal = Offset.zero;
  bool _saving = false;

  AvatarCrop get _safe => _crop.clamped(widget.imageWidth, widget.imageHeight);

  void _setCrop(AvatarCrop next) {
    setState(() => _crop = next.clamped(widget.imageWidth, widget.imageHeight));
  }

  void _onScaleStart(ScaleStartDetails details) {
    _gestureStart = _safe;
    _gestureZoom = _gestureStart.zoom;
    _gestureFocal = details.localFocalPoint;
  }

  void _onScaleUpdate(ScaleUpdateDetails details, double viewport) {
    final center = Offset(viewport / 2, viewport / 2);
    final startFocal = (_gestureFocal - center) / viewport;
    final nowFocal = (details.localFocalPoint - center) / viewport;
    final zoom = (_gestureZoom * details.scale).clamp(1.0, 3.0).toDouble();
    final factor = zoom / _gestureZoom;
    // 以两指焦点为锚点：焦点底下的画面在缩放过程中保持不动。
    final anchorX = startFocal.dx - _gestureStart.offsetX;
    final anchorY = startFocal.dy - _gestureStart.offsetY;
    _setCrop(
      AvatarCrop(
        rotation: _gestureStart.rotation,
        zoom: zoom,
        offsetX: nowFocal.dx - anchorX * factor,
        offsetY: nowFocal.dy - anchorY * factor,
      ),
    );
  }

  void _rotate(int delta) => _setCrop(_safe.rotated(delta));

  void _setZoom(double zoom) => _setCrop(
    AvatarCrop(
      rotation: _safe.rotation,
      zoom: zoom,
      offsetX: _safe.offsetX,
      offsetY: _safe.offsetY,
    ),
  );

  Future<void> _save() async {
    if (_saving) return;
    setState(() => _saving = true);
    final bytes = await compute(
      encodeAvatarTask,
      AvatarEncodeRequest(bytes: widget.source, crop: _safe),
    );
    if (!mounted) return;
    if (bytes == null) {
      setState(() => _saving = false);
      showToast(context, tr('头像处理失败，请换一张图片再试'), error: true);
      return;
    }
    Navigator.pop(context, bytes);
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final screen = MediaQuery.sizeOf(context);
    final viewport = math
        .min(screen.width - 40, 320.0)
        .clamp(160.0, 320.0)
        .toDouble();
    final zoom = _safe.zoom;

    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: screen.height * 0.9),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SizedBox(height: 10),
          Container(
            width: 40,
            height: 4,
            decoration: BoxDecoration(
              color: t.border,
              borderRadius: BorderRadius.circular(99),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 8, 2),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(tr('编辑头像'), style: YayaText.display(t, 21)),
                      const SizedBox(height: 3),
                      Text(
                        tr('双指缩放、拖动调整位置，可左右转 90°'),
                        style: YayaText.body(t, 12.5, color: t.muted),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: tr('重置'),
                  onPressed: _saving ? null : () => _setCrop(AvatarCrop.initial),
                  icon: const Icon(Icons.restart_alt, size: 21),
                ),
              ],
            ),
          ),
          Flexible(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(child: _buildPreview(t, viewport)),
                  const SizedBox(height: 8),
                  Text(
                    tr(
                      '头像最终以圆形显示，取景框内的内容都会保留；'
                      '保存前不会改动原照片。',
                    ),
                    textAlign: TextAlign.center,
                    style: YayaText.body(t, 11, color: t.muted, height: 1.5),
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Text(
                        tr('缩放'),
                        style: YayaText.body(t, 12, color: t.muted),
                      ),
                      Expanded(
                        child: Slider(
                          key: const ValueKey('avatar-zoom'),
                          value: zoom,
                          min: 1,
                          max: 3,
                          divisions: 20,
                          label: '${zoom.toStringAsFixed(1)}×',
                          onChanged: _saving ? null : _setZoom,
                        ),
                      ),
                      Text(
                        '${zoom.toStringAsFixed(1)}×',
                        style: YayaText.mono(t, 12, color: t.muted),
                      ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Wrap(
                    alignment: WrapAlignment.center,
                    spacing: 10,
                    runSpacing: 8,
                    children: [
                      OutlinedButton.icon(
                        onPressed: _saving ? null : () => _rotate(-1),
                        icon: const Icon(Icons.rotate_left, size: 18),
                        label: Text(tr('向左转')),
                        style: _outlined(t),
                      ),
                      OutlinedButton.icon(
                        onPressed: _saving ? null : () => _rotate(1),
                        icon: const Icon(Icons.rotate_right, size: 18),
                        label: Text(tr('向右转')),
                        style: _outlined(t),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
              child: Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: _saving ? null : () => Navigator.pop(context),
                      style: _outlined(
                        t,
                        padding: const EdgeInsets.symmetric(vertical: 12),
                      ),
                      child: Text(tr('取消')),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: FilledButton.icon(
                      key: const ValueKey('avatar-save'),
                      onPressed: _saving ? null : _save,
                      icon: _saving
                          ? const SizedBox(
                              width: 15,
                              height: 15,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.check, size: 18),
                      label: Text(
                        _saving ? tr('保存中…') : tr('保存头像'),
                      ),
                      style: FilledButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  ButtonStyle _outlined(
    AppTokens t, {
    EdgeInsetsGeometry? padding,
  }) => OutlinedButton.styleFrom(
    side: BorderSide(color: t.border),
    foregroundColor: t.fg,
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
    padding: padding ?? const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
  );

  Widget _buildPreview(AppTokens t, double viewport) {
    final crop = _safe;
    final layout = avatarPreviewLayout(
      imageWidth: widget.imageWidth,
      imageHeight: widget.imageHeight,
      viewport: viewport,
      crop: crop,
    );
    return Semantics(
      label: tr('头像预览，双指缩放，单指拖动调整位置'),
      child: GestureDetector(
        key: const ValueKey('avatar-preview'),
        behavior: HitTestBehavior.opaque,
        onScaleStart: _onScaleStart,
        onScaleUpdate: (details) => _onScaleUpdate(details, viewport),
        child: Container(
          width: viewport,
          height: viewport,
          decoration: BoxDecoration(
            color: t.bg,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: t.borderStrong.withValues(alpha: 0.45),
            ),
          ),
          clipBehavior: Clip.antiAlias,
          child: Stack(
            clipBehavior: Clip.hardEdge,
            children: [
              Positioned(
                left: layout.left,
                top: layout.top,
                width: layout.width,
                height: layout.height,
                child: RotatedBox(
                  quarterTurns: crop.rotation,
                  child: Image.memory(
                    widget.source,
                    fit: BoxFit.fill,
                    gaplessPlayback: true,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
