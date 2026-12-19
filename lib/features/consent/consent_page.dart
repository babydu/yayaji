import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show SystemNavigator;

import '../../core/app_info.dart';
import '../../core/theme/tokens.dart';
import '../../core/theme/yaya_theme.dart';
import '../../l10n/tr.dart';
import '../../widgets/m_card.dart';
import '../me/legal_page.dart';

/// 首次启动的隐私同意页。
///
/// 在用户明确勾选并点击同意之前，不创建数据库、不读取相册或相机、
/// 不申请任何权限；拒绝时提供退出应用与只读查看条款两条出口。
class ConsentPage extends StatefulWidget {
  const ConsentPage({
    super.key,
    required this.onAccept,
    required this.onExit,
  });

  final VoidCallback onAccept;
  final VoidCallback onExit;

  @override
  State<ConsentPage> createState() => _ConsentPageState();
}

class _ConsentPageState extends State<ConsentPage> {
  bool _agreed = false;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Scaffold(
      backgroundColor: t.bg,
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 28, 20, 24),
          children: [
            Center(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(18),
                child: Image.asset(
                  'assets/images/app_icon.png',
                  width: 68,
                  height: 68,
                ),
              ),
            ),
            const SizedBox(height: 14),
            Center(
              child: Text(kAppName, style: YayaText.display(t, 22)),
            ),
            const SizedBox(height: 4),
            Center(
              child: Text(
                tr('本地育儿记录 · 不需要账号'),
                style: YayaText.body(t, 12, color: t.muted),
              ),
            ),
            const SizedBox(height: 24),
            MCard(
              title: tr('开始前请阅读'),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    tr(
                      '芽芽记的所有记录只保存在这台设备上，不会上传或共享。'
                      '在开始使用前，请阅读并同意《隐私政策》与《用户协议》。',
                    ),
                    style: YayaText.body(t, 12.5, height: 1.65),
                  ),
                  const SizedBox(height: 10),
                  _docLink(t, '隐私政策', 'privacy-policy'),
                  const SizedBox(height: 6),
                  _docLink(t, '用户协议', 'user-agreement'),
                ],
              ),
            ),
            const SizedBox(height: 14),
            Material(
              color: Colors.transparent,
              child: InkWell(
                borderRadius: BorderRadius.circular(10),
                onTap: () => setState(() => _agreed = !_agreed),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(
                        width: 24,
                        height: 24,
                        child: Checkbox(
                          value: _agreed,
                          onChanged: (v) =>
                              setState(() => _agreed = v ?? false),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.only(top: 3),
                          child: Text(
                            tr('我已阅读并同意《隐私政策》和《用户协议》'),
                            style: YayaText.body(t, 12.5, height: 1.5),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 14),
            FilledButton(
              onPressed: _agreed ? widget.onAccept : null,
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(46),
              ),
              child: Text(tr('同意并开始使用')),
            ),
            const SizedBox(height: 6),
            TextButton(
              onPressed: _decline,
              child: Text(
                tr('不同意'),
                style: YayaText.body(t, 12.5, color: t.muted),
              ),
            ),
            const SizedBox(height: 10),
            Text(
              tr(
                '未同意前，应用不会创建本地数据库、不会读取相册或相机，'
                '也不会申请任何权限。',
              ),
              textAlign: TextAlign.center,
              style: YayaText.body(t, 10.5, color: t.muted, height: 1.5),
            ),
          ],
        ),
      ),
    );
  }

  Widget _docLink(AppTokens t, String title, String doc) {
    return Align(
      alignment: Alignment.centerLeft,
      child: TextButton.icon(
        onPressed: () => Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => LegalPage(title: tr(title), doc: doc),
          ),
        ),
        icon: const Icon(Icons.description_outlined, size: 16),
        label: Text(tr(title), style: YayaText.body(t, 12.5)),
        style: TextButton.styleFrom(
          padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 6),
          minimumSize: Size.zero,
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        ),
      ),
    );
  }

  Future<void> _decline() async {
    final exit = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(tr('需要同意后才能使用')),
        content: Text(
          tr(
            '芽芽记需要在你同意《隐私政策》和《用户协议》后才能记录数据。'
            '你可以先只读查看条款，或退出应用。',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(tr('查看隐私政策')),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(tr('退出应用')),
          ),
        ],
      ),
    );
    if (!mounted) return;
    if (exit == true) {
      widget.onExit();
      return;
    }
    // 只读查看：从条款页返回后仍停留在本页，可以再决定是否同意。
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => LegalPage(title: tr('隐私政策'), doc: 'privacy-policy'),
      ),
    );
  }
}

/// 不同意时退出应用；由启动器接管返回桌面。
void exitApp() => SystemNavigator.pop();
