/// 应用身份与版本的统一出口：关于页、分享文案与外部链接都从这里取，
/// 避免版本号散落在多个文件里各写一份。
library;

import 'version_gen.dart';

const String kAppName = '芽芽记';

/// 版本号唯一来源是 pubspec.yaml：`dart run tool/gen_version.dart` 生成
/// version_gen.dart，这里只做转发，不在源码里手写第二份。
const String kAppVersion = kVersionName;
const int kAppVersionCode = kVersionCode;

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
