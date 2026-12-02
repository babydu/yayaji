/// 趋势、统计、分享、历史日等界面文案的英文表。
const Map<String, String> kEnStats = <String, String>{
  // ---- 指标名 / 标题 ----
  '吸出量': 'Pumped volume',
  '吸出量单独统计，不并入瓶喂摄入。':
      'Pumped milk is tracked separately and not counted as bottle feeding.',
  '瓶喂': 'Bottle',
  '瓶喂量': 'Bottle volume',
  '亲喂': 'Breastfeed',
  '亲喂时长': 'Breastfeeding time',
  '辅食': 'Solids',
  '辅食量': 'Solids amount',
  '喂奶': 'Feeding',
  '喂奶次数': 'Feedings',
  '睡眠': 'Sleep',
  '睡眠时长': 'Sleep duration',
  '睡眠段数': 'Sleep segments',
  '夜醒': 'Night waking',
  '夜醒次数': 'Night wakings',
  '尿裤': 'Diapers',
  '换尿裤次数': 'Diaper changes',
  '尿尿': 'Pee',
  '尿尿次数': 'Pee count',
  '拉屎': 'Poop',
  '拉屎次数': 'Poop count',
  '喝水': 'Water',
  '喝水量': 'Water intake',
  '日晒': 'Sunlight',
  '晒太阳时长': 'Sunlight time',
  '体温': 'Temperature',
  '用药': 'Medicine',
  '用药次数': 'Medicine doses',
  '洗护': 'Care',
  '洗护次数': 'Care sessions',
  '疫苗': 'Vaccines',
  '疫苗记录': 'Vaccine records',
  '出牙': 'Teething',
  '出牙记录': 'Teething records',
  '测量': 'Measurements',
  '测量记录': 'Measurements',
  '{label}次数': '{label} count',
  '{label}用量': '{label} usage',

  // ---- 指标说明 ----
  '只算能记毫升数的奶液，母乳亲喂按分钟另算。':
      'Only milk logged in ml; breastfeeding is counted in minutes separately.',
  '亲喂按分钟累计，左右侧分开记的会加在一起。':
      'Breastfeeding is summed in minutes; left and right sides are added together.',
  '不论 g 还是 ml 都按数值相加，不做单位换算。':
      'g and ml are added as numbers without unit conversion.',
  '含亲喂、瓶喂与辅食，每次计一次。':
      'Includes breastfeeding, bottle feeding and solids; each entry counts once.',
  '按育儿日累计，跨夜睡眠记在醒来那天。':
      'Counted by parenting day; overnight sleep is logged on the wake-up day.',
  '尿尿、拉屎与混合都各计一次。':
      'Pee, poop and mixed each count once.',
  '只算喝水记录，奶液不计入。': 'Only water records count; milk is excluded.',
  '只有「户外」计入日晒，阳台与窗边不算。':
      'Only "outdoors" counts as sunlight; balcony and window do not.',
  '每天取最高一次；37.5 °C 以上视为发热。':
      'Highest reading per day; 37.5 °C or above is considered fever.',

  // ---- 类别名 ----
  '换尿裤': 'Diaper',
  '晒太阳': 'Sunlight',
  '随手记': 'Notes',
  '记录': 'Record',
  '自定义记录': 'Custom record',

  // ---- 每日小结 ----
  '1 次': '1 time',
  '{n} 次': '{n} times',
  '瓶喂 {v} {unit}': 'Bottle {v} {unit}',
  '亲喂 {v} 分': 'Breastfeed {v} min',
  '辅食 {v}（g/ml 合计）': 'Solids {v} (g/ml combined)',
  '共 {dur} · {count}': 'Total {dur} · {count}',
  '{count} · 最高 {v} °C': '{count} · high {v} °C',
  '身长 {v} cm': 'Length {v} cm',
  '体重 {v} kg': 'Weight {v} kg',
  '头围 {v} cm': 'Head {v} cm',
  '{n} 条': '{n} entries',
  '{first} 等 {n} 条': '{first} and {n} entries',
  '{name} ×{n}': '{name} ×{n}',
  '{name} {v} {unit}': '{name} {v} {unit}',
  '{v} {unit}': '{v} {unit}',

  // ---- 统计区间 ----
  '近 7 天': 'Last 7 days',
  '近 30 天': 'Last 30 days',
  '本月': 'This month',
  '上月': 'Last month',
  '自定义': 'Custom',
  '自定义区间': 'Custom range',
  '{from} – {to}': '{from} – {to}',

  // ---- 构成 ----
  '喂养构成': 'Feeding breakdown',
  '睡眠构成': 'Sleep breakdown',
  '尿裤构成': 'Diaper breakdown',
  '喝水构成': 'Water breakdown',
  '母乳瓶喂': 'Pumped milk',
  '配方奶': 'Formula',
  '夜间睡眠': 'Night sleep',
  '白天小睡': 'Day naps',
  '混合': 'Mixed',
  '干爽': 'Dry',
  '其他': 'Other',
  '白开水': 'Water',
  '水杯': 'Cup',
  '吸管杯': 'Straw cup',

  // ---- 趋势页标签 / 空态 ----
  '昨天': 'Yesterday',
  '近 7 天均值': '7-day average',
  '上周同期': 'Same days last week',
  '均值': 'Avg',
  '上周': 'Last week',
  '出牙、测量、用药、疫苗不跟随统计区间，已移到「健康 · 健康事项」。':
      'Teething, measurements, medicine and vaccines do not follow the range; see Health · Health events.',
  '日常统计': 'Daily stats',
  '{span} · {n} 天{weekly}': '{span} · {n} days{weekly}',
  ' · 按周汇总': ' · weekly totals',
  '正在读取这段时间的记录…': 'Loading records for this range…',
  '数据只在本机读取，稍等一下。':
      'Data is read only on this device. One moment.',
  '{range}还没有记录': 'No records in {range} yet',
  '空态': 'Empty',
  '记下第一笔之后，这里会按类别生成走势图、均值与构成。没有记录的日期按 0 计，不代表那天真的一无所记。':
      'After the first entry, trend charts, averages and breakdowns will appear by category. Days without records count as 0, which does not mean nothing was recorded.',
  '选择统计区间': 'Select a range',
  '确定': 'OK',
  '最多统计 {n} 天，已截取最近一段': 'Up to {n} days; the latest span was kept',
  '对比 {from}–{to}{note}': 'vs {from}–{to}{note}',
  '（按日期对齐，月末多出的天数不参与）':
      ' (date-aligned; extra month-end days excluded)',
  '{range}{title}': '{range} · {title}',
  '记录卡': 'Record card',
  '{unit} / {per}': '{unit} / {per}',
  '周': 'week',
  '日': 'day',
  '天': 'day',
  '，{which} {v} {unit}（{at}）': ', {which} {v} {unit} ({at})',
  '单周最高': 'weekly high',
  '最高': 'high',
  '{range}平均 {v} {unit} / 日{max}。':
      '{range} average {v} {unit} / day{max}.',
  '{range}没有这一类记录。': 'No records of this type in {range}.',
  '趋势线平均每{per}{dir} {v} {unit}，只是这段时间的方向提示，不是预测。':
      'The trend line {dir} by {v} {unit} per {per}; this is a direction hint, not a forecast.',
  '增加': 'increases',
  '减少': 'decreases',
  '图形': 'Chart',
  '折线': 'Line',
  '柱状': 'Bar',
  '{label}没有记录，暂时无从对比。': 'No {label} records, so no comparison yet.',
  '{range}里有 {n} 天有本机记录{tail}。':
      '{range} has {n} days with local records{tail}.',
  '；按周汇总，每格是 7 天合计': '; weekly totals, each bar is a 7-day sum',
  '；没有记录的日期按 0 计': '; days without records count as 0',
  '{range}按{period}构成': '{range} by {period}',
  '每根柱子是当天的喂养次数，按亲喂、母乳瓶喂、配方奶、辅食分层。':
      "Each bar is one day's feeding count, split into breastfeed, pumped milk, formula and solids.",
  '睡眠按与 18:00–06:00 的重叠时长拆成夜间和白天，各层相加等于当天睡眠总时长。':
      "Sleep is split into night and day by overlap with 18:00–06:00; the layers sum to the day's total sleep.",
  '每根柱子是当天换尿裤的次数，按尿尿、拉屎、混合、干爽分层。':
      "Each bar is one day's diaper changes, split into pee, poop, mixed and dry.",
  '每根柱子是当天的喝水量，按白开水、水杯、吸管杯分层。':
      "Each bar is one day's water intake, split into water, cup and straw cup.",
  '区间超过 {n} 天，每根柱子是 7 天合计。':
      'The range exceeds {n} days, so each bar is a 7-day sum.',

  // ---- 对比卡 ----
  '今天 vs 对照': 'Today vs baseline',
  '{date} · 今天': '{date} · Today',
  '今天和{base}都没有可对比的记录。':
      'No comparable records for today or {base}.',
  '对比值按育儿日统计；基线为 0 时不显示百分比，用「—」表示。近 7 天均值取今天之前的 7 天，没有记录的日期按 0 计。':
      'Comparison values use parenting days; when the baseline is 0, a dash is shown instead of a percentage. The 7-day average covers the 7 days before today, counting days without records as 0.',
  '指标': 'Metric',
  '今天': 'Today',
  '变化': 'Change',
  '{v} 小时': '{v} hr',

  // ---- 睡眠条带 ----
  '睡眠条带': 'Sleep strip',
  '最近 {n} 天 · {from} → 次日 {to}':
      'Last {n} days · {from} → next day {to}',
  '最近 {n} 天没有睡眠记录，记一段睡眠后这里会出现条带。':
      'No sleep records in the last {n} days; log a sleep and the strip will appear.',
  '夜间 {from}–{to}': 'Night {from}–{to}',
  '不足 15 分钟': 'Under 15 min',
  '近 {n} 天平均每夜 {avg}{longest}。条带按睡眠实际发生的时段绘制：一段跨夜睡眠整段画在它发生的那一夜，与「今日概览」按醒来日累计的口径会差一天；夜醒次数按当夜记录统计。':
      "Over the last {n} days, average {avg} per night{longest}. The strip is drawn by when sleep actually happened: a night-spanning sleep is drawn entirely on the night it began, so it may differ by one day from Today's overview, which counts by wake-up day; night wakings are counted for that night.",
  '，最长 {dur}（{date}）': ', longest {dur} ({date})',
  '无睡眠': 'No sleep',
  '{n} 段': '{n} segments',
  '夜醒 {n} 次': '{n} night wakings',
  '浅色 = {label}': 'Light = {label}',

  // ---- 图表 / 稀疏事件 ----
  '按天构成堆叠图，共 {n} 根柱子，最高合计 {v} {unit}':
      'Daily stacked chart with {n} bars; highest total {v} {unit}',
  '近 {n} 天没有体温记录，记一次体温后这里会出现区间点图。':
      'No temperature records in the last {n} days; log a temperature and the range plot will appear.',
  '近 {n} 天共 {m} 次测量，最高 {v} °C；竖线是当天的最低到最高。37.5 °C 以上视为发热。':
      "{m} temperature readings over the last {n} days, highest {v} °C; each vertical line spans the day's low to high. 37.5 °C or above is considered fever.",
  '所选范围内没有这类记录。': 'No records of this type in the selected range.',
  '已接种': 'Vaccinated',
  '已预约': 'Booked',
  '已推迟': 'Delayed',
  '牙位': 'Tooth position',
  '、': ', ',
  '所选范围内共 {n} 次测量，最近一次在 {date}。':
      '{n} measurements in the selected range; latest on {date}.',

  // ---- 今日日间 / 夜间 ----
  '今日日间与夜间': 'Today: day and night',
  '今日': 'Today',
  '日间记录': 'Day records',
  '夜间记录': 'Night records',
  '夜间占比': 'Night share',
  '今日列表共 {total} 条记录，其中 {night} 条落在夜间（18:00 – 次日 06:00）。夜间占比高通常意味着夜醒频繁。':
      '{total} records today, {night} of them at night (18:00 – 06:00 next day). A high night share usually means frequent night wakings.',

  // ---- 单位 ----
  '次': 'times',
  '分': 'min',
  '颗': 'items',
  '段': 'segments',
};
