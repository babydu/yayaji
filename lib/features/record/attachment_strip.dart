import 'dart:io';

import 'package:flutter/material.dart';

import '../../core/media/attachment_limits.dart';
import '../../core/theme/tokens.dart';
import '../../core/theme/yaya_theme.dart';
import '../../data/models/attachment.dart';
import '../../l10n/tr.dart';

/// 记录表单里的附件区：缩略图条 + 拍照 / 相册 / 视频。
/// 只负责展示，文件读写与计数都在表单里做。
class AttachmentStrip extends StatelessWidget {
  const AttachmentStrip({
    super.key,
    required this.attachments,
    required this.limit,
    required this.busy,
    required this.note,
    required this.onCamera,
    required this.onGallery,
    required this.onVideo,
    required this.onOpen,
    required this.onDelete,
    required this.resolvePath,
    this.inAlbum = true,
    this.onInAlbum,
  });

  final List<Attachment> attachments;
  final int limit;
  final bool busy;
  final String note;
  final VoidCallback onCamera;
  final VoidCallback onGallery;
  final VoidCallback onVideo;
  final void Function(int index) onOpen;
  final void Function(int index) onDelete;

  /// 相对路径 → 私有目录绝对路径。
  final Future<String> Function(String relativePath) resolvePath;

  /// 之后添加的照片 / 视频是否计入成长相册（默认开）。
  final bool inAlbum;
  final ValueChanged<bool>? onInAlbum;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 14, bottom: 7),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text(
                tr('照片 / 视频'),
                style: YayaText.body(
                  t,
                  12,
                  color: t.muted,
                  weight: FontWeight.w600,
                ),
              ),
              const SizedBox(width: 6),
              Text(
                '${attachments.length} / $limit',
                style: YayaText.mono(t, 10, color: t.muted),
              ),
            ],
          ),
        ),
        Text(
          tr('可以先拍照或选图，保存记录时一起存好；不保存就不会留下文件。'),
          style: YayaText.body(t, 10.5, color: t.muted, height: 1.5),
        ),
        const SizedBox(height: 4),
        Row(
          children: [
            Expanded(
              child: Text(
                tr('计入成长相册'),
                style: YayaText.body(t, 12, color: t.fg),
              ),
            ),
            Switch.adaptive(
              key: const ValueKey('attach-in-album'),
              value: inAlbum,
              onChanged: busy ? null : onInAlbum,
            ),
          ],
        ),
        Text(
          tr(
            '默认计入；关掉后只留在这条记录里，适合便便这类不想进相册的照片。'
            '只影响之后添加的照片 / 视频。',
          ),
          style: YayaText.body(t, 10.5, color: t.muted, height: 1.5),
        ),
        const SizedBox(height: 9),
        // 满 6 个时不置灰：点一下给「最多 6 个」的提示，比没反应更好。
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            _action(
              t,
              Icons.photo_camera_outlined,
              tr('拍照'),
              busy ? null : onCamera,
            ),
            _action(
              t,
              Icons.photo_library_outlined,
              tr('相册'),
              busy ? null : onGallery,
            ),
            _action(
              t,
              Icons.videocam_outlined,
              tr('视频'),
              busy ? null : onVideo,
            ),
          ],
        ),
        const SizedBox(height: 9),
        if (attachments.isEmpty)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 12),
            decoration: BoxDecoration(
              color: t.bg,
              border: Border.all(color: t.border),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(
              tr('还没有附件。点下面的「拍照」「相册」或「视频」添加。'),
              style: YayaText.body(t, 11.5, color: t.muted),
            ),
          )
        else
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (var i = 0; i < attachments.length; i++)
                _Tile(
                  ref: attachments[i],
                  index: i,
                  resolvePath: resolvePath,
                  onOpen: busy ? null : () => onOpen(i),
                  onDelete: busy ? null : () => onDelete(i),
                ),
            ],
          ),
        if (note.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(
              note,
              style: YayaText.body(t, 10.5, color: t.muted),
            ),
          ),
        Padding(
          padding: const EdgeInsets.only(top: 7),
          child: Text(
            tr(
              '照片和视频只存在这台手机上；覆盖安装会保留，卸载会清空；'
              '「导出完整备份」会把它们一起打包，只导出数据时不含附件。',
            ),
            style: YayaText.body(t, 10.5, color: t.muted, height: 1.5),
          ),
        ),
      ],
    );
  }

  Widget _action(
    AppTokens t,
    IconData icon,
    String label,
    VoidCallback? onTap,
  ) {
    final enabled = onTap != null;
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
        decoration: BoxDecoration(
          color: t.bg,
          border: Border.all(color: t.border),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 15, color: enabled ? t.fg : t.muted),
            const SizedBox(width: 5),
            Text(
              label,
              style: YayaText.body(
                t,
                12,
                color: enabled ? t.fg : t.muted,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Tile extends StatefulWidget {
  const _Tile({
    required this.ref,
    required this.index,
    required this.resolvePath,
    required this.onOpen,
    required this.onDelete,
  });

  final Attachment ref;
  final int index;
  final Future<String> Function(String relativePath) resolvePath;
  final VoidCallback? onOpen;
  final VoidCallback? onDelete;

  @override
  State<_Tile> createState() => _TileState();
}

class _TileState extends State<_Tile> {
  late Future<String> _path;

  @override
  void initState() {
    super.initState();
    _path = _resolve();
  }

  @override
  void didUpdateWidget(covariant _Tile oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.ref.path != widget.ref.path ||
        oldWidget.ref.thumbPath != widget.ref.thumbPath) {
      _path = _resolve();
    }
  }

  Future<String> _resolve() {
    final ref = widget.ref;
    final thumb = ref.thumbPath.isNotEmpty
        ? ref.thumbPath
        : (ref.isVideo ? '' : thumbPathOf(ref.path));
    return widget.resolvePath(thumb.isEmpty ? ref.path : thumb);
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final video = widget.ref.isVideo;
    return GestureDetector(
      onTap: widget.onOpen,
      behavior: HitTestBehavior.opaque,
      child: SizedBox(
        width: 78,
        height: 92,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: Stack(
                children: [
                  Positioned.fill(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(9),
                      child: video
                          ? Container(
                              color: t.fg,
                              alignment: Alignment.center,
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.play_arrow_rounded,
                                    size: 24,
                                    color: t.surface,
                                  ),
                                  Text(
                                    tr('视频'),
                                    style: YayaText.body(
                                      t,
                                      10,
                                      color: t.surface,
                                    ),
                                  ),
                                ],
                              ),
                            )
                          : FutureBuilder<String>(
                              future: _path,
                              builder: (context, snapshot) {
                                final path = snapshot.data;
                                if (path == null || path.isEmpty) {
                                  return Container(
                                    color: t.bg,
                                    alignment: Alignment.center,
                                    child: Text(
                                      '📷',
                                      style: YayaText.body(t, 16),
                                    ),
                                  );
                                }
                                return Image.file(
                                  File(path),
                                  fit: BoxFit.cover,
                                  errorBuilder: (_, _, _) => Container(
                                    color: t.bg,
                                    alignment: Alignment.center,
                                    child: Text(
                                      '📷',
                                      style: YayaText.body(t, 16),
                                    ),
                                  ),
                                );
                              },
                            ),
                    ),
                  ),
                  Positioned(
                    top: 2,
                    right: 2,
                    child: GestureDetector(
                      onTap: widget.onDelete,
                      behavior: HitTestBehavior.opaque,
                      child: Container(
                        width: 20,
                        height: 20,
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.55),
                          shape: BoxShape.circle,
                        ),
                        alignment: Alignment.center,
                        child: const Icon(
                          Icons.close,
                          size: 13,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 3),
            Text(
              !widget.ref.inAlbum
                  ? tr('不入相册')
                  : (video ? tr('用系统打开') : tr('点开看大图')),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: YayaText.body(t, 9.5, color: t.muted),
            ),
          ],
        ),
      ),
    );
  }
}
