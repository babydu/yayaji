/// 发育参考项：用作「可以记什么」的提示，不落库。
///
/// 用户勾选达成时才写一条现有的里程碑记录（name / done / date / note），
/// 因此没有新增表、没有新增字段，旧备份与导入导出保持兼容。
library;

import '../l10n/formats.dart';
import '../l10n/tr.dart';

class DevelopmentStage {
  const DevelopmentStage(this.name, this.group, this.fromMonth, this.toMonth);

  /// 存档与匹配用的中文原文，不参与翻译。
  final String name;
  final String group;

  /// 大多数宝宝出现该能力的月龄区间，只作参考。
  final int fromMonth;
  final int toMonth;

  String get displayName => tr(name);
  String get displayGroup => tr(group);
  String get range => fmtMonthRange(fromMonth, toMonth);
}

const kDevelopmentStages = <DevelopmentStage>[
  DevelopmentStage('俯卧抬头', '大运动', 1, 3),
  DevelopmentStage('翻身', '大运动', 3, 6),
  DevelopmentStage('独坐', '大运动', 5, 8),
  DevelopmentStage('匍匐爬', '大运动', 7, 10),
  DevelopmentStage('扶站', '大运动', 8, 11),
  DevelopmentStage('独走', '大运动', 11, 18),
  DevelopmentStage('追视红球', '精细动作', 1, 3),
  DevelopmentStage('两手传递玩具', '精细动作', 5, 8),
  DevelopmentStage('拇食指对捏', '精细动作', 8, 12),
  DevelopmentStage('逗笑出声', '语言与社交', 2, 4),
  DevelopmentStage('咿呀学语', '语言与社交', 3, 6),
  DevelopmentStage('叫爸妈', '语言与社交', 9, 14),
  DevelopmentStage('第一颗乳牙', '出牙', 4, 10),
];

/// 按名字找参考项；库里已有的名字可能带后缀（如「俯卧抬头 45°」），
/// 用前缀匹配，避免同一条能力在页面上出现两次。
DevelopmentStage? developmentStageOf(String name) {
  for (final stage in kDevelopmentStages) {
    if (name == stage.name || name.startsWith(stage.name)) return stage;
  }
  return null;
}

/// 乳牙萌出顺序的一般规律，只作参考，不要求逐颗录入。
class ToothStage {
  const ToothStage(this.name, this.fromMonth, this.toMonth, this.note);

  final String name;
  final int fromMonth;
  final int toMonth;

  /// 存档与匹配用的中文原文，不参与翻译。
  final String note;

  String get displayName => tr(name);
  String get displayNote => tr(note);
  String get range => fmtMonthRange(fromMonth, toMonth);
}

const kToothStages = <ToothStage>[
  ToothStage('下中切牙', 6, 10, '大多最先出，共 2 颗'),
  ToothStage('上中切牙', 8, 12, '共 2 颗'),
  ToothStage('上侧切牙', 9, 13, '共 2 颗'),
  ToothStage('下侧切牙', 10, 16, '共 2 颗'),
  ToothStage('第一乳磨牙', 13, 19, '上下各 2 颗'),
  ToothStage('尖牙', 16, 22, '上下各 2 颗'),
  ToothStage('第二乳磨牙', 25, 33, '最后 4 颗'),
];
