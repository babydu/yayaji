import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show Clipboard, ClipboardData;
import 'package:url_launcher/url_launcher.dart';

import '../../core/app_info.dart';
import '../../core/theme/tokens.dart';
import '../../core/theme/yaya_theme.dart';
import '../../l10n/app_lang.dart';
import '../../l10n/tr.dart';
import '../../widgets/m_card.dart';
import '../../widgets/m_toast.dart';
import 'legal_page.dart';

/// 关于页：简介、版本、条款入口、开源许可与反馈入口。
///
/// 隐私政策与用户协议直接读取内置 Markdown，不依赖网络和 WebView。
class AboutPage extends StatelessWidget {
  const AboutPage({super.key});

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Scaffold(
      backgroundColor: t.bg,
      appBar: AppBar(
        backgroundColor: t.bg,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        title: Text(tr('关于芽芽记'), style: YayaText.display(t, 17)),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(13, 4, 13, 48),
        children: [
          _header(t),
          Gap.v9,
          MCard(
            title: tr('应用简介'),
            child: Text(
              tr(
                '芽芽记是一款纯本地记录的宝宝日常应用：喂奶、睡眠、尿裤、成长、'
                '健康与就诊都可以随手记下，并用图表回看趋势。',
              ),
              style: YayaText.body(t, 12.5, height: 1.65),
            ),
          ),
          Gap.v9,
          MCard(
            title: tr('数据和隐私'),
            child: Text(
              tr(
                '所有数据只保存在这台设备上，应用没有账号体系，也没有网络权限，'
                '不会上传任何记录。卸载应用会同时删除全部本机数据，换机前请先'
                '在「我的 → 备份与导出」导出完整备份。',
              ),
              style: YayaText.body(t, 12.5, height: 1.65),
            ),
          ),
          Gap.v9,
          MCard(
            title: tr('医疗免责声明'),
            child: Text(
              tr(
                '记录、统计、趋势与提醒仅供参考，不构成医疗建议、诊断或治疗方案，'
                '也不能替代医生判断。宝宝出现发热、呼吸异常、喂养困难等情况时，'
                '请及时就医，并遵医嘱用药与护理。',
              ),
              style: YayaText.body(t, 12.5, height: 1.65),
            ),
          ),
          Gap.v9,
          MCard(
            title: tr('条款与支持'),
            padding: const EdgeInsets.fromLTRB(15, 15, 15, 6),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _link(
                  t,
                  icon: Icons.privacy_tip_outlined,
                  title: tr('隐私政策'),
                  onTap: () => _openLegal(
                    context,
                    tr('隐私政策'),
                    'privacy-policy',
                  ),
                ),
                _divider(t),
                _link(
                  t,
                  icon: Icons.description_outlined,
                  title: tr('用户协议'),
                  onTap: () => _openLegal(
                    context,
                    tr('用户协议'),
                    'user-agreement',
                  ),
                ),
                _divider(t),
                _link(
                  t,
                  icon: Icons.code,
                  title: tr('开源许可'),
                  onTap: () => showLicensePage(
                    context: context,
                    applicationName: kAppName,
                    applicationVersion: '$kAppVersion ($kAppVersionCode)',
                    applicationIcon: Padding(
                      padding: const EdgeInsets.all(8),
                      child: Image.asset(
                        'assets/images/app_icon.png',
                        width: 44,
                        height: 44,
                      ),
                    ),
                  ),
                ),
                _divider(t),
                _link(
                  t,
                  icon: Icons.feedback_outlined,
                  title: tr('意见反馈'),
                  note: tr('会打开系统浏览器访问官网反馈页，请勿附上宝宝的真实信息。'),
                  onTap: () => _openFeedback(context),
                ),
                _divider(t),
                _link(
                  t,
                  icon: Icons.mail_outline,
                  title: kAppFeedbackEmail,
                  note: tr('点击复制邮箱'),
                  onTap: () => _copyEmail(context),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _header(AppTokens t) {
    return MCard(
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: Image.asset(
              'assets/images/app_icon.png',
              width: 56,
              height: 56,
            ),
          ),
          const SizedBox(width: 13),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(kAppName, style: YayaText.display(t, 19, height: 1.2)),
                const SizedBox(height: 3),
                Text(
                  tr('版本 {version}（{code}）', {
                    'version': kAppVersion,
                    'code': kAppVersionCode,
                  }),
                  style: YayaText.mono(t, 10.5, color: t.muted),
                ),
                const SizedBox(height: 2),
                Text(
                  tr('本地记录 · 不上传 · 不联网'),
                  style: YayaText.body(t, 11, color: t.muted),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _divider(AppTokens t) =>
      Divider(height: 1, color: t.border.withValues(alpha: 0.6));

  Widget _link(
    AppTokens t, {
    required IconData icon,
    required String title,
    required VoidCallback onTap,
    String? note,
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 11),
          child: Row(
            children: [
              Icon(icon, size: 18, color: t.accent),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: YayaText.body(t, 13)),
                    if (note != null) ...[
                      const SizedBox(height: 3),
                      Text(
                        note,
                        style: YayaText.body(
                          t,
                          10.5,
                          color: t.muted,
                          height: 1.45,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              Icon(Icons.chevron_right, size: 18, color: t.muted),
            ],
          ),
        ),
      ),
    );
  }

  void _openLegal(BuildContext context, String title, String doc) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => LegalPage(title: title, doc: doc),
      ),
    );
  }

  /// 官网反馈页按界面语言区分；用系统浏览器打开，应用自身不联网。
  String get _feedbackUrl => switch (kAppLang) {
    AppLang.zhTw => kAppFeedbackUrlZhTw,
    AppLang.en => kAppFeedbackUrlEn,
    AppLang.zh => kAppFeedbackUrl,
  };

  Future<void> _copyEmail(BuildContext context) async {
    await Clipboard.setData(const ClipboardData(text: kAppFeedbackEmail));
    if (!context.mounted) return;
    showToast(context, tr('邮箱已复制'));
  }

  Future<void> _openFeedback(BuildContext context) async {
    final url = _feedbackUrl;
    var ok = false;
    try {
      ok = await launchUrl(
        Uri.parse(url),
        mode: LaunchMode.externalApplication,
      );
    } catch (_) {
      ok = false;
    }
    if (!context.mounted) return;
    if (ok) return;
    // 没有可用的浏览器时，至少让用户拿到链接。
    await Clipboard.setData(ClipboardData(text: url));
    if (!context.mounted) return;
    showToast(context, tr('无法打开浏览器，反馈链接已复制'));
  }
}
