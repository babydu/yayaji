/// 轻量本地化层：简体中文原文既是对外文案，也是词典键。
///
/// 这样做的原因：App 里大量名称（内置类别、类型、属性选项、疫苗名）
/// 在旧记录里就是以中文原文快照存下来的。用中文作键，展示时查表即可
/// 把老数据翻成当前语言，不需要迁移库；查不到（用户自定义内容、新加
/// 的文案）时原样回落中文，不会出现空值或中英混杂的拼接。
library;

import 'app_lang.dart';
import 'dicts/data_en.dart';
import 'dicts/data_tw.dart';
import 'dicts/growth_en.dart';
import 'dicts/growth_tw.dart';
import 'dicts/me_en.dart';
import 'dicts/me_tw.dart';
import 'dicts/names_en.dart';
import 'dicts/names_tw.dart';
import 'dicts/record_en.dart';
import 'dicts/record_tw.dart';
import 'dicts/shell_en.dart';
import 'dicts/shell_tw.dart';
import 'dicts/stats_en.dart';
import 'dicts/stats_tw.dart';

/// 当前界面语言。由 [YayaApp] 在每次构建前写入，供纯函数（统计、分享、
/// 通知文案）在没有 BuildContext 的地方取用。
AppLang kAppLang = AppLang.zh;

void setAppLang(AppLang lang) {
  kAppLang = lang;
}

Map<String, String>? _enCache;
Map<String, String>? _twCache;

Map<String, String> get _enTable => _enCache ??= <String, String>{
  ...kEnNames,
  ...kEnShell,
  ...kEnRecord,
  ...kEnStats,
  ...kEnGrowth,
  ...kEnMe,
  ...kEnData,
};

Map<String, String> get _twTable => _twCache ??= <String, String>{
  ...kTwNames,
  ...kTwShell,
  ...kTwRecord,
  ...kTwStats,
  ...kTwGrowth,
  ...kTwMe,
  ...kTwData,
};

/// 合并后的英文 / 繁中词典，只给测试做「键覆盖率」校验用。
///
/// 词典键必须与 `tr` / `trn` 的源码键逐字一致：源码里是简体，繁体只出现在值里。
/// 写成公开 getter 是为了让测试直接拿到这里合并好的完整词典，
/// 以后新增词典模块也不会漏检。
Map<String, String> get kEnDict => _enTable;
Map<String, String> get kTwDict => _twTable;

final RegExp _slot = RegExp(r'\{(\w+)\}');

/// 翻译一段以简体中文原文为键的文案。
///
/// [args] 用于替换 `{name}` 形式的占位符。占位符缺值时保持原样，
/// 不写入空串，避免生成「今天 条记录」这类断句。
String tr(String zh, [Map<String, Object?>? args]) {
  var text = zh;
  if (kAppLang == AppLang.en) {
    text = _enTable[zh] ?? zh;
  } else if (kAppLang == AppLang.zhTw) {
    text = _twTable[zh] ?? zh;
  }
  if (args != null && args.isNotEmpty && text.contains('{')) {
    text = text.replaceAllMapped(_slot, (m) {
      final key = m.group(1)!;
      if (!args.containsKey(key)) return m.group(0)!;
      final v = args[key];
      if (v == null) return m.group(0)!;
      // 数值原样转字符串：需要小数的调用方已自行格式化，不能在这里抹掉 .0。
      return v.toString();
    });
  }
  return text;
}

/// 带单复数的翻译：中文用 [zhOne] / [zhMany] 两句原文作键，
/// 英文词典里分别给出单数与复数形式。`{n}` 会自动注入。
String trn(
  int n,
  String zhOne,
  String zhMany, [
  Map<String, Object?>? args,
]) {
  final key = n == 1 ? zhOne : zhMany;
  return tr(key, <String, Object?>{...?args, 'n': n});
}
