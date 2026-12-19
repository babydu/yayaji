import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;

import '../../core/theme/tokens.dart';
import '../../core/theme/yaya_theme.dart';
import '../../l10n/app_lang.dart';
import '../../l10n/tr.dart';

/// 条款正文的语言文件后缀。与界面语言一致，缺文件时回落到简体中文。
String _assetSuffix(AppLang lang) => switch (lang) {
  AppLang.zh => 'zh-Hans',
  AppLang.zhTw => 'zh-Hant',
  AppLang.en => 'en',
};

/// 隐私政策 / 用户协议阅读页。
///
/// 正文与网站用的是同一份 Markdown（assets/legal/），应用内直接解析展示，
/// 不依赖 WebView，也不需要网络。
class LegalPage extends StatefulWidget {
  const LegalPage({
    super.key,
    required this.title,
    required this.doc,
  });

  /// 已翻译的页面标题。
  final String title;

  /// 文件名前缀：`privacy-policy` 或 `user-agreement`。
  final String doc;

  @override
  State<LegalPage> createState() => _LegalPageState();
}

class _LegalPageState extends State<LegalPage> {
  late Future<String> _text;

  @override
  void initState() {
    super.initState();
    _text = _load();
  }

  Future<String> _load() async {
    final suffix = _assetSuffix(kAppLang);
    try {
      return await rootBundle.loadString('assets/legal/${widget.doc}.$suffix.md');
    } catch (_) {
      return rootBundle.loadString('assets/legal/${widget.doc}.zh-Hans.md');
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Scaffold(
      backgroundColor: t.bg,
      appBar: AppBar(
        backgroundColor: t.bg,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        title: Text(widget.title, style: YayaText.display(t, 17)),
      ),
      body: FutureBuilder<String>(
        future: _text,
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snap.hasError) {
            return Padding(
              padding: const EdgeInsets.all(20),
              child: Text(
                tr('条款内容读取失败，请重新安装应用后再试。'),
                style: YayaText.body(t, 13, color: t.muted, height: 1.6),
              ),
            );
          }
          final blocks = _parse(snap.data ?? '');
          return ListView.builder(
            padding: const EdgeInsets.fromLTRB(17, 4, 17, 48),
            itemCount: blocks.length,
            itemBuilder: (context, i) => _block(t, blocks[i]),
          );
        },
      ),
    );
  }

  Widget _block(AppTokens t, _Block b) {
    switch (b.kind) {
      case _BlockKind.h2:
        return Padding(
          padding: const EdgeInsets.only(top: 20, bottom: 6),
          child: Text(b.text, style: YayaText.display(t, 14.5)),
        );
      case _BlockKind.bullet:
        return Padding(
          padding: const EdgeInsets.only(bottom: 5),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('·', style: YayaText.body(t, 13, color: t.muted)),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  b.text,
                  style: YayaText.body(t, 12.5, height: 1.65),
                ),
              ),
            ],
          ),
        );
      case _BlockKind.note:
        return Container(
          margin: const EdgeInsets.only(top: 10, bottom: 6),
          padding: const EdgeInsets.fromLTRB(11, 9, 11, 9),
          decoration: BoxDecoration(
            color: t.surface,
            border: Border(left: BorderSide(color: t.accent, width: 2)),
            borderRadius: BorderRadius.circular(6),
          ),
          child: Text(
            b.text,
            style: YayaText.body(t, 11.5, color: t.muted, height: 1.6),
          ),
        );
      case _BlockKind.paragraph:
        return Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Text(
            b.text,
            style: YayaText.body(t, 12.5, height: 1.7),
          ),
        );
    }
  }
}

enum _BlockKind { h2, bullet, note, paragraph }

class _Block {
  const _Block(this.kind, this.text);

  final _BlockKind kind;
  final String text;
}

/// 只解析条款里实际用到的几种 Markdown：`## ` 小标题、`- ` 列表、
/// `> ` 注记与空行分段。一级标题由 AppBar 承担，直接跳过。
List<_Block> _parse(String md) {
  final blocks = <_Block>[];
  final paragraph = <String>[];

  void flush() {
    if (paragraph.isEmpty) return;
    blocks.add(_Block(_BlockKind.paragraph, paragraph.join(' ').trim()));
    paragraph.clear();
  }

  for (final raw in md.split('\n')) {
    final line = raw.trimRight();
    if (line.trim().isEmpty) {
      flush();
      continue;
    }
    if (line.startsWith('# ')) {
      flush();
      continue;
    }
    if (line.startsWith('## ')) {
      flush();
      blocks.add(_Block(_BlockKind.h2, line.substring(3).trim()));
      continue;
    }
    if (line.startsWith('- ')) {
      flush();
      blocks.add(_Block(_BlockKind.bullet, line.substring(2).trim()));
      continue;
    }
    if (line.startsWith('> ')) {
      flush();
      blocks.add(_Block(_BlockKind.note, line.substring(2).trim()));
      continue;
    }
    paragraph.add(line.trim());
  }
  flush();
  return blocks;
}
