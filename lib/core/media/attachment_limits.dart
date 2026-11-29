import 'dart:math';

/// 与 Web 版 0.7.2 完全一致的取值，不要在这里单独调整。
class PhotoLimits {
  const PhotoLimits._();

  /// 长边 1600 对时间线缩略图与大图预览都够用。
  static const int longEdge = 1600;
  static const double quality = 0.8;
  static const double minQuality = 0.5;
  static const int maxBytes = 1200000;
  static const int maxSourceBytes = 40000000;
  static const int thumbEdge = 320;
  static const double thumbQuality = 0.72;
  static const int attempts = 5;
}

class VideoLimits {
  const VideoLimits._();

  /// 视频只做「选取 + 原样保存」，不转码、不抽帧。
  static const int maxBytes = 50000000;
}

/// 每条记录最多 6 个附件。
const int kMaxAttachments = 6;

/// 调用方只按 code 决定提示，避免把插件原始英文报错甩给用户。
const Map<String, String> kAttachmentMessages = {
  'empty': '文件是空的，请重新选择',
  'decode': '这张图片无法解码（可能是 HEIC 等不支持的格式），请换成 JPEG / PNG 后重试',
  'too_large_source': '原文件过大，请先压缩或换一张照片',
  'too_large': '压缩后仍超过体积上限，请换一张照片重试',
  'video_too_large': '视频超过 50 MB，暂不支持保存',
  'quota': '存储空间不足，附件未保存；已有记录未受影响',
  'write': '文件写入失败，附件未保存；已有记录未受影响',
  'unsupported': '当前安装包缺少文件插件，无法保存附件',
  'meta': '记录保存失败，附件已回滚',
  'not_found': '附件文件不存在或已被清理',
};

class AttachmentException implements Exception {
  const AttachmentException(this.code, [this.detail]);

  final String code;
  final Object? detail;

  String get message => kAttachmentMessages[code] ?? '附件操作失败';

  @override
  String toString() => 'AttachmentException($code)';
}

String attachmentErrorText(Object error) =>
    error is AttachmentException ? error.message : '附件操作失败';

String formatBytes(int bytes) {
  final n = bytes < 0 ? 0 : bytes;
  if (n < 1024) return '$n B';
  if (n < 1024 * 1024) return '${(n / 1024).toStringAsFixed(1)} KB';
  return '${(n / 1024 / 1024).toStringAsFixed(2)} MB';
}

final _random = Random();

/// 只允许 ASCII 标识符进路径，杜绝 ../ 与中文路径差异。
String _seg(String value, String fallback) {
  final cleaned = value.replaceAll(RegExp(r'[^A-Za-z0-9_-]'), '');
  if (cleaned.isEmpty) return fallback;
  return cleaned.length <= 24 ? cleaned : cleaned.substring(0, 24);
}

String newAttachmentId([DateTime? now]) {
  final stamp = (now ?? DateTime.now()).millisecondsSinceEpoch.toRadixString(36);
  final tail = _random.nextInt(1 << 20).toRadixString(36).padLeft(4, '0');
  return 'a$stamp$tail';
}

String buildAttachmentPath(String babyId, String entryId, String id, String ext) =>
    'attachments/${_seg(babyId, 'baby')}/${_seg(entryId, 'entry')}/'
    '${_seg(id, 'a')}.${_seg(ext, 'bin')}';

/// 缩略图路径由主路径确定性推导，数据库不必额外存一份。
String thumbPathOf(String path) =>
    RegExp(r'\.(jpg|jpeg|png|webp)$', caseSensitive: false).hasMatch(path)
    ? path.replaceFirstMapped(
        RegExp(r'\.(jpg|jpeg|png|webp)$', caseSensitive: false),
        (m) => '_t.jpg',
      )
    : '${path}_t.jpg';

const Map<String, String> kExtByMime = {
  'image/jpeg': 'jpg',
  'image/png': 'png',
  'image/webp': 'webp',
  'video/mp4': 'mp4',
  'video/webm': 'webm',
  'video/quicktime': 'mov',
  'video/3gpp': '3gp',
  'video/x-matroska': 'mkv',
};

String extOfMime(String mime, {bool video = false}) =>
    kExtByMime[mime] ?? (video ? 'mp4' : 'jpg');
