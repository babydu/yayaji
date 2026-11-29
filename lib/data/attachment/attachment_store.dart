import 'dart:io';
import 'dart:typed_data';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../core/media/attachment_limits.dart';
import '../models/attachment.dart';

/// 附件文件仓库：应用私有目录 + 原子写（先写 .tmp 再改名）。
/// 数据库只存返回的相对路径，二进制不落库。
class AttachmentStore {
  AttachmentStore({Future<Directory> Function()? baseDirectory})
    : _baseDirectory = baseDirectory ?? getApplicationSupportDirectory;

  final Future<Directory> Function() _baseDirectory;
  Directory? _base;

  Future<Directory> base() async {
    final cached = _base;
    if (cached != null) return cached;
    try {
      final dir = await _baseDirectory();
      return _base = dir;
    } catch (e) {
      throw AttachmentException('write', e);
    }
  }

  Future<String> absolutePath(String relative) async =>
      p.join((await base()).path, relative);

  /// 同步解析相对路径；基准目录还没就绪时退回相对路径。
  /// 头像要同步画到界面上，不能等 FutureBuilder。
  String absolutePathSync(String relative) {
    final base = _base?.path;
    if (base == null || base.isEmpty || relative.isEmpty) return relative;
    return p.join(base, relative);
  }

  Future<bool> exists(String relative) async {
    if (relative.isEmpty) return false;
    try {
      return await File(await absolutePath(relative)).exists();
    } catch (_) {
      return false;
    }
  }

  Future<Attachment> putPhoto({
    required Uint8List bytes,
    Uint8List? thumbBytes,
    required String babyId,
    required String entryId,
    int? width,
    int? height,
    DateTime? now,
    bool inAlbum = true,
  }) async {
    if (bytes.isEmpty) throw const AttachmentException('empty');
    if (bytes.length > PhotoLimits.maxBytes) {
      throw const AttachmentException('too_large');
    }
    final stamp = now ?? DateTime.now();
    final id = newAttachmentId(stamp);
    final path = buildAttachmentPath(babyId, entryId, id, 'jpg');
    await _writeAtomically(path, bytes);

    var thumbPath = '';
    if (thumbBytes != null && thumbBytes.isNotEmpty) {
      final rel = thumbPathOf(path);
      try {
        await _writeAtomically(rel, thumbBytes);
        thumbPath = rel;
      } catch (_) {
        // 缩略图失败不废掉主图：列表退回用主图显示。
      }
    }

    return Attachment(
      id: id,
      entryId: entryId,
      path: path,
      thumbPath: thumbPath,
      mime: 'image/jpeg',
      width: width,
      height: height,
      bytes: bytes.length,
      createdAt: stamp.millisecondsSinceEpoch,
      inAlbum: inAlbum,
    );
  }

  /// 头像：缩略图级的单文件，存 `avatars/<babyId>-<毫秒>.jpg`。
  /// 与附件一样只把相对路径写进数据库，二进制落在应用私有目录。
  Future<String> putAvatar({
    required Uint8List bytes,
    required String babyId,
    DateTime? now,
  }) async {
    if (bytes.isEmpty) throw const AttachmentException('empty');
    final stamp = (now ?? DateTime.now()).millisecondsSinceEpoch;
    final relative = p.posix.join(
      'avatars',
      '${_safe(babyId, 'baby')}-$stamp.jpg',
    );
    await _writeAtomically(relative, bytes);
    return relative;
  }

  /// 视频原样复制，不转码也不抽帧；先复制到 .tmp 再改名，避免半截文件。
  Future<Attachment> putVideo({
    required String sourcePath,
    required int size,
    required String mime,
    required String babyId,
    required String entryId,
    DateTime? now,
    bool inAlbum = true,
  }) async {
    if (sourcePath.isEmpty) throw const AttachmentException('write');
    if (size <= 0) throw const AttachmentException('empty');
    if (size > VideoLimits.maxBytes) {
      throw const AttachmentException('video_too_large');
    }
    final stamp = now ?? DateTime.now();
    final id = newAttachmentId(stamp);
    final videoMime = mime.isEmpty ? 'video/mp4' : mime;
    final ext = _videoExt(videoMime, sourcePath);
    final path = buildAttachmentPath(babyId, entryId, id, ext);
    final abs = await absolutePath(path);
    final tmp = File('$abs.tmp');
    try {
      await tmp.parent.create(recursive: true);
      await File(sourcePath).copy(tmp.path);
      await tmp.rename(abs);
    } on FileSystemException catch (e) {
      await _quietDelete(tmp);
      throw AttachmentException(_isDiskFull(e) ? 'quota' : 'write', e);
    } catch (e) {
      await _quietDelete(tmp);
      throw AttachmentException('write', e);
    }

    return Attachment(
      id: id,
      entryId: entryId,
      path: path,
      mime: videoMime,
      bytes: size,
      createdAt: stamp.millisecondsSinceEpoch,
      inAlbum: inAlbum,
    );
  }

