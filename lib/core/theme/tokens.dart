import 'package:flutter/material.dart';

/// 设计令牌：唯一来源是 Web 版 `css/tokens.css`。
/// 组件只引用令牌，切换主题不改任何组件样式。
@immutable
class AppTokens {
  const AppTokens({
    required this.id,
    required this.name,
    required this.isDark,
    required this.bg,
    required this.surface,
    required this.fg,
    required this.muted,
    required this.border,
    required this.borderStrong,
    required this.accent,
    required this.accentStrong,
    required this.onAccent,
    required this.onAlert,
    required this.milk,
    required this.dry,
    required this.sleep,
    required this.water,
    required this.sun,
    required this.alert,
    required this.alertText,
    required this.waterText,
    required this.alertFill,
    required this.temp,
    required this.measure,
    required this.med,
    required this.care,
    required this.shadow,
  });

  final String id;
  final String name;
  final bool isDark;

  final Color bg;
  final Color surface;
  final Color fg;
  final Color muted;
  final Color border;
  final Color borderStrong;
  final Color accent;
  final Color accentStrong;
  final Color onAccent;
  final Color onAlert;

  /// 记录类别色：与 tokens.css 的 --c-* 一一对应。
  final Color milk;
  final Color dry;
  final Color sleep;
  final Color water;
  final Color sun;
  final Color alert;
  final Color alertText;
  final Color waterText;
  final Color alertFill;
  final Color temp;
  final Color measure;
  final Color med;
  final Color care;

  final List<BoxShadow> shadow;

  /// color-mix(in oklch, accent 14%, transparent) 的近似：直接给强调色加透明度。
  Color get accentSoft => accent.withValues(alpha: isDark ? 0.22 : 0.14);

  /// color-mix(in oklch, fg 6%, transparent)
  Color get fgSoft => fg.withValues(alpha: isDark ? 0.09 : 0.06);

  Color category(String key) {
    switch (key) {
      case 'milk':
        return milk;
      case 'pump':
        return care;
      case 'diaper':
        return dry;
      case 'water':
        return water;
      case 'sun':
        return sun;
      case 'sleep':
        return sleep;
      case 'vax':
        return fg;
      case 'temp':
        return temp;
      case 'measure':
        return measure;
      case 'med':
        return med;
      case 'care':
        return care;
      default:
        return accent;
    }
  }

  static const AppTokens sand = AppTokens(
    id: 'light',
    name: '暖砂',
    isDark: false,
    bg: Color(0xFFF7F4EF),
    surface: Color(0xFFFFFDF9),
    fg: Color(0xFF1A1611),
    muted: Color(0xFF2F2A22),
    border: Color(0xFFD2C5AE),
    borderStrong: Color(0xFF524735),
    accent: Color(0xFFB05630),
    accentStrong: Color(0xFF4E1F0C),
    onAccent: Color(0xFFFFFDF9),
    onAlert: Color(0xFFFFFDF9),
    milk: Color(0xFFB05630),
    dry: Color(0xFF8F6C33),
    sleep: Color(0xFF19416B),
    water: Color(0xFF42736F),
    sun: Color(0xFF8A6D1C),
    alert: Color(0xFFA03830),
    alertText: Color(0xFF6E1811),
    waterText: Color(0xFF143330),
    alertFill: Color(0xFF6E1811),
    temp: Color(0xFF8F3B45),
    measure: Color(0xFF5B6340),
    med: Color(0xFF7C5230),
    care: Color(0xFF4A6B62),
    shadow: [
      BoxShadow(
        color: Color(0x472A1E10),
        blurRadius: 48,
        spreadRadius: 0,
        offset: Offset(0, 18),
      ),
    ],
  );

  static const AppTokens cool = AppTokens(
    id: 'cool',
    name: '青岚',
    isDark: false,
    bg: Color(0xFFEEF4F5),
    surface: Color(0xFFFBFEFF),
    fg: Color(0xFF101B1D),
    muted: Color(0xFF2A3A3D),
    border: Color(0xFFC3D2D4),
    borderStrong: Color(0xFF465F63),
    accent: Color(0xFF2B6B74),
    accentStrong: Color(0xFF164E56),
    onAccent: Color(0xFFFFFFFF),
    onAlert: Color(0xFFFFFFFF),
    milk: Color(0xFFA85A3C),
    dry: Color(0xFF7D6A33),
    sleep: Color(0xFF24507A),
    water: Color(0xFF2F6F6A),
    sun: Color(0xFF8A6A1A),
    alert: Color(0xFFA03830),
    alertText: Color(0xFF6E1811),
    waterText: Color(0xFF143330),
    alertFill: Color(0xFF6E1811),
    temp: Color(0xFF8F3B45),
    measure: Color(0xFF56623C),
    med: Color(0xFF77502F),
    care: Color(0xFF3F6A61),
    shadow: [
      BoxShadow(
        color: Color(0x3D10282E),
        blurRadius: 48,
        offset: Offset(0, 18),
      ),
    ],
  );

