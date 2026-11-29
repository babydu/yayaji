import 'package:flutter/material.dart';

import 'tokens.dart';

/// 字体栈：与 tokens.css 的 --font-display / --font-body / --font-mono 对应。
/// Android 上 `serif` / `sans-serif` / `monospace` 由系统字体管理器解析；
/// 测试环境可用 FontLoader 注册同名家族，复用到 golden 截图。
class AppFonts {
  static const String body = 'sans-serif';
  static const String display = 'serif';
  static const String mono = 'monospace';
}

/// 正文字号沿用 tokens.css 的 7 级体系（这里取常用档）。
class YayaText {
  static TextStyle display(
    AppTokens t,
    double size, {
    FontWeight weight = FontWeight.w600,
    Color? color,
    double? height,
  }) =>
      TextStyle(
        fontFamily: AppFonts.display,
        fontSize: size,
        fontWeight: weight,
        color: color ?? t.fg,
        height: height,
      );

  static TextStyle body(
    AppTokens t,
    double size, {
    FontWeight weight = FontWeight.w400,
    Color? color,
    double? height,
  }) =>
      TextStyle(
        fontFamily: AppFonts.body,
        fontSize: size,
        fontWeight: weight,
        color: color ?? t.fg,
        height: height,
      );

  static TextStyle mono(
    AppTokens t,
    double size, {
    FontWeight weight = FontWeight.w400,
    Color? color,
    double? height,
  }) =>
      TextStyle(
        fontFamily: AppFonts.mono,
        fontSize: size,
        fontWeight: weight,
        color: color ?? t.fg,
        height: height,
        fontFeatures: const [FontFeature.tabularFigures()],
      );
}

ThemeData buildYayaTheme(AppTokens t) {
  final brightness = t.isDark ? Brightness.dark : Brightness.light;
  final scheme = ColorScheme(
    brightness: brightness,
    primary: t.accentStrong,
    onPrimary: t.onAccent,
    primaryContainer: t.accentSoft,
    onPrimaryContainer: t.accentStrong,
    secondary: t.accent,
    onSecondary: t.onAccent,
    secondaryContainer: t.accentSoft,
    onSecondaryContainer: t.fg,
    error: t.alertFill,
    onError: t.onAlert,
    surface: t.surface,
    onSurface: t.fg,
    onSurfaceVariant: t.muted,
    outline: t.border,
    outlineVariant: t.border,
    shadow: const Color(0x33000000),
    scrim: const Color(0x99000000),
    inverseSurface: t.fg,
    onInverseSurface: t.surface,
    inversePrimary: t.accent,
  );

  final base = ThemeData(
    useMaterial3: true,
    brightness: brightness,
    colorScheme: scheme,
    scaffoldBackgroundColor: t.bg,
    canvasColor: t.surface,
    dividerColor: t.border,
    fontFamily: AppFonts.body,
    splashFactory: InkSparkle.splashFactory,
    extensions: [TokensExtension(t)],
  );

  return base.copyWith(
    textTheme: TextTheme(
      displaySmall: YayaText.display(t, 30, height: 1.2),
      headlineMedium: YayaText.display(t, 20, height: 1.25),
      titleLarge: YayaText.display(t, 16, height: 1.3),
      titleMedium: YayaText.display(t, 14.5, height: 1.35),
      titleSmall: YayaText.body(t, 13, weight: FontWeight.w600),
      bodyLarge: YayaText.body(t, 15, height: 1.6),
      bodyMedium: YayaText.body(t, 12.5, height: 1.6),
      bodySmall: YayaText.body(t, 11.5, height: 1.5),
      labelLarge: YayaText.body(t, 14, weight: FontWeight.w600),
      labelMedium: YayaText.body(t, 12.5, weight: FontWeight.w500),
      labelSmall: YayaText.body(t, 10.5, color: t.muted),
    ),
    iconTheme: IconThemeData(color: t.fg, size: 20),
    dividerTheme: DividerThemeData(color: t.border, thickness: 1, space: 1),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: t.fg,
      contentTextStyle: YayaText.body(t, 13, color: t.surface),
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: t.surface,
      surfaceTintColor: Colors.transparent,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
    ),
    textSelectionTheme: TextSelectionThemeData(
      cursorColor: t.accent,
      selectionColor: t.accentSoft,
      selectionHandleColor: t.accent,
    ),
  );
}