  /// 草稿文件在记录保存时改名到真实记录名下：同一目录内 rename 是原子操作。
  Future<Attachment> move(
    Attachment ref, {
    required String babyId,
    required String entryId,
  }) async {
    if (ref.path.isEmpty) throw const AttachmentException('write');
    final ext = _extOf(ref.path, ref.isVideo ? 'mp4' : 'jpg');
    final to = buildAttachmentPath(babyId, entryId, ref.id, ext);
    if (to == ref.path) {
      return ref.copyWith(entryId: entryId);
    }
    final fromAbs = await absolutePath(ref.path);
    final toAbs = await absolutePath(to);
    try {
      await File(toAbs).parent.create(recursive: true);
      await File(fromAbs).rename(toAbs);
    } on FileSystemException catch (e) {
      throw AttachmentException(_isDiskFull(e) ? 'quota' : 'write', e);
    } catch (e) {
      throw AttachmentException('write', e);
    }

    var thumbPath = '';
    final fromThumb = ref.thumbPath.isNotEmpty
        ? ref.thumbPath
        : thumbPathOf(ref.path);
    if (await exists(fromThumb)) {
      final toThumb = thumbPathOf(to);
      try {
        await File(await absolutePath(fromThumb)).rename(
          await absolutePath(toThumb),
        );
        thumbPath = toThumb;
      } catch (_) {
        await _quietDeleteFile(fromThumb);
      }
    }

    return ref.copyWith(entryId: entryId, path: to, thumbPath: thumbPath);
  }

  Future<void> deleteRef(Attachment ref) async {
    await deletePath(ref.path);
    final thumb = ref.thumbPath.isNotEmpty ? ref.thumbPath : thumbPathOf(ref.path);
    await deletePath(thumb);
  }

  Future<void> deletePath(String relative) async {
    if (relative.isEmpty) return;
    try {
      final file = File(await absolutePath(relative));
      if (await file.exists()) await file.delete();
    } catch (_) {
      // 文件不存在视为已删除。
    }
  }

  /// 取消表单 / 保存回滚：本次新加的文件全部删掉，不留孤儿。
  Future<void> discard(List<Attachment> refs) async {
    for (final ref in refs) {
      await deleteRef(ref);
    }
  }

  /// 新建记录取消时整目录清掉，兜住压缩中途失败留下的临时文件。
  Future<void> deleteEntryDir(String babyId, String entryId) async {
    try {
      final dir = Directory(
        p.join(
          (await base()).path,
          'attachments',
          _safe(babyId, 'baby'),
          _safe(entryId, 'entry'),
        ),
      );
      if (await dir.exists()) await dir.delete(recursive: true);
    } catch (_) {
      // 尽力清理。
    }
  }

  /// 删除宝宝时整目录清掉该宝宝的所有照片、视频与草稿，避免留下孤儿文件。
  Future<void> deleteBabyDir(String babyId) async {
    try {
      final dir = Directory(
        p.join(
          (await base()).path,
          'attachments',
          _safe(babyId, 'baby'),
        ),
      );
      if (await dir.exists()) await dir.delete(recursive: true);
    } catch (_) {
      // 尽力清理。
    }
  }

  Future<void> _writeAtomically(String relative, List<int> bytes) async {
    final abs = await absolutePath(relative);
    final tmp = File('$abs.tmp');
    try {
      await tmp.parent.create(recursive: true);
      final sink = tmp.openWrite();
      sink.add(bytes);
      await sink.flush();
      await sink.close();
      await tmp.rename(abs);
    } on FileSystemException catch (e) {
      await _quietDelete(tmp);
      throw AttachmentException(_isDiskFull(e) ? 'quota' : 'write', e);
    } catch (e) {
      await _quietDelete(tmp);
      throw AttachmentException('write', e);
    }
  }

  Future<void> _quietDelete(File file) async {
    try {
      if (await file.exists()) await file.delete();
    } catch (_) {
      // 清理尽力而为。
    }
  }

  Future<void> _quietDeleteFile(String relative) async {
    try {
      final file = File(await absolutePath(relative));
      if (await file.exists()) await file.delete();
    } catch (_) {
      // 清理尽力而为。
    }
  }

  String _safe(String value, String fallback) {
    final cleaned = value.replaceAll(RegExp(r'[^A-Za-z0-9_-]'), '');
    return cleaned.isEmpty ? fallback : cleaned;
  }

  String _extOf(String path, String fallback) {
    final ext = p.extension(path).replaceFirst('.', '').toLowerCase();
    if (ext.isEmpty) return fallback;
    return ext.length <= 5 ? ext : fallback;
  }

  String _videoExt(String mime, String sourcePath) {
    final byMime = kExtByMime[mime];
    if (byMime != null && byMime != 'jpg') return byMime;
    final ext = _extOf(sourcePath, 'mp4');
    const allowed = {'mp4', 'mov', 'webm', '3gp', 'mkv'};
    return allowed.contains(ext) ? ext : 'mp4';
  }

  bool _isDiskFull(FileSystemException e) {
    if (e.osError?.errorCode == 28) return true;
    final text = '${e.message} ${e.osError?.message ?? ''}';
    return RegExp(
      r'No space left|ENOSPC|disk full|Quota|SQLITE_FULL',
      caseSensitive: false,
    ).hasMatch(text);
  }
}
