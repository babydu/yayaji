import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:image/image.dart' as img;

import 'attachment_limits.dart';

/// 压缩结果只带回字节与尺寸；错误用 code 表达，
/// 这样跨 isolate 不会丢失中文提示（异常对象无法可靠传递）。
class CompressResult {
  const CompressResult({
    this.bytes,
    this.thumbBytes,
    this.width = 0,
    this.height = 0,
    this.errorCode = '',
  });

  final Uint8List? bytes;
  final Uint8List? thumbBytes;
  final int width;
  final int height;

  /// 空字符串表示成功，其余取值见 [kAttachmentMessages]。
  final String errorCode;

  bool get ok => errorCode.isEmpty && bytes != null;
}

class CompressedPhoto {
  const CompressedPhoto({
    required this.bytes,
    required this.thumbBytes,
    required this.width,
    required this.height,
  });

  final Uint8List bytes;
  final Uint8List thumbBytes;
  final int width;
  final int height;
}

/// 与 Web 版一致的压缩流程：
/// 长边 1600 / q=0.8，超过 1.2 MB 先把质量降到 0.5，再按 0.82 缩尺寸，最多 5 次；
/// 缩略图长边 320 / q=0.72；EXIF 方向在缩放前摆正；透明背景铺白。
CompressResult compressPhotoBytes(
  Uint8List input, {
  int longEdge = PhotoLimits.longEdge,
  double quality = PhotoLimits.quality,
  double minQuality = PhotoLimits.minQuality,
  int maxBytes = PhotoLimits.maxBytes,
  int maxSourceBytes = PhotoLimits.maxSourceBytes,
  int thumbEdge = PhotoLimits.thumbEdge,
  double thumbQuality = PhotoLimits.thumbQuality,
  int attempts = PhotoLimits.attempts,
}) {
  if (input.isEmpty) return const CompressResult(errorCode: 'empty');
  if (input.length > maxSourceBytes) {
    return const CompressResult(errorCode: 'too_large_source');
  }

  img.Image? decoded;
  try {
    decoded = _decode(input, longEdge);
  } catch (_) {
    decoded = null;
  }
  if (decoded == null || decoded.width <= 0 || decoded.height <= 0) {
    return const CompressResult(errorCode: 'decode');
  }

  img.Image baked;
  try {
    baked = img.bakeOrientation(decoded);
  } catch (_) {
    return const CompressResult(errorCode: 'decode');
  }

  final srcW = baked.width;
  final srcH = baked.height;
  final baseScale = min(1.0, longEdge / max(srcW, srcH));
  var scale = baseScale;
  var q = quality;
  Uint8List? encoded;
  var width = (srcW * scale).round();
  var height = (srcH * scale).round();

  for (var attempt = 1; attempt <= attempts; attempt++) {
    width = max(1, (srcW * scale).round());
    height = max(1, (srcH * scale).round());
    encoded = _encodeJpeg(_resize(baked, width, height), q);
    if (encoded.length <= maxBytes) break;
    if (q > minQuality) {
      q = max(minQuality, double.parse((q - 0.12).toStringAsFixed(2)));
    } else {
      scale *= 0.82;
    }
    if (attempt == attempts) encoded = null;
  }
  if (encoded == null) return const CompressResult(errorCode: 'too_large');

  final thumbScale = min(1.0, thumbEdge / max(srcW, srcH));
  final thumbBytes = _encodeJpeg(
    _resize(
      baked,
      max(1, (srcW * thumbScale).round()),
      max(1, (srcH * thumbScale).round()),
    ),
    thumbQuality,
  );

  return CompressResult(
    bytes: encoded,
    thumbBytes: thumbBytes,
    width: width,
    height: height,
  );
}

/// compute 的入口：只接收一个参数，常量取默认值。
CompressResult compressPhotoTask(Uint8List input) => compressPhotoBytes(input);

class PhotoCompressor {
  const PhotoCompressor._();

  /// 在后台 isolate 里压缩，避免大图解码卡住界面。
  static Future<CompressedPhoto> compress(Uint8List input) async {
    final result = await compute(compressPhotoTask, input);
    if (!result.ok) throw AttachmentException(result.errorCode);
    return CompressedPhoto(
      bytes: result.bytes!,
      thumbBytes: result.thumbBytes ?? Uint8List(0),
      width: result.width,
      height: result.height,
    );
  }
}

bool _isJpeg(Uint8List bytes) => bytes.length > 2 && bytes[0] == 0xff && bytes[1] == 0xd8;

/// JPEG 可按 1/2/4/8 降采样解码：大图先降一档，内存与耗时都省下来，
/// 只要降完仍不短于目标长边就不损失最终清晰度。其它格式退回整图解码。
img.Image? _decode(Uint8List bytes, int longEdge) {
  if (_isJpeg(bytes)) {
    try {
      final decoder = img.JpegDecoder();
      final info = decoder.startDecode(bytes);
      if (info != null && info.width > 0 && info.height > 0) {
        final longest = max(info.width, info.height);
        var scale = 1;
        while (scale < 8 && longest ~/ (scale * 2) >= longEdge) {
          scale *= 2;
        }
        if (scale > 1) {
          return img.JpegDecoder(scale: scale).decode(bytes);
        }
      }
    } catch (_) {
      // 交给下面的通用解码再试一次，失败则判为 decode。
    }
  }
  return img.decodeImage(bytes);
}

img.Image _resize(img.Image src, int width, int height) {
  if (width == src.width && height == src.height) return src;
  return img.copyResize(
    src,
    width: width,
    height: height,
    interpolation: img.Interpolation.average,
  );
}

Uint8List _encodeJpeg(img.Image image, double quality) {
  final q = (quality * 100).round().clamp(1, 100);
  if (!image.hasAlpha && image.numChannels != 2) {
    return img.encodeJpg(image, quality: q);
  }
  // JPEG 没有透明通道：先铺白底，避免 PNG 的透明区变黑。
  final canvas = img.Image(width: image.width, height: image.height, numChannels: 3);
  img.fill(canvas, color: img.ColorRgb8(255, 255, 255));
  img.compositeImage(canvas, image);
  return img.encodeJpg(canvas, quality: q);
}
