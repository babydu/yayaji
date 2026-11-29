import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:image/image.dart' as img;

/// 头像裁剪状态。预览排版与最终裁切共用这一套参数
/// （见 [avatarPreviewLayout] / [avatarSourceSquare]），做到所见即所得。
///
/// [rotation] 为顺时针 90° 的次数（0–3）；[zoom] 为 1–3 倍；
/// [offsetX] / [offsetY] 以取景框边长为单位（0 为居中），超出范围会被夹紧。
@immutable
class AvatarCrop {
  const AvatarCrop({
    this.rotation = 0,
    this.zoom = 1,
    this.offsetX = 0,
    this.offsetY = 0,
  });

  final int rotation;
  final double zoom;
  final double offsetX;
  final double offsetY;

  static const AvatarCrop initial = AvatarCrop();

  /// 夹紧到合法范围：旋转取模、缩放 1–3、平移不露出取景框外的空白。
  AvatarCrop clamped(int imageWidth, int imageHeight) {
    final z = zoom.clamp(1.0, 3.0).toDouble();
    final r = rotation % 4;
    final rw = (r.isOdd ? imageHeight : imageWidth).toDouble();
    final rh = (r.isOdd ? imageWidth : imageHeight).toDouble();
    final short = math.min(rw, rh);
    if (short <= 0) return AvatarCrop(rotation: r, zoom: z);
    // 预览里图片是 cover 铺满取景框，可平移的最大量随缩放线性增加。
    final maxX = (rw / short * z - 1) / 2;
    final maxY = (rh / short * z - 1) / 2;
    return AvatarCrop(
      rotation: r,
      zoom: z,
      offsetX: offsetX.clamp(-maxX, maxX).toDouble(),
      offsetY: offsetY.clamp(-maxY, maxY).toDouble(),
    );
  }

