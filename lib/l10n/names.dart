/// 名称显示层：内置类别 / 类型 / 属性选项 / 疫苗名跟随界面语言，
/// 用户自定义的类别与选项一律原样显示。
///
/// 记录里存的是写入当时的中文规范值（内置项）或用户原文（自定义项），
/// 这里只负责「展示」，不改写任何存储内容。
library;

import 'tr.dart';

/// 内置类别 key → 中文规范名。
const Map<String, String> kBuiltinCategoryLabels = {
  'milk': '喂奶',
  'pump': '吸奶',
  'diaper': '换尿裤',
  'water': '喝水',
  'sun': '晒太阳',
  'sleep': '睡眠',
  'vax': '疫苗',
  'temp': '体温',
  'measure': '测量',
  'med': '用药',
  'visit': '就诊',
  'care': '洗护',
  'tooth': '出牙',
  'journal': '随手记',
};

/// 内置类别的显示名。未知 key 回落「记录」。
String displayCategoryLabel(String key) {
  final zh = kBuiltinCategoryLabels[key];
  return tr(zh ?? '记录');
}

/// 类型显示名。[builtin] 为 false 时（自定义类别）按用户原文显示。
String displayType(String type, {bool builtin = true}) {
  if (type.isEmpty) return '';
  return builtin ? tr(type) : type;
}

/// 属性选项 / 属性名显示。老记录按选项原文快照存，内置项查表翻译。
String displayAttr(String raw, {bool builtin = true}) {
  if (raw.isEmpty) return '';
  return builtin ? tr(raw) : raw;
}

/// 疫苗名显示。内置疫苗名跟随语言，用户自定义疫苗名原样。
String displayVax(String raw) => raw.isEmpty ? '' : tr(raw);

/// 测量字段名（身长 / 体重 / 头围）。表单里也走这里，保证同一说法。
String displayField(String raw) => tr(raw);

/// 单位名（分 / 次 / 袋）。数值单位本身（ml、g、cm、kg、°C）不变。
String displayUnit(String raw) => tr(raw);

/// 记录人显示：内置「妈妈 / 爸爸」跟随语言；其他自定义称呼原样。
String displayOperator(String raw) {
  if (raw == '妈妈' || raw == '爸爸') return tr(raw);
  return raw;
}
