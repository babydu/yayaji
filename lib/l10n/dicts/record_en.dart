/// 记录表单、类别面板、附件、自定义类别等界面文案的英文表。
const Map<String, String> kEnRecord = <String, String>{
  // ---- 表单标题 ----
  '记录{name}': 'Log {name}',
  '编辑{name}': 'Edit {name}',
  '编辑': 'Edit',

  // ---- 日期 / 时间选择 ----
  '选择开始日期': 'Select start date',
  '选择日期': 'Select date',
  '选择结束日期': 'Select end date',
  '选择开始时间': 'Select start time',
  '选择时间': 'Select time',
  '时间': 'Time',
  '晚于现在': 'In the future',
  '现在': 'Now',
  '-15 分': '-15 min',
  '-30 分': '-30 min',
  '-1 小时': '-1 hr',
  '测量日期可以选更早的一天，时间按当前时刻。':
      'For measurements you can pick an earlier date; the time stays the current moment.',

  // ---- 起止时段 ----
  '开始': 'Start',
  '结束': 'End',
  '结束时刻归属育儿日': 'The end time decides the parenting day',
  '{n} 分': '{n} min',
  '时长': 'Duration',
  '由起止时间自动计算': 'Calculated from start and end',
  '共 {duration}': 'Total {duration}',
  '共 {duration} · 跨夜，按结束时刻归属':
      'Total {duration} · overnight, counted by end time',
  '分侧时长': 'Time per side',
  '一侧喂完接另一侧，各填各的；合计即总时长':
      'Fill each side after feeding; the total is the sum',
  '左侧': 'Left side',
  '右侧': 'Right side',
  '合计 {n} 分；改两侧会同步结束时间':
      'Total {n} min; changing sides updates the end time',
  '两侧都空时，按起止时间与当前类型自动拆分':
      'When both are empty, time is split from the start/end by type',

  // ---- 计时 ----
  '计时': 'Timer',
  '也可以直接手动填写下方起止时间': 'Or fill in the start and end below',
  '现在开始计时': 'Start timer now',
  '退出应用也会继续': 'Keeps running if you leave the app',
  '计时中 · 从 {time} 开始': 'Timing · started at {time}',
  '结束并填入': 'End and fill in',
  '还没有宝宝档案，无法开始计时':
      'No baby profile yet, so the timer cannot start',
  '已开始计时 · {type}，回首页顶部可结束':
      'Timer started · {type}; stop it at the top of Home',
  '通知权限未开启：计时照常进行，只是通知栏不会显示。':
      'Notifications are off: the timer still runs, but it will not appear in the notification bar.',

  // ---- 记录人 / 单位 / 用量 ----
  '记录人': 'Recorded by',
  '单位': 'Unit',
  '时长（分）': 'Duration (min)',
  '用量': 'Amount',
  '{field}（{unit}）': '{field} ({unit})',
  '请填写数值': 'Please enter a value',
  '请填写{unit}': 'Please enter {unit}',
  '数值': 'Number',
  '{type}应在 {min}–{max} {unit} 之间':
      '{type} should be between {min}–{max} {unit}',
  '{field}填写有误': 'Invalid {field}',
  '{field}应在 {min}–{max} {unit} 之间':
      '{field} should be between {min}–{max} {unit}',

  // ---- 属性 / 历史选项 ----
  '可多选': 'Multi-select',
  '管理': 'Manage',
  '{option}（已删除）': '{option} (deleted)',
  '历史选项': 'Previous options',
  '已删除，默认保留': 'Deleted; kept by default',
  '管理「{name}」': 'Manage "{name}"',
  '内置选项只读；自定义选项可以改名或删除，历史记录不会丢。':
      'Built-in options are read-only; custom options can be renamed or deleted, and past entries are kept.',
  '新增选项': 'New option',
  '添加': 'Add',
  '内置': 'Built-in',
  '改名': 'Rename',
  '重命名选项': 'Rename option',
  '1–12 个字': '1–12 characters',
  '保存': 'Save',
  '已改名': 'Renamed',
  '删除': 'Delete',
  '取消': 'Cancel',

  // ---- 牙位图 ----
  '点图可多选': 'Tap the chart to select several',
  '{orientation}；点选多颗，长按可看萌出月龄。':
      '{orientation}; tap multiple teeth, long-press for eruption age.',
  '还没有选中牙位，点图上刚冒出来的那颗牙。':
      'No tooth selected yet. Tap the new tooth on the chart.',
  '已选 {n} 颗：{names}': '{n} selected: {names}',
  '、': ', ',
  '未记录': 'Not recorded',
  '已记录': 'Recorded',
  '已记录 {date}': 'Recorded {date}',
  '已选': 'Selected',
  '，已选中': ', selected',
  '{name}，{state}{picked}': '{name}, {state}{picked}',
  '上牙': 'Upper teeth',
  '下牙': 'Lower teeth',
  '上颌': 'upper jaw',
  '下颌': 'lower jaw',
  '第一磨牙': 'First molar',
  '第二磨牙': 'Second molar',
  '面对孩子看 · 屏幕左 = 孩子的右':
      "Facing your child · screen left = child's right",
  '{name}：孩子的{arch}{side}，从中间数第 {i} 颗（{kind}），一般 {range} 萌出。':
      "{name}: on the child's {arch}, {side}, #{i} from the center ({kind}); usually erupts at {range}.",

  // ---- 疫苗 / 测量 ----
  '疫苗名称': 'Vaccine',
  '剂次': 'Dose',
  '如 1': 'e.g. 1',
  '接种点': 'Clinic',
  '批号': 'Batch',
  '选填': 'Optional',

  // ---- 备注 ----
  '文字': 'Text',
  '选填，如：今天第一次自己翻身':
      'Optional, e.g. first time rolling over today',
  '备注': 'Note',
  '选填，如：吃完就睡了': 'Optional, e.g. fell asleep right after eating',

  // ---- 就诊 ----
  '机构 / 科室': 'Clinic / department',
  '选填，如：市妇幼 儿科': 'Optional, e.g. City MCH, Pediatrics',
  '诊断': 'Diagnosis',
  '选填，如：急性上呼吸道感染':
      'Optional, e.g. acute upper respiratory infection',
  '医嘱': 'Doctor’s advice',
  '选填，如：多喝水，观察三天':
      'Optional, e.g. drink water, watch for three days',
  '复诊日期': 'Follow-up date',
  '未设置': 'Not set',
  '复诊日期可以选未来的一天，健康页会按日期提示。':
      'The follow-up date can be in the future; the health page will remind you.',
  '选择复诊日期': 'Select the follow-up date',

  // ---- 保存 / 删除 ----
  '保存中…': 'Saving…',
  '保存修改': 'Save changes',
  '保存记录': 'Save entry',
  '删除这条记录？': 'Delete this record?',
  '{title} 删除后无法恢复。': '{title} will be permanently deleted.',
  '删除失败，记录仍在，请重试':
      'Delete failed; the entry is still here. Please try again.',
  '记录保存失败，附件已回滚':
      'Could not save the entry; attachments were rolled back',
  '记录时间不能晚于现在': "Record time can't be in the future",

  // ---- 校验 ----
  '身长、体重、头围至少填一项':
      'Fill in at least one of length, weight, or head circumference',
  '写一句话或加一张照片 / 视频再保存':
      'Write a note or add a photo / video before saving',
  '请填写完整的开始/结束日期与时刻':
      'Fill in both the start and end date and time',
  '结束时间早于开始时间，请检查日期':
      'The end time is before the start time; check the dates',
  '单段时长不能超过 24 小时，请检查起止日期':
      'A single span cannot exceed 24 hours; check the dates',
  '结束时间不能晚于现在': "The end time can't be later than now",
  '时间填写有误': 'The time is invalid',

  // ---- 附件 ----
  '照片 / 视频': 'Photos / videos',
  '可以先拍照或选图，保存记录时一起存好；不保存就不会留下文件。':
      'Take a photo or pick one now; files are saved with the entry and discarded if you cancel.',
  '计入成长相册': 'Add to growth album',
  '默认计入；关掉后只留在这条记录里，适合便便这类不想进相册的照片。只影响之后添加的照片 / 视频。':
      'On by default; turn it off to keep photos only in this entry, e.g. for diapers. Only affects photos / videos added later.',
  '拍照': 'Camera',
  '相册': 'Gallery',
  '视频': 'Video',
  '还没有附件。点下面的「拍照」「相册」或「视频」添加。':
      'No attachments yet. Use Camera, Gallery, or Video below to add one.',
  '照片和视频只存在这台手机上；覆盖安装会保留，卸载会清空；「导出完整备份」会把它们一起打包，只导出数据时不含附件。':
      'Photos and videos stay on this phone; they survive reinstalling and are wiped on uninstall. "Export full backup" bundles them; data-only export excludes attachments.',
  '不入相册': 'Not in album',
  '用系统打开': 'Open in system app',
  '点开看大图': 'Tap for full size',
  '每条记录最多 {n} 个附件': 'Up to {n} attachments per entry',
  '每条记录最多 {n} 个附件，多选的先加前 {room} 个':
      'Up to {n} attachments per entry; only the first {room} were added',
  '打不开相机，请检查系统相机权限后再试':
      "Can't open the camera. Check camera permission and try again.",
  '打不开相册，请稍后再试': "Can't open the gallery. Try again later.",
  '正在保存视频…': 'Saving video…',
  '已添加视频 {size}，播放交给系统':
      'Video added ({size}); it will play in your system app',
  '视频没有保存成功，请重试': 'Video could not be saved. Please try again.',
  '正在压缩第 {i} / {total} 张…': 'Compressing photo {i} / {total}…',
  '已添加 1 张照片': '1 photo added',
  '已添加 {n} 张照片': '{n} photos added',
  '已移除附件': 'Attachment removed',
  '手机上还没有能打开这个视频的应用':
      'No app on this phone can open this video yet',
  '这个视频打不开，请稍后再试':
      "This video can't be opened. Try again later.",
  '照片还在处理，请稍等一下再保存':
      'Photos are still processing. Wait a moment before saving.',

  // ---- 自定义类别 ----
  '编辑自定义类别': 'Edit custom category',
  '新建自定义类别': 'New custom category',
  '这个类别用来记什么？\n比如「拍嗝」记次数、「黄疸观察」记数值。填好下面的名称和记法，以后就能像自带类别一样记录、看小结。':
      'What will this category record?\nFor example, count burps or track jaundice values. Fill in the name and how to record below, then use it like a built-in category.',
  '先用一个模板': 'Start from a template',
  '名称': 'Name',
  '例如：拍嗝、黄疸观察': 'e.g. Burping, Jaundice',
  '图标': 'Icon',
  '颜色': 'Color',
  '按什么记': 'Measure by',
  '次数': 'Count',
  '容量': 'Volume',
  '次 / ml / 分': 'times / ml / min',
  '每按一次加多少': 'Step per tap',
  '「每按一次加多少」决定加减按钮一次变多少；填 0.1 就能记一位小数。':
      '"Step per tap" sets how much the +/− buttons change; use 0.1 for one decimal place.',
  '默认数量': 'Default amount',
  '常用数量': 'Presets',
  '填一个数': 'Enter a number',
  '记录开始和结束时间': 'Record start and end times',
  '记时长时打开，时间线会显示起止时刻。':
      'Turn on for durations; the timeline will show start and end times.',
  '只有「时长」可以记起止时间。':
      'Only "Duration" can record start and end times.',
  '删除这个类别': 'Delete this category',
  '创建类别': 'Create category',
  '删除这个类别？': 'Delete this category?',
  '「{name}」会从记录入口里消失，已经记过的条目不删，仍然能在时间线里查看和编辑。':
      '"{name}" will disappear from the record shortcuts. Existing entries stay and can still be viewed and edited on the timeline.',
  '常用数量请填一个大于 0 的数':
      'Enter a number greater than 0 for a preset',
  '这个常用数量已经有了': 'That preset already exists',
  '常用数量最多填 {n} 个': 'Up to {n} presets',
  '黄疸观察': 'Jaundice',
  '关闭': 'Close',
};