  /// 顺时针转 90°：[delta] 为 1 顺时针、-1 逆时针。平移量跟着一起转，
  /// 避免转完之后取景框里的内容突然跑偏。
  AvatarCrop rotated(int delta) {
    final c = this;
    final clockwise = delta > 0;
    return AvatarCrop(
      rotation: c.rotation + delta,
      zoom: c.zoom,
      offsetX: clockwise ? -c.offsetY : c.offsetY,
      offsetY: clockwise ? c.offsetX : -c.offsetX,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AvatarCrop &&
          other.rotation == rotation &&
          other.zoom == zoom &&
          other.offsetX == offsetX &&
          other.offsetY == offsetY;

  @override
  int get hashCode => Object.hash(rotation, zoom, offsetX, offsetY);

  @override
  String toString() =>
      'AvatarCrop(rotation: $rotation, zoom: $zoom, '
      'offsetX: $offsetX, offsetY: $offsetY)';
}

/// 预览排版：已按 [AvatarCrop.rotation] 旋转后的图片，在正方形取景框中的位置与尺寸。
@immutable
class AvatarPreviewLayout {
  const AvatarPreviewLayout({
    required this.left,
    required this.top,
    required this.width,
    required this.height,
  });

  final double left;
  final double top;
  final double width;
  final double height;
}

/// 计算预览图在边长 [viewport] 的正方形取景框里的排版。
/// 旋转后的图片按 cover 铺满取景框，再叠加 [crop] 的缩放与平移。
AvatarPreviewLayout avatarPreviewLayout({
  required int imageWidth,
  required int imageHeight,
  required double viewport,
  required AvatarCrop crop,
}) {
  final c = crop.clamped(imageWidth, imageHeight);
  final rw = (c.rotation.isOdd ? imageHeight : imageWidth).toDouble();
  final rh = (c.rotation.isOdd ? imageWidth : imageHeight).toDouble();
  if (rw <= 0 || rh <= 0 || viewport <= 0) {
    return AvatarPreviewLayout(
      left: 0,
      top: 0,
      width: math.max(viewport, 0.0),
      height: math.max(viewport, 0.0),
    );
  }
  final base = viewport / math.min(rw, rh);
  final scale = base * c.zoom;
  final width = rw * scale;
  final height = rh * scale;
  final dx = (c.offsetX * viewport)
      .clamp(-(width - viewport) / 2, (width - viewport) / 2)
      .toDouble();
  final dy = (c.offsetY * viewport)
      .clamp(-(height - viewport) / 2, (height - viewport) / 2)
      .toDouble();
  return AvatarPreviewLayout(
    left: (viewport - width) / 2 + dx,
    top: (viewport - height) / 2 + dy,
    width: width,
    height: height,
  );
}

/// 导出用的正方形裁剪区域，坐标位于「按 [AvatarCrop.rotation] 旋转后」的图片上。
@immutable
class AvatarSourceSquare {
  const AvatarSourceSquare({
    required this.x,
    required this.y,
    required this.side,
  });

  final int x;
  final int y;
  final int side;

  @override
  String toString() => 'AvatarSourceSquare($x, $y, $side)';
}

/// 把取景框里的画面换算成旋转后图片上的像素裁剪框。
AvatarSourceSquare avatarSourceSquare({
  required int imageWidth,
  required int imageHeight,
  required AvatarCrop crop,
}) {
  final c = crop.clamped(imageWidth, imageHeight);
  final rw = c.rotation.isOdd ? imageHeight : imageWidth;
  final rh = c.rotation.isOdd ? imageWidth : imageHeight;
  final short = math.min(rw, rh);
  if (short <= 0) {
    return const AvatarSourceSquare(x: 0, y: 0, side: 0);
  }
  // 可见边长 = 短边 / 缩放；与取景框实际像素尺寸无关，预览和导出天然一致。
  final side = (short / c.zoom).round().clamp(1, short).toInt();
  final cx = rw / 2 - c.offsetX * side;
  final cy = rh / 2 - c.offsetY * side;
  final x = (cx - side / 2).round().clamp(0, rw - side).toInt();
  final y = (cy - side / 2).round().clamp(0, rh - side).toInt();
  return AvatarSourceSquare(x: x, y: y, side: side);
}

/// 顺时针旋转 [turns] 个 90°。方向与预览的 `RotatedBox(quarterTurns:)` 一致。
img.Image rotateAvatarQuarters(img.Image source, int turns) {
  final n = turns % 4;
  if (n == 0) return img.Image.from(source);
  return img.copyRotate(source, angle: 90.0 * n);
}

/// 编辑器用的预览源：摆正后的 JPEG 字节与像素尺寸。
@immutable
class AvatarSourceImage {
  const AvatarSourceImage({
    required this.bytes,
    required this.width,
    required this.height,
  });

  final Uint8List bytes;
  final int width;
  final int height;
}

/// 编辑器用的预览源：拆掉 EXIF 方向、长边缩到 [maxSide] 以内，重新编码成 JPEG。
/// 返回 null 表示图片读不出来。
AvatarSourceImage? prepareAvatarSource(Uint8List input, {int maxSide = 1024}) {
  if (input.isEmpty) return null;
  final decoded = img.decodeImage(input);
  if (decoded == null) return null;
  final upright = img.bakeOrientation(decoded);
  final longSide = math.max(upright.width, upright.height);
  final sized = longSide > maxSide
      ? img.copyResize(
          upright,
          width: upright.width >= upright.height ? maxSide : null,
          height: upright.height > upright.width ? maxSide : null,
          interpolation: img.Interpolation.average,
        )
      : upright;
  return AvatarSourceImage(
    bytes: Uint8List.fromList(img.encodeJpg(sized, quality: 90)),
    width: sized.width,
    height: sized.height,
  );
}

/// 头像统一处理：按 [crop] 旋转 → 裁正方形 → [size]×[size] → JPEG q=[quality]。
/// 默认参数等价于「居中裁正方形」；读不出来的图片返回 null。
Uint8List? encodeAvatar(
  Uint8List input, {
  int size = 256,
  int quality = 82,
  AvatarCrop crop = AvatarCrop.initial,
}) {
  if (input.isEmpty) return null;
  final decoded = img.decodeImage(input);
  if (decoded == null) return null;

  // 手机竖拍常见 EXIF 旋转，先摆正再裁，避免头像躺倒。
  final upright = img.bakeOrientation(decoded);
  final rotated = rotateAvatarQuarters(upright, crop.rotation);
  final square = avatarSourceSquare(
    imageWidth: upright.width,
    imageHeight: upright.height,
    crop: crop,
  );
  if (square.side <= 0) return null;

  final cropped = img.copyCrop(
    rotated,
    x: square.x,
    y: square.y,
    width: square.side,
    height: square.side,
  );
  final resized = img.copyResize(
    cropped,
    width: size,
    height: size,
    interpolation: img.Interpolation.average,
  );
  return Uint8List.fromList(img.encodeJpg(resized, quality: quality));
}

/// `compute` 只接受单个参数，所以把预览源的入参包一层。
@immutable
class AvatarPrepRequest {
  const AvatarPrepRequest(this.bytes, {this.maxSide = 1024});

  final Uint8List bytes;
  final int maxSide;
}

/// 在 isolate 里生成编辑器预览源。
AvatarSourceImage? prepareAvatarSourceTask(AvatarPrepRequest request) =>
    prepareAvatarSource(request.bytes, maxSide: request.maxSide);

/// 导出请求：同样是为了在 isolate 里跑裁切。
@immutable
class AvatarEncodeRequest {
  const AvatarEncodeRequest({
    required this.bytes,
    required this.crop,
    this.size = 256,
    this.quality = 82,
  });

  final Uint8List bytes;
  final AvatarCrop crop;
  final int size;
  final int quality;
}

/// 在 isolate 里完成最终裁切与压缩。
Uint8List? encodeAvatarTask(AvatarEncodeRequest request) => encodeAvatar(
  request.bytes,
  size: request.size,
  quality: request.quality,
  crop: request.crop,
);
