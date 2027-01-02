/// 今日页、外壳、时间轴、计时条等界面文案的英文表。
///
/// 键就是简体中文原文（含 {占位符} 时保持原样），值为英文。
/// 简体中文不需要填表，未命中时自动回落中文原文。
const Map<String, String> kEnShell = <String, String>{
  // ---- 今日页：记录操作与提示 ----
  '已保存记录': 'Record saved',
  '已更新记录': 'Record updated',
  '删除这条记录？': 'Delete this record?',
  '{title} 删除后无法恢复。': '{title} will be permanently deleted.',
  '取消': 'Cancel',
  '删除': 'Delete',
  '已删除：{title}': 'Deleted: {title}',
  '删除失败，记录还在': 'Delete failed; the record is still here.',
  '分享失败，请稍后再试': 'Sharing failed. Please try again later.',
  '选择要查看的日期': 'Select a date to view',
  '正在读取这一天的记录…': 'Loading this day’s records…',

  // ---- 今日页：顶栏与日期 ----
  '今天': 'Today',
  '昨天': 'Yesterday',
  '前天': 'Day before yesterday',
  '当天': 'That day',
  '今日': 'Today',
  '这一天': 'this day',
  '宝宝': 'Baby',
  '未建档案': 'No profile',
  '建立档案': 'Create profile',
  '未填生日': 'No birth date',
  '选择日期': 'Select date',

  // ---- 今日页：概览 ----
  '长按分享今天': 'Long-press to share today',
  '长按分享这一天': 'Long-press to share this day',
  '今日概览': 'Today at a glance',
  '当日概览': 'Day at a glance',
  '含示例 · {meta}': 'Includes samples · {meta}',
  '瓶喂 {unit}': 'Bottle ({unit})',
  '喂奶次': 'Feeds',
  '睡眠 h': 'Sleep (h)',
  '尿裤次': 'Diapers',
  '瓶喂量只算能记毫升数的奶液（配方奶 / 瓶喂母乳），母乳亲喂按分钟另算，{when} ': 'Bottle volume counts only milk logged in ml (formula / pumped milk); breastfeeding is counted in minutes. {when} ',
  ' 分。{when}饮水 ': ' min. Water {when} ',
  '，户外日晒 ': ', outdoor sun ',
  ' 分。': ' min.',
  '以上数字由{scope}全部记录实时汇总，不设任何隐藏基数。长按概览可分享{share}。': 'All numbers above are summed live from every record {scope}; no hidden baseline. Long-press the overview to share a summary of {share}.',

  // ---- 今日页：时间轴 / 小结 / 记录 ----
  '今日时间轴': 'Today’s timeline',
  '当天时间轴': 'Day timeline',
  '24 小时 · {time} 起': '24 hours · starts {time}',
  '今日小结': 'Today’s summary',
  '当日小结': 'Day summary',
  '只算「{name}」{when}（每天 {time} 起算）的记录；没记的类别不显示。': 'Counts only records for “{name}” {when} (day starts at {time}); categories with nothing logged are hidden.',
  '知道了': 'Got it',
  '今日记录': 'Today’s records',
  '当天记录': 'Day’s records',
  '1 条': '1 entry',
  '{n} 条': '{n} entries',
  '今天还没有记录': 'No records yet today',
  '这一天没有记录': 'No records on this day',
  '显示更多（还有 {n} 条）': 'Show more ({n} more)',
  '育儿日以 {time} 为界；跨夜记录按结束时刻归属。数据只保存在本机，{scope}共 {count}。': 'Parenting days are bounded at {time}; overnight records follow their end time. Data stays on this device only; {scope} totals {count}.',
  '1 条记录': '1 record',
  '{n} 条记录': '{n} records',
  '已选中 {time} {title}': 'Selected {time} {title}',
  '编辑': 'Edit',
  '取消选中': 'Deselect',

  // ---- 外壳：首启与导航 ----
  '趋势': 'Trends',
  '健康': 'Health',
  '成长': 'Growth',
  '新建记录': 'New record',

  // ---- 计时条 ----
  '丢弃这段计时？': 'Discard this timer?',
  '丢弃后不会生成记录。': 'No record will be created.',
  '丢弃': 'Discard',
  '换侧': 'Switch side',
  '结束': 'Finish',
  '丢弃计时': 'Discard timer',

  // ---- 时间轴空态与说明 ----
  '这一天还没有记录。记下第一笔后，这里会按时间出现图标和时长色带。': 'No records on this day yet. Once you add one, icons and duration bands will appear along the timeline.',
  '点图标选中，长按直接编辑；上方图标是点记录，下方色带是持续时段，竖线是现在。': 'Tap an icon to select, or long-press to edit. Icons above are point records, bands below are durations, and the vertical line is now.',

  // ---- 轻提示与说明条 ----
  '未保存：{text}': 'Not saved: {text}',
  '关闭这条说明': 'Dismiss this note',
  '先关掉': 'Hide for now',
  '永久不再提示': 'Don’t show again',

  // ---- 类别面板 ----
  '已恢复自动排序': 'Auto order restored',
  '调整顺序': 'Reorder',
  '全部类别': 'All categories',
  '长按拖动': 'Long-press to drag',
  '已按你的顺序排列': 'Arranged in your order',
  '最近记过的排在前面': 'Recently used first',
  '完成': 'Done',
  '排序': 'Sort',
  '手动顺序会一直保留，直到你恢复自动。': 'Your manual order stays until you restore auto.',
  '当前是自动排序（最近使用优先）。': 'Currently auto-sorted (most recent first).',
  '恢复自动': 'Restore auto',
  '自定义类别已有 {n} 个，达到上限；删掉一个才能再建。': 'You already have {n} custom categories, the limit. Delete one to add another.',
  '自定义类别最多 {n} 个；删掉类别不会删掉已经记过的条目。': 'Up to {n} custom categories. Deleting one won’t delete records already logged.',
  '新建类别': 'New category',
  '自定义': 'Custom',

  // ---- 首次启动欢迎 ----
  '欢迎使用芽芽记': 'Welcome to Yaya Journal',
  '芽芽记会把喂奶、睡眠、尿裤、成长与健康记录都留在本机，不需要账号，也不需要联网。\n\n可以先加载一份示例数据看看效果，也可以从空白档案开始。示例记录带独立标记，之后随时能在「我的 → 数据 → 示例数据」导入或清除，不会影响自己记录的内容。':
      'Yaya Journal keeps feeding, sleep, diaper, growth, and health records on '
          'this device. No account and no network needed.\n\nLoad sample data '
          'to explore first, or start with a blank profile. Sample records are '
          'tagged and can be imported or cleared anytime under "Me → Data → Sample data" '
          'without affecting your own entries.',
  '从空白开始': 'Start blank',
  '加载示例数据': 'Load sample data',
  '已加载 {n} 条示例记录': 'Loaded {n} sample records',
  '已创建宝宝档案，可在「我的」里完善信息':
      'Baby profile created. You can complete it under "Me".',

  // 桌面小部件
  '打开': 'Open',
  '更多': 'More',
  '满月': 'Full month',
  '百天': '100 days',
  '周岁': '1st birthday',
  '{n} 周岁': '{n}th birthday',
  '{y} 岁 {m} 个月 {d} 天': '{y}y {m}m {d}d',
  '{y} 岁 {m} 个月': '{y}y {m}m',
  '出生 {n} 天': '{n} days old',
  '未出生': 'Not born yet',
  '预产期': 'Due date',
  '就在今天': 'Today!',
  '还有 {n} 天': '{n} days to go',
  '暂无照片': 'No photos yet',
  '已设为桌面小部件封面': 'Set as home widget cover',
  '设为桌面小部件封面': 'Set as home widget cover',
  '桌面小部件': 'Home screen widgets',
  '数据只来自本机快照，不申请额外权限': 'Rendered from a local snapshot with no extra permissions',
  '快捷记录与今日统计': 'Quick record & daily stats',
  '一键打开喂奶、睡眠、换尿裤记录表单，并查看今日次数与时长': 'Open feeding, sleep, or diaper sheets in one tap and view today’s totals',
  '年龄与纪念节点': 'Age & milestones',
  '显示当前年龄，以及距满月（自然月对日）、百天、周岁等最近节点的倒计时': 'Shows current age and countdown to the next calendar month, 100-day, or birthday milestone',
  '成长相册封面': 'Album cover',
  '在桌面直接展示相册照片；点开照片详情可「设为桌面小部件封面」，点桌面照片直达相册': 'Show album photos on your home screen. Set a cover from any photo detail and tap the widget to open the album',
  '小部件随记录变化自动刷新，年龄节点在每日凌晨更新；未同意隐私政策前桌面只显示初始化提示。': 'Widgets refresh when records change and after midnight. Without privacy consent they only show a setup prompt.',
  '当前平台暂不支持桌面小部件': 'Home widgets are not supported on this platform',
  '请按系统提示确认添加到桌面': 'Confirm adding the widget in the system prompt',
  '请回到桌面长按芽芽记图标添加小部件': 'Long-press the app icon on your home screen to add a widget',
};