  static const AppTokens night = AppTokens(
    id: 'night',
    name: '夜览',
    isDark: true,
    bg: Color(0xFF1E1512),
    surface: Color(0xFF291D18),
    fg: Color(0xFFF0E2CF),
    muted: Color(0xFFC0A992),
    border: Color(0xFF3D2C24),
    borderStrong: Color(0xFF6D5344),
    accent: Color(0xFFD99A5E),
    accentStrong: Color(0xFFF0B478),
    onAccent: Color(0xFF201410),
    onAlert: Color(0xFF201410),
    milk: Color(0xFFE8965F),
    dry: Color(0xFFCBB27B),
    sleep: Color(0xFF7FA6C9),
    water: Color(0xFF79B6AD),
    sun: Color(0xFFEFD58A),
    alert: Color(0xFFE08B7E),
    alertText: Color(0xFFF0B0A6),
    waterText: Color(0xFFA5D6CD),
    alertFill: Color(0xFFE08B7E),
    temp: Color(0xFFD98A92),
    measure: Color(0xFFA8C291),
    med: Color(0xFFCFAE84),
    care: Color(0xFF8FC0B6),
    shadow: [
      BoxShadow(
        color: Color(0xA6000000),
        blurRadius: 48,
        offset: Offset(0, 18),
      ),
    ],
  );

  static const AppTokens forest = AppTokens(
    id: 'forest',
    name: '松影',
    isDark: true,
    bg: Color(0xFF121A16),
    surface: Color(0xFF1B2620),
    fg: Color(0xFFE7F0E7),
    muted: Color(0xFFB3C4B7),
    border: Color(0xFF2D3D33),
    borderStrong: Color(0xFF57705D),
    accent: Color(0xFF8FC3A1),
    accentStrong: Color(0xFFA8D8B8),
    onAccent: Color(0xFF0F1712),
    onAlert: Color(0xFF0F1712),
    milk: Color(0xFFD9A273),
    dry: Color(0xFFCDB37B),
    sleep: Color(0xFF86A9CD),
    water: Color(0xFF7FC0B4),
    sun: Color(0xFFD6C778),
    alert: Color(0xFFDC8B7D),
    alertText: Color(0xFFEAB0A6),
    waterText: Color(0xFFA7D7CD),
    alertFill: Color(0xFFDC8B7D),
    temp: Color(0xFFD0929A),
    measure: Color(0xFFA9C78F),
    med: Color(0xFFC4A882),
    care: Color(0xFF8FC4BA),
    shadow: [
      BoxShadow(
        color: Color(0x9E000000),
        blurRadius: 48,
        offset: Offset(0, 18),
      ),
    ],
  );

  static const List<AppTokens> all = [sand, cool, night, forest];

  static AppTokens byId(String? id) {
    for (final t in all) {
      if (t.id == id) return t;
    }
    return sand;
  }

  /// 跟随系统：浅色 → 暖砂，深色 → 夜览（与 Web 版 AUTO_DARK_THEME 一致）。
  static AppTokens resolve(String choice, Brightness platformBrightness) {
    if (choice == 'auto') {
      return platformBrightness == Brightness.dark ? night : sand;
    }
    return byId(choice);
  }
}

/// 把令牌挂到 ThemeData.extensions 上，任意组件都能拿到当前主题。
@immutable
class TokensExtension extends ThemeExtension<TokensExtension> {
  const TokensExtension(this.tokens);

  final AppTokens tokens;

  @override
  TokensExtension copyWith({AppTokens? tokens}) =>
      TokensExtension(tokens ?? this.tokens);

  @override
  TokensExtension lerp(ThemeExtension<TokensExtension>? other, double t) {
    if (other is! TokensExtension) return this;
    return t < 0.5 ? this : other;
  }
}

extension TokensContext on BuildContext {
  AppTokens get tokens =>
      Theme.of(this).extension<TokensExtension>()?.tokens ?? AppTokens.sand;
}
