/// 内置类别定义。逐项对齐 Web 版 js/categories.js（v0.7.2），
/// 数值范围、增减幅度、默认量、预设与属性可见条件都不重新发明。
library;

/// 非日常的健康事项：出牙、测量、用药、疫苗、就诊。
/// 这类记录稀疏、周期长，不跟随统计区间，改为按事项罗列。
const List<String> kHealthEventCategories = [
  'tooth',
  'measure',
  'med',
  'vax',
  'visit',
];

/// 一个可选类型，如「母乳左」「配方奶」。
class EntryType {
  const EntryType({
    required this.value,
    required this.kind,
    this.unit = '',
    this.amount = 0,
    this.step = 1,
    this.min = 0,
    this.max = 999,
    this.presets = const [],
    this.hasQty = false,
    this.quick = false,
    this.decimals = 0,
    this.units = const [],
    this.convertImperial = true,
  });

  final String value;
  final String kind;
  final String unit;

  /// 可切换的单位；为空表示只能用 [unit]。第一项不是默认值，
  /// 默认值始终是 [unit]，历史记录里存的是当时选的单位。
  final List<String> units;

  /// 是否参与 ml ↔ fl oz 的英制换算。辅食这类「按数值聚合」的类型关掉。
  final bool convertImperial;

  final double amount;
  final double step;
  final double min;
  final double max;
  final List<double> presets;
  final bool hasQty;

  /// 首页快记优先选它；没有标记时取该类别第一个类型。
  final bool quick;
  final int decimals;

  /// 换一个单位，其余字段保持不变（表单选择 g / ml 时用）。
  EntryType withUnit(String next) => EntryType(
    value: value,
    kind: kind,
    unit: next,
    amount: amount,
    step: step,
    min: min,
    max: max,
    presets: presets,
    hasQty: hasQty,
    quick: quick,
    decimals: decimals,
    units: units,
    convertImperial: convertImperial,
  );
}

/// 表单里的模式（目前只有喂奶：亲喂 / 瓶喂 / 辅食）。
class ModeDef {
  const ModeDef(this.id, this.label, this.kinds);
  final String id;
  final String label;
  final List<String> kinds;
}

/// 属性选择项。kinds 为空表示所有类型都显示。
class AttrDef {
  const AttrDef({
    required this.id,
    required this.label,
    required this.options,
    this.multi = false,
    this.exclusive = '',
    this.kinds = const [],
    this.types = const [],
  });

  /// 稳定标识：自定义选项按 类别 + 该 id 归档，改名不影响历史记录。
  final String id;
  final String label;
  final List<String> options;
  final bool multi;

  /// 多选时的互斥项（如「无反应」）。
  final String exclusive;
  final List<String> kinds;

  /// 只在指定类型下显示（如奶粉品牌只给「配方奶」）；为空表示不限。
  final List<String> types;

  bool visibleFor(EntryType t) =>
      (kinds.isEmpty || kinds.contains(t.kind)) &&
      (types.isEmpty || types.contains(t.value));
}

/// 测量类别的数值字段。
class MeasureField {
  const MeasureField({
    required this.key,
    required this.label,
    required this.unit,
    required this.min,
    required this.max,
    required this.step,
    required this.decimals,
  });

  final String key;
  final String label;
  final String unit;
  final double min;
  final double max;
  final double step;
  final int decimals;
}

class ToggleDef {
  const ToggleDef(this.label, this.text, {this.kinds = const []});
  final String label;
  final String text;

  /// 只在指定类型下出现；为空表示不限。
  final List<String> kinds;

  bool visibleFor(EntryType t) => kinds.isEmpty || kinds.contains(t.kind);
}

class TextFieldDef {
  const TextFieldDef({
    required this.label,
    required this.hint,
    required this.placeholder,
    this.maxlength = 24,
  });

  final String label;
  final String hint;
  final String placeholder;
  final int maxlength;
}

class CategoryDef {
  const CategoryDef({
    required this.key,
    required this.title,
    required this.label,
    required this.types,
    this.customId = '',
    this.modes = const [],
    this.span = false,
    this.spanKinds = const [],
    this.attrs,
    this.colorAttrs,
    this.delayReasons,
    this.extraAttrs = const [],
    this.vaxNames = const [],
    this.fields = const [],
    this.dateField = false,
    this.formOnly = false,
    this.toggle,
    this.textField,
    this.allowFutureKinds = const [],
  });

