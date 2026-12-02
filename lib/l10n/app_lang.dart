import 'dart:ui';

/// 支持的界面语言。中文为默认值，也是系统语言不认识时的回退。
enum AppLang {
  zh('zh', '简体中文'),
  zhTw('zh_TW', '繁體中文'),
  en('en', 'English');

  const AppLang(this.code, this.label);

  final String code;

  /// 语言自身的名称（始终用该语言书写，便于用户辨认）。
  final String label;

  Locale get locale => switch (this) {
    AppLang.zh => const Locale('zh', 'CN'),
    // Flutter 自带的繁体中文资源用脚本标记 Hant，只写 zh_TW 会找不到
    // Material / Cupertino 代理，弹窗与日期选择器会退回英文。
    AppLang.zhTw =>
      const Locale.fromSubtags(
        languageCode: 'zh',
        scriptCode: 'Hant',
        countryCode: 'TW',
      ),
    AppLang.en => const Locale('en'),
  };

  bool get isEnglish => this == AppLang.en;
}

/// 语言设置的持久化取值。
///
/// 缺省（设置项不存在）按需求默认简体中文；只有显式选择「跟随系统」
/// 才读系统语言，此时 `system` 与空串同义。
class AppLangSetting {
  AppLangSetting._();

  static const key = 'lang';
  static const system = 'system';
  static const zh = 'zh';
  static const zhTw = 'zh_TW';
  static const en = 'en';

  static const values = [zh, zhTw, en, system];

  static const zhLocale = Locale('zh', 'CN');
  static const zhTwLocale = Locale.fromSubtags(
    languageCode: 'zh',
    scriptCode: 'Hant',
    countryCode: 'TW',
  );
  static const enLocale = Locale('en');
  static const supportedLocales = [zhLocale, zhTwLocale, enLocale];

  /// 设置值 → 实际语言。未知值一律回落简体中文。
  static AppLang resolve(String setting, List<Locale> systemLocales) {
    switch (setting) {
      case zhTw:
        return AppLang.zhTw;
      case en:
        return AppLang.en;
      case system:
        return fromLocales(systemLocales);
      default:
        return AppLang.zh;
    }
  }

  /// 系统语言 → 支持的语言。zh-Hant / TW / HK / MO 视为繁体。
  static AppLang fromLocales(List<Locale> locales) {
    for (final l in locales) {
      if (l.languageCode == 'en') return AppLang.en;
      if (l.languageCode == 'zh') {
        final country = l.countryCode;
        if (l.scriptCode == 'Hant' ||
            country == 'TW' ||
            country == 'HK' ||
            country == 'MO') {
          return AppLang.zhTw;
        }
        return AppLang.zh;
      }
    }
    return AppLang.zh;
  }
}
