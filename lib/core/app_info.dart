/// 应用身份与版本的统一出口：关于页、分享文案与外部链接都从这里取，
/// 避免版本号散落在多个文件里各写一份。
library;

const String kAppName = '芽芽记';

/// 与 pubspec.yaml 的 version 保持一致；升级时两处一起改。
const String kAppVersion = '1.0.0';
const int kAppVersionCode = 10000;

const String kAppVersionLabel = 'v$kAppVersion';

/// 隐私政策与用户协议的版本。条款有实质性修改时加一，
/// 应用会在下次启动时重新征得同意。
const String kLegalVersion = '1.0';

const String kAppSiteUrl = 'https://yayaji.foxzzz.site/';

/// 官网反馈页按界面语言区分；由系统浏览器打开，应用本身不联网。
const String kAppFeedbackUrl = '${kAppSiteUrl}feedback.html';
const String kAppFeedbackUrlZhTw = '${kAppSiteUrl}feedback.zh-tw.html';
const String kAppFeedbackUrlEn = '${kAppSiteUrl}feedback.en.html';

/// 备用联系方式：关于页展示并支持一键复制。
const String kAppFeedbackEmail = 'yayaji@foxzzz.site';