  final String key;

  /// 自定义类别的 id；内置类别为空。
  final String customId;
  final String title;
  final String label;
  final List<EntryType> types;
  final List<ModeDef> modes;
  final bool span;
  final List<String> spanKinds;
  final AttrDef? attrs;
  final AttrDef? colorAttrs;
  final AttrDef? delayReasons;

  /// 追加属性组：与 attrs 一样只是便于表单统一遍历，不含额外语义。
  final List<AttrDef> extraAttrs;
  final List<String> vaxNames;
  final List<MeasureField> fields;
  final bool dateField;
  final bool formOnly;
  final ToggleDef? toggle;
  final TextFieldDef? textField;
  final List<String> allowFutureKinds;

  bool isSpanType(EntryType t) => span || spanKinds.contains(t.kind);

  String modeOf(EntryType? t) {
    if (t == null || modes.isEmpty) return '';
    for (final m in modes) {
      if (m.kinds.contains(t.kind)) return m.id;
    }
    return '';
  }

  List<EntryType> typesOfMode(String mode) {
    if (modes.isEmpty || mode.isEmpty) return types;
    return types.where((t) => modeOf(t) == mode).toList();
  }

  EntryType quickType() =>
      types.firstWhere((t) => t.quick, orElse: () => types.first);

  EntryType? byValue(String value) {
    for (final t in types) {
      if (t.value == value) return t;
    }
    return null;
  }
}

const kCategoryOrder = <String>[
  'milk',
  'pump',
  'diaper',
  'water',
  'sun',
  'sleep',
  'vax',
  'temp',
  'measure',
  'med',
  'visit',
  'care',
  'tooth',
];

const kCategoryIcons = <String, String>{
  'milk': '🍼',
  'pump': '🧴',
  'diaper': '💧',
  'water': '🥤',
  'sun': '☀️',
  'sleep': '🌙',
  'vax': '💉',
  'temp': '🌡️',
  'measure': '📏',
  'med': '💊',
  'visit': '🏥',
  'care': '🛁',
  'tooth': '🦷',
};

/// 一个类别下所有属性组，表单与选项管理共用同一顺序。
List<AttrDef> attrDefsOf(CategoryDef def) => [
  if (def.attrs != null) def.attrs!,
  if (def.colorAttrs != null) def.colorAttrs!,
  if (def.delayReasons != null) def.delayReasons!,
  ...def.extraAttrs,
];

