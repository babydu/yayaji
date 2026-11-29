import 'package:flutter/foundation.dart';

/// 一条记录的照片 / 视频引用。数据库只存路径与元信息，二进制永远在文件里。
@immutable
class Attachment {
  const Attachment({
    required this.id,
    required this.entryId,
    required this.path,
    this.thumbPath = '',
    this.mime = '',
    this.width,
    this.height,
    this.bytes,
    required this.createdAt,
    this.inAlbum = true,
  });

  final String id;
  final String entryId;

  /// 相对应用私有目录的路径，如 `attachments/<babyId>/<entryId>/<id>.jpg`
  final String path;
  final String thumbPath;
  final String mime;
  final int? width;
  final int? height;
  final int? bytes;
  final int createdAt;

  /// 是否计入「成长相册」。老附件没有这个字段时按 true 处理。
  final bool inAlbum;

  bool get isVideo => mime.startsWith('video/');
  String get kind => isVideo ? 'video' : 'photo';
  int get size => bytes ?? 0;

  Attachment copyWith({
    String? entryId,
    String? path,
    String? thumbPath,
    int? width,
    int? height,
    int? bytes,
  }) {
    return Attachment(
      id: id,
      entryId: entryId ?? this.entryId,
      path: path ?? this.path,
      thumbPath: thumbPath ?? this.thumbPath,
      mime: mime,
      width: width ?? this.width,
      height: height ?? this.height,
      bytes: bytes ?? this.bytes,
      createdAt: createdAt,
      inAlbum: inAlbum,
    );
  }

  factory Attachment.fromMap(Map<String, Object?> row) {
    return Attachment(
      id: row['id'] as String,
      entryId: (row['entry_id'] as String?) ?? '',
      path: (row['path'] as String?) ?? '',
      thumbPath: (row['thumb_path'] as String?) ?? '',
      mime: (row['mime'] as String?) ?? '',
      width: row['width'] as int?,
      height: row['height'] as int?,
      bytes: row['bytes'] as int?,
      createdAt: (row['created_at'] as int?) ?? 0,
      inAlbum: (row['in_album'] as int?) != 0,
    );
  }

  Map<String, Object?> toMap() => {
    'id': id,
    'entry_id': entryId,
    'path': path,
    'thumb_path': thumbPath,
    'mime': mime,
    'width': width,
    'height': height,
    'bytes': bytes,
    'created_at': createdAt,
    'in_album': inAlbum ? 1 : 0,
  };
}