final Map<String, CategoryDef> kCategories = {
  'milk': const CategoryDef(
    key: 'milk',
    title: '记录喂奶',
    label: '喂奶',
    types: [
      EntryType(
        value: '母乳左',
        kind: 'breast',
        unit: '分',
        amount: 15,
        step: 5,
        min: 5,
        max: 60,
        presets: [10, 15, 20, 25, 30],
        hasQty: true,
      ),
      EntryType(
        value: '母乳右',
        kind: 'breast',
        unit: '分',
        amount: 15,
        step: 5,
        min: 5,
        max: 60,
        presets: [10, 15, 20, 25, 30],
        hasQty: true,
      ),
      EntryType(
        value: '母乳双侧',
        kind: 'breast',
        unit: '分',
        amount: 20,
        step: 5,
        min: 5,
        max: 60,
        presets: [15, 20, 25, 30, 40],
        hasQty: true,
      ),
      EntryType(
        value: '配方奶',
        kind: 'bottle',
        unit: 'ml',
        amount: 120,
        step: 10,
        min: 0,
        max: 400,
        presets: [60, 90, 120, 150, 180],
        hasQty: true,
        quick: true,
      ),
      EntryType(
        value: '母乳瓶喂',
        kind: 'bottle',
        unit: 'ml',
        amount: 100,
        step: 10,
        min: 0,
        max: 400,
        presets: [60, 80, 100, 120, 150],
        hasQty: true,
        quick: true,
      ),
      EntryType(
        value: '辅食',
        kind: 'solid',
        unit: 'g',
        units: ['g', 'ml'],
        convertImperial: false,
        amount: 30,
        step: 5,
        min: 0,
        max: 500,
        presets: [10, 20, 30, 50, 80],
        hasQty: true,
      ),
    ],
    modes: [
      ModeDef('breast', '亲喂', ['breast']),
      ModeDef('bottle', '瓶喂', ['bottle']),
      ModeDef('solid', '辅食', ['solid']),
    ],
    spanKinds: ['breast'],
    attrs: AttrDef(
      id: 'solidType',
      label: '辅食种类',
      multi: true,
      options: [
        '米粉',
        '米糊',
        '粥',
        '面条',
        '南瓜泥',
        '胡萝卜泥',
        '西兰花泥',
        '土豆泥',
        '蛋黄',
        '肉泥',
        '鱼泥',
        '肝泥',
        '豆腐',
        '果泥',
        '酸奶',
        '手指食物',
        '南瓜',
        '胡萝卜',
        '红薯',
        '山药',
        '鸡蛋',
        '鸡肉',
        '猪肉',
        '牛肉',
        '苹果',
        '香蕉',
        '牛油果',
      ],
      kinds: ['solid'],
    ),
    extraAttrs: [
      AttrDef(
        id: 'formulaBrand',
        label: '奶粉品牌',
        options: [
          '爱他美',
          '诺优能',
          '惠氏',
          '启赋',
          '美赞臣',
          '蓝臻',
          '雅培',
          '美素佳儿',
          '合生元',
          '飞鹤',
          '星飞帆',
          '君乐宝',
          '伊利',
          '金领冠',
          '贝因美',
          '佳贝艾特',
          'a2',
          '雀巢',
          '明治',
          '喜宝',
        ],
        kinds: ['bottle'],
        types: ['配方奶'],
      ),
      AttrDef(
        id: 'formulaStage',
        label: '段位',
        options: ['1 段', '2 段', '3 段'],
        kinds: ['bottle'],
        types: ['配方奶'],
      ),
      AttrDef(
        id: 'burp',
        label: '拍嗝',
        options: ['已拍嗝', '没拍出', '未拍嗝'],
        kinds: ['breast', 'bottle'],
      ),
    ],
  ),
  // 吸奶：只记「吸出量」，独立于瓶喂摄入。背奶妈妈用来核对产量，
  // 不参与亲喂 / 瓶喂 / 喂奶次数口径，避免与宝宝吃进去的量重复计算。
  'pump': const CategoryDef(
    key: 'pump',
    title: '记录吸奶',
    label: '吸奶',
    types: [
      EntryType(
        value: '吸奶左',
        kind: 'pump',
        unit: 'ml',
        amount: 90,
        step: 10,
        max: 500,
        presets: [60, 80, 100, 120, 150],
        hasQty: true,
      ),
      EntryType(
        value: '吸奶右',
        kind: 'pump',
        unit: 'ml',
        amount: 90,
        step: 10,
        max: 500,
        presets: [60, 80, 100, 120, 150],
        hasQty: true,
      ),
      EntryType(
        value: '吸奶双侧',
        kind: 'pump',
        unit: 'ml',
        amount: 120,
        step: 10,
        max: 600,
        presets: [80, 100, 120, 150, 180],
        hasQty: true,
        quick: true,
      ),
    ],
  ),
  'diaper': const CategoryDef(
    key: 'diaper',
    title: '记录换尿裤',
    label: '换尿裤',
    types: [
      EntryType(value: '尿尿', kind: 'pee'),
      EntryType(value: '拉屎', kind: 'poop'),
      EntryType(value: '混合', kind: 'mixed'),
      EntryType(value: '干爽', kind: 'dry'),
    ],
    attrs: AttrDef(
      id: 'stool',
      label: '大便性状',
      options: [
        '糊状',
        '软条',
        '成形',
        '偏稀',
        '水样',
        '偏干',
        '颗粒状',
        '泡沫状',
        '有奶瓣',
        '有血丝',
        '有黏液',
      ],
      kinds: ['poop', 'mixed'],
    ),
    colorAttrs: AttrDef(
      id: 'urineColor',
      label: '尿液颜色',
      options: ['清亮', '淡黄', '深黄', '橙黄', '茶色'],
      kinds: ['pee', 'mixed'],
    ),
    extraAttrs: [
      AttrDef(
        id: 'peeAmount',
        label: '尿量',
        options: ['偏少', '正常', '偏多'],
        kinds: ['pee', 'mixed'],
      ),
      AttrDef(
        id: 'poopAmount',
        label: '便量',
        options: ['一点点', '适中', '较多'],
        kinds: ['poop', 'mixed'],
      ),
    ],
  ),
  'water': const CategoryDef(
    key: 'water',
    title: '记录喝水',
    label: '喝水',
    types: [
      EntryType(
        value: '白开水',
        kind: 'water',
        unit: 'ml',
        amount: 30,
        step: 10,
        max: 500,
        presets: [20, 30, 50, 80, 120],
        hasQty: true,
      ),
      EntryType(
        value: '水杯',
        kind: 'water',
        unit: 'ml',
        amount: 40,
        step: 10,
        max: 500,
        presets: [20, 40, 60, 80, 100],
        hasQty: true,
      ),
      EntryType(
        value: '吸管杯',
        kind: 'water',
        unit: 'ml',
        amount: 50,
        step: 10,
        max: 500,
        presets: [30, 50, 70, 100, 150],
        hasQty: true,
      ),
    ],
    attrs: AttrDef(
      id: 'container',
      label: '容器',
      options: ['奶瓶', '鸭嘴杯', '吸管杯', '敞口杯', '勺喂'],
    ),
  ),
  'sun': const CategoryDef(
    key: 'sun',
    title: '记录晒太阳',
    label: '晒太阳',
    span: true,
    types: [
      EntryType(
        value: '户外',
        kind: 'outdoor',
        unit: '分',
        amount: 15,
        step: 5,
        max: 180,
        presets: [10, 15, 20, 30, 45],
        hasQty: true,
      ),
      EntryType(
        value: '阳台',
        kind: 'indoor',
        unit: '分',
        amount: 20,
        step: 5,
        max: 180,
        presets: [10, 20, 30, 45, 60],
        hasQty: true,
      ),
      EntryType(
        value: '窗边',
        kind: 'indoor',
        unit: '分',
        amount: 15,
        step: 5,
        max: 180,
        presets: [10, 15, 20, 30, 45],
        hasQty: true,
      ),
    ],
    attrs: AttrDef(
      id: 'weather',
      label: '天气',
      options: ['晴', '多云', '阴', '雨后'],
      kinds: ['outdoor'],
    ),
    extraAttrs: [
      AttrDef(
        id: 'sunProtect',
        label: '防晒方式',
        options: ['未防晒', '涂防晒', '遮阳帽', '遮阳棚', '树荫下'],
        multi: true,
      ),
    ],
  ),
  'sleep': const CategoryDef(
    key: 'sleep',
    title: '记录睡眠',
    label: '睡眠',
    span: true,
    types: [
      EntryType(value: '自然入睡', kind: 'asleep'),
      EntryType(value: '奶睡', kind: 'asleep'),
      EntryType(value: '抱睡', kind: 'asleep'),
      EntryType(value: '夜醒', kind: 'wake'),
      EntryType(value: '醒着', kind: 'awake'),
    ],
    attrs: AttrDef(
      id: 'wakeState',
      label: '醒来状态',
      options: [
        '自主接觉',
        '需哄睡',
        '需抱哄',
        '需喂奶',
        '需安抚奶嘴',
        '哭醒',
        '惊醒',
        '被吵醒',
      ],
    ),
  ),
  'vax': const CategoryDef(
    key: 'vax',
    title: '记录疫苗',
    label: '疫苗',
    allowFutureKinds: ['booked', 'plan', 'delayed'],
    types: [
      EntryType(value: '已接种', kind: 'done'),
      EntryType(value: '已预约', kind: 'booked'),
      EntryType(value: '已推迟', kind: 'delayed'),
      EntryType(value: '待接种', kind: 'plan'),
    ],
    attrs: AttrDef(
      id: 'reaction',
      label: '接种后反应',
      options: ['低热', '红肿', '硬结', '哭闹', '食欲差', '嗜睡', '皮疹'],
      multi: true,
      exclusive: '无反应',
      kinds: ['done'],
    ),
    delayReasons: AttrDef(
      id: 'delayReason',
      label: '推迟原因',
      options: ['生病中', '缺苗缺种', '外出未归', '时间冲突', '其他'],
      kinds: ['delayed'],
    ),
    extraAttrs: [
      AttrDef(
        id: 'site',
        label: '接种部位',
        options: ['左上臂', '右上臂', '左大腿', '右大腿', '口服'],
        kinds: ['done'],
      ),
    ],
    vaxNames: [
      '卡介苗',
      '乙肝疫苗',
      '脊灰灭活',
      '百白破',
      '脊灰减毒',
      'A群流脑',
      '乙脑减毒',
      '麻腮风',
      '甲肝减毒',
      '水痘疫苗',
      '13价肺炎',
      '轮状病毒',
      '流感疫苗',
      '手足口疫苗',
    ],
  ),
  'temp': const CategoryDef(
    key: 'temp',
    title: '记录体温',
    label: '体温',
    types: [
      EntryType(
        value: '腋温',
        kind: 'axillary',
        unit: '°C',
        amount: 36.8,
        step: 0.1,
        min: 34,
        max: 43,
        presets: [36.5, 36.8, 37.2, 37.5, 38.0],
        hasQty: true,
        quick: true,
        decimals: 1,
      ),
      EntryType(
        value: '耳温',
        kind: 'ear',
        unit: '°C',
        amount: 36.9,
        step: 0.1,
        min: 34,
        max: 43,
        presets: [36.5, 36.9, 37.3, 37.6, 38.1],
        hasQty: true,
        decimals: 1,
      ),
      EntryType(
        value: '额温',
        kind: 'forehead',
        unit: '°C',
        amount: 36.7,
        step: 0.1,
        min: 34,
        max: 43,
        presets: [36.3, 36.7, 37.0, 37.4, 37.8],
        hasQty: true,
        decimals: 1,
      ),
      EntryType(
        value: '肛温',
        kind: 'rectal',
        unit: '°C',
        amount: 37.0,
        step: 0.1,
        min: 34,
        max: 43,
        presets: [36.7, 37.0, 37.4, 37.8, 38.3],
        hasQty: true,
        decimals: 1,
      ),
    ],
    attrs: AttrDef(
      id: 'spirit',
      label: '精神状态',
      options: ['精神好', '稍蔫', '烦躁', '嗜睡'],
    ),
    extraAttrs: [
      AttrDef(
        id: 'symptoms',
        label: '伴随症状',
        options: ['咳嗽', '流涕', '鼻塞', '呕吐', '腹泻', '皮疹', '无'],
        multi: true,
        exclusive: '无',
      ),
    ],
  ),
  'measure': const CategoryDef(
    key: 'measure',
    title: '记录测量',
    label: '测量',
    types: [EntryType(value: '身高体重头围', kind: 'body')],
    dateField: true,
    formOnly: true,
    fields: [
      MeasureField(
        key: 'height',
        label: '身长',
        unit: 'cm',
        min: 30,
        max: 120,
        step: 0.1,
        decimals: 1,
      ),
      MeasureField(
        key: 'weight',
        label: '体重',
        unit: 'kg',
        min: 0.5,
        max: 30,
        step: 0.01,
        decimals: 2,
      ),
      MeasureField(
        key: 'head',
        label: '头围',
        unit: 'cm',
        min: 20,
        max: 60,
        step: 0.1,
        decimals: 1,
      ),
    ],
  ),
  'med': const CategoryDef(
    key: 'med',
    title: '记录用药',
    label: '用药',
    types: [
      EntryType(
        value: '维生素D',
        kind: 'supplement',
        unit: 'IU',
        amount: 400,
        step: 100,
        max: 2000,
        presets: [400, 800, 1000],
        hasQty: true,
        quick: true,
      ),
      EntryType(
        value: '益生菌',
        kind: 'supplement',
        unit: '袋',
        amount: 1,
        step: 1,
        max: 5,
        presets: [1, 2],
        hasQty: true,
      ),
      EntryType(
        value: '退热药',
        kind: 'medicine',
        unit: 'ml',
        amount: 5,
        step: 0.5,
        max: 20,
        presets: [2.5, 5, 7.5, 10],
        hasQty: true,
        decimals: 1,
      ),
      EntryType(
        value: '皮肤用药',
        kind: 'topical',
        unit: '次',
        amount: 1,
        step: 1,
        max: 10,
        presets: [1, 2],
      ),
    ],
    attrs: AttrDef(
      id: 'route',
      label: '给药方式',
      options: ['口服', '外用', '滴剂', '鼻喷', '雾化', '栓剂'],
    ),
    toggle: ToggleDef(
      '常规补剂',
      '固定每天补充（如维生素 D），不按需使用',
      kinds: ['supplement'],
    ),
    textField: TextFieldDef(
      label: '药品名称',
      hint: '选填',
      placeholder: '如：布洛芬混悬液',
    ),
  ),
  'visit': const CategoryDef(
    key: 'visit',
    title: '记录就诊',
    label: '就诊',
    dateField: true,
    allowFutureKinds: ['booking'],
    types: [
      EntryType(value: '就诊', kind: 'visit'),
      EntryType(value: '复诊', kind: 'followup'),
      EntryType(value: '复诊预约', kind: 'booking'),
    ],
    attrs: AttrDef(
      id: 'visitDept',
      label: '科室',
      options: ['儿科', '儿保科', '急诊', '皮肤科', '眼科', '口腔科', '其他'],
    ),
  ),
  'care': const CategoryDef(
    key: 'care',
    title: '记录洗护',
    label: '洗护',
    spanKinds: ['touch'],
    types: [
      EntryType(
        value: '洗澡',
        kind: 'bath',
        unit: '次',
        amount: 1,
        step: 1,
        max: 3,
        presets: [1],
        quick: true,
      ),
      EntryType(
        value: '抚触',
        kind: 'touch',
        unit: '分',
        amount: 10,
        step: 5,
        max: 60,
        presets: [5, 10, 15, 20],
        hasQty: true,
      ),
      EntryType(
        value: '脐部护理',
        kind: 'cord',
        unit: '次',
        amount: 1,
        step: 1,
        max: 5,
        presets: [1],
      ),
      EntryType(
        value: '剪指甲',
        kind: 'nail',
        unit: '次',
        amount: 1,
        step: 1,
        max: 3,
        presets: [1],
      ),
    ],
    attrs: AttrDef(
      id: 'cordState',
      label: '脐部状态',
      options: ['干燥', '结痂', '渗液', '红肿', '有异味'],
      kinds: ['cord'],
    ),
    extraAttrs: [
      AttrDef(
        id: 'skin',
        label: '皮肤状态',
        options: ['正常', '干燥', '红臀', '湿疹', '痱子'],
        multi: true,
        exclusive: '正常',
      ),
    ],
  ),
  'tooth': const CategoryDef(
    key: 'tooth',
    title: '记录出牙',
    label: '出牙',
    dateField: true,
    types: [EntryType(value: '乳牙', kind: 'tooth')],
    attrs: AttrDef(
      id: 'toothPos',
      label: '牙位',
      multi: true,
      options: [
        '上颌左中切牙',
        '上颌左侧切牙',
        '上颌左尖牙',
        '上颌左第一乳磨牙',
        '上颌左第二乳磨牙',
        '上颌右中切牙',
        '上颌右侧切牙',
        '上颌右尖牙',
        '上颌右第一乳磨牙',
        '上颌右第二乳磨牙',
        '下颌左中切牙',
        '下颌左侧切牙',
        '下颌左尖牙',
        '下颌左第一乳磨牙',
        '下颌左第二乳磨牙',
        '下颌右中切牙',
        '下颌右侧切牙',
        '下颌右尖牙',
        '下颌右第一乳磨牙',
        '下颌右第二乳磨牙',
      ],
    ),
    extraAttrs: [
      AttrDef(
        id: 'toothSigns',
        label: '出牙表现',
        options: ['流口水', '爱咬东西', '烦躁', '低热', '睡眠变差', '牙龈红肿', '无'],
        multi: true,
        exclusive: '无',
      ),
    ],
  ),
  // 随手记：只为日常照片 / 视频与一句话留档，不参与统计、趋势与小结。
  'journal': const CategoryDef(
    key: 'journal',
    title: '随手记',
    label: '随手记',
    types: [EntryType(value: '随手记', kind: 'journal')],
  ),
};

CategoryDef? categoryDefOf(String key) => kCategories[key];

/// 快记按宝宝 + 类别 + 类型桶隔离：亲喂的分钟数不会串成瓶喂的毫升。
String lastUsedBucket(String category, EntryType? type) {
  if (type == null) return category;
  if (category == 'milk' || category == 'care') {
    return '$category:${type.kind}';
  }
  return category;
}

/// 属性快照：只保留可见且有值的项，key 为选项文本。
Map<String, String> attrsToMap(AttrDef? def, Iterable<String> selected) {
  if (def == null) return const {};
  final out = <String, String>{};
  for (final s in selected) {
    if (def.options.contains(s) || s == def.exclusive) out[s] = s;
  }
  return out;
}
