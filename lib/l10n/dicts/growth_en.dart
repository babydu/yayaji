/// 成长、健康、里程碑等界面文案的英文表。
const Map<String, String> kEnGrowth = <String, String>{
  // ---- 成长曲线 ----
  '成长曲线': 'Growth curve',
  '{range} · {sex}': '{range} · {sex}',
  '先补出生日期': 'Add birth date first',
  '还没有{v}记录。': 'No {v} records yet.',
  '宝宝的测量': 'Your baby’s measurements',
  '男童': 'boys',
  '女童': 'girls',
  '阴影带为 WHO {sex} P3–P97 的近似值，线条是宝宝的每一条真实测量。百分位为粗略估算，只作趋势参考，不构成医学结论。':
      'The shaded band approximates WHO P3–P97 for {sex}; '
          'each line is a real measurement of your baby. '
          'Percentiles are rough estimates for trend reference only '
          'and are not medical conclusions.',
  '还没填出生日期，填好后才能按月龄对照 WHO 参考曲线与百分位。可以在「我的 → 宝宝档案」里补上。':
      'Birth date is not set. Add it to compare against WHO reference '
          'curves and percentiles by age. You can add it under '
          'Me → Baby profile.',
  '最新测量': 'Latest measurements',
  '暂无': 'None yet',
  '身长 in': 'Length in',
  '身长 cm': 'Length cm',
  '体重 lb': 'Weight lb',
  '体重 kg': 'Weight kg',
  '头围 in': 'Head in',
  '头围 cm': 'Head cm',
  '{v}百分位': '{v} percentile',
  '还没有{v}记录，记一次就能看到百分位。':
      'No {v} records yet; add one to see a percentile.',
  '最新一次{v}为 {value} {unit}（{date}，{age}），暂时估算不出百分位。':
      'Latest {v} is {value} {unit} ({date}, {age}); '
          'a percentile can’t be estimated yet.',
  '最新一次{v}为 {value} {unit}（{date}，{age}），约在 WHO 参考的第 {p} 百分位。':
      'Latest {v} is {value} {unit} ({date}, {age}), at about percentile '
          '{p} of the WHO reference.',
  '测量记录与时间线共用一张表：一次记录可只填一项，也可三项一起填。百分位按当前选择的「{v}」计算。':
      'Measurements share one table with the timeline: a record can hold '
          'one value or all three. Percentiles use the selected “{v}”.',
  '测量记录与时间线共用一张表。补上出生日期后才能换算月龄、给出百分位。':
      'Measurements share one table with the timeline. '
          'Add the birth date to calculate age and percentiles.',
  '成长小结': 'Growth summary',
  '后续阶段': 'Later phase',
  '后续': 'Later',
  '按周汇总身长/体重/头围变化与新增里程碑，生成可在本机回看的小结卡片；本轮先完成成长曲线、百分位与测量读写。':
      'Weekly summaries of length, weight and head circumference plus new '
          'milestones, kept on this device for later review. This round covers '
          'growth curves, percentiles and measurement editing.',
  '体重': 'Weight',
  '头围': 'Head circumference',
  '身长': 'Length',
  '{n} 月': '{n} mo',
  '{n} 月龄': '{n} months',

  // ---- 里程碑 ----
  '里程碑': 'Milestones',
  '已达成 1 项': '1 milestone done',
  '已达成 {n} 项': '{n} milestones done',
  '还没有记录。下面这些是可以照着记的能力，点一下就记下达成时间；也可以自己加一条。':
      'No records yet. The abilities below are prompts you can record: '
          'tap one to save when it was reached, or add your own.',
  '可以照着记': 'Ideas to record',
  '加一条': 'Add one',
  '内置的参考项都记过了，有新本领就用「加一条」补上。':
      'All built-in prompts are recorded. Use “Add one” when your baby '
          'learns something new.',
  '月龄区间只是大多数宝宝出现该能力的大致时间，早晚都属正常范围，落后或提前都不用着急；有担心就问儿保医生。':
      'The age range is only when most babies show this ability; earlier or '
          'later is usually normal. Ask your pediatrician if you are concerned.',
  '这个阶段可以留意': 'Worth watching now',
  '快到了': 'Coming up',
  '还早，先放这里': 'Not yet',
  '已记下：{label}': 'Saved: {label}',
  '没有记上，请再试一次': 'Couldn’t save. Please try again.',
  '还没有日期': 'No date yet',
  '记于 {date}': 'Recorded on {date}',
  '取消达成': 'Clear milestone',
  '改日期': 'Change date',
  '关闭': 'Close',
  '选择达成日期': 'Select the date reached',
  '已改为 {date}': 'Changed to {date}',
  '没有改成，请再试一次': 'Couldn’t change it. Please try again.',
  '已取消：{name}': 'Cleared: {name}',
  '取消失败，记录还在': 'Couldn’t clear it; the record is still here.',
  '加一条里程碑': 'Add a milestone',
  '记下什么': 'What happened?',
  '例如：会挥手再见': 'e.g. waves bye-bye',
  '取消': 'Cancel',
  '记下': 'Save',
  '已保存记录': 'Record saved',
  '{name}，{range}': '{name}, {range}',
  '待记录': 'Not recorded',

  // ---- 出牙 ----
  '出牙': 'Teething',
  '已出 1 颗 · 最近 {date}': '1 tooth · latest {date}',
  '已出 {n} 颗 · 最近 {date}': '{n} teeth · latest {date}',
  '还没记录': 'No records yet',
  '第一颗 {date}': 'First tooth {date}',
  '面对孩子看 · 屏幕左 = 孩子的右':
      "Facing your child · screen left = child's right",
  '{orient}；长按单颗牙可看萌出月龄。':
      '{orient}. Long-press a tooth to see its typical eruption age.',
  '点图上对应的那颗牙就能记下出牙日期；同一颗牙只记第一次。':
      'Tap the matching tooth to record the eruption date; '
          'only the first time for each tooth is kept.',
  '点已亮的牙可以改日期或取消，换一颗牙继续记。':
      'Tap a highlighted tooth to change or clear its date, '
          'then record another.',
  '取消第一颗牙记录': 'Clear first tooth record',
  '乳牙萌出的一般顺序（只作参考，点上面的牙位记录具体牙齿）':
      'Typical baby tooth eruption order '
          '(for reference; tap a tooth above to record it)',
  '出牙时间个体差异很大，4 个月前或 12 个月后出第一颗牙都可能是正常的；如果一岁半还没有出牙，建议带去看儿保医生。':
      'Teething timing varies widely: a first tooth before 4 months or after '
          '12 months can both be normal. If there is no tooth by 18 months, '
          'see your pediatrician.',
  '一颗乳牙': 'One baby tooth',
  '{name} 等 {n} 颗': '{name} and {n} teeth in all',

  // ---- 成长一瞥 / 相册 ----
  '成长一瞥': 'Growth peek',
  '还没有照片': 'No photos yet',
  '共 1 张照片': '1 photo',
  '共 {n} 张照片': '{n} photos',
  '在记录里附上照片，就能在这里回看宝宝的成长瞬间——照片只按时间整理，不受统计区间限制。':
      'Attach photos to records to revisit your baby’s moments here—'
          'photos are sorted by time, not limited to a stats range.',
  '先从记录里附一张照片吧。': 'Attach a photo to a record first.',
  '这是随机的旧照片，每次长按都可能不一样。':
      'This is a random past photo; each long-press may show a different one.',
  '看成长相册': 'View growth album',
  '知道了': 'Got it',
  '成长相册': 'Growth album',
  '1 张 · 按记录时间倒序': '1 photo · newest first',
  '{n} 张 · 按记录时间倒序': '{n} photos · newest first',
  '还没有照片。记录时附上一张照片，就会出现在这里。':
      'No photos yet. Attach one when recording and it will appear here.',
  '这张照片打不开了': 'This photo won’t open',
  '{date} · {category}': '{date} · {category}',

  // ---- 健康页 ----
  '健康信号': 'Health signals',
  '{age} · {band}': '{age} · {band}',
  '3 月龄以上': 'Over 3 months',
  '还没填出生日期': 'Birth date not set',
  '体温、尿量与睡眠的阈值会随月龄不同，补上出生日期后才能按年龄段提示；补全前不做婴儿档的默认判断。大便性状不受月龄影响，仍会照常提示。可以在「我的 → 宝宝档案」里补上。':
      'Temperature, urine and sleep thresholds vary by age. Add the birth '
          'date to get age-based alerts; until then, infant defaults are not '
          'applied. Stool texture is not age-dependent and is still checked. '
          'You can add it under Me → Baby profile.',
  '今天没有触发提醒': 'No alerts today',
  '{checked}。不出现提醒不代表绝对健康，宝宝状态以现场观察和医生判断为准。':
      '{checked}. No alert does not guarantee health; rely on in-person '
          'observation and your doctor’s judgment.',
  '判断标准与依据': 'Criteria and sources',
  '疫苗计划': 'Vaccine plan',
  '已接种 {done} · 已预约 {booked} · 待接种 {upcoming} · 已逾期 {overdue}':
      'Vaccinated {done} · Booked {booked} · Due {upcoming} · '
          'Overdue {overdue}',
  '等待出生日期': 'Waiting for birth date',
  '出生日期还没填，填好后才能按应种月龄推算疫苗计划。可以在「我的 → 宝宝档案」里补上。':
      'Birth date is not set. Once added, the vaccine plan can be calculated '
          'by age. You can add it under Me → Baby profile.',
  '建议提前 {lead} 天安排；逾期超过 {over} 天会升级为「建议咨询医生」。疫苗提醒只按出生日期推算，不替代接种门诊的安排。':
      'Schedule {lead} days ahead; overdue by more than {over} days is '
          'escalated to “consult a doctor”. Vaccine reminders are based only '
          'on the birth date and do not replace the clinic’s schedule.',
  '已预约': 'Booked',
  '已逾期': 'Overdue',
  '待接种': 'Due',
  '已推迟': 'Delayed',
  '已接种': 'Vaccinated',
  '体温': 'Temperature',
  '0–3 月龄：37.2°C 起留意，37.5°C 起建议咨询医生，低于 35.5°C 也要关注。':
      '0–3 months: watch from 37.2°C, consult a doctor from 37.5°C, '
          'and also watch below 35.5°C.',
  '3 月龄以上：37.5°C 起留意，38.5°C 起建议咨询医生。':
      'Over 3 months: watch from 37.5°C; consult a doctor from 38.5°C.',
  '耳温减 0.3°C、额温加 0.1°C、肛温减 0.5°C 后，统一按腋温比较。':
      'Ear temperature minus 0.3°C, forehead plus 0.1°C and rectal minus '
          '0.5°C are all compared as axillary temperature.',
  '尿裤与大便': 'Diapers and stools',
  '0–3 月龄每天少于 6 次尿裤、3 月龄以上少于 5 次会提示；比参考少 2 次及以上升级为建议咨询医生。':
      'Alert when wet diapers are under 6 a day at 0–3 months or under 5 '
          'over 3 months; 2 or more below the reference escalates to '
          'consult a doctor.',
  '一天 3 次及以上「偏稀」大便提示观察；出现「有血丝」或「有黏液」直接建议咨询医生。':
      'Three or more “loose” stools in one day prompts watching; '
          '“blood streaks” or “mucus” directly recommends consulting a doctor.',
  '睡眠': 'Sleep',
  '0–3 月龄：低于 12 小时留意，低于 10 小时建议咨询医生。':
      '0–3 months: watch under 12 hours; consult a doctor under 10 hours.',
  '3 月龄以上：低于 11 小时留意，低于 9 小时建议咨询医生。':
      'Over 3 months: watch under 11 hours; consult a doctor under 9 hours.',
  '疫苗': 'Vaccines',
  '按国家免疫规划常见程序与出生日期推算应种日。':
      'Due dates are calculated from the national immunization schedule '
          'and the birth date.',
  '提前 1 / 3 / 7 天进入提醒期；已推迟记录会标注原因。':
      'Reminders start 1 / 3 / 7 days ahead; delayed records note the reason.',
  '超过设定的逾期天数会升级为建议咨询医生，具体安排以接种门诊为准。':
      'Beyond the set overdue days it escalates to consult a doctor; '
          'follow the clinic’s schedule.',
  '出牙是正常发育，不是异常信号，所以这里不会因为它给提醒。':
      'Teething is normal development, not an abnormal signal, '
          'so no alert is raised for it.',
  '第一颗牙大多在 4–10 个月之间出，一岁半还没有出牙建议看儿保医生；出牙时间与顺序可以在「成长 → 出牙」里记。':
      'The first tooth usually appears between 4 and 10 months; if none has '
          'appeared by 18 months, see your pediatrician. Timing and order can '
          'be recorded under Growth → Teething.',
  '出牙期流口水、爱咬东西、轻微烦躁都常见；如果发热到 38°C 以上，按体温那条判断。':
      'Drooling, chewing and mild fussiness are common while teething; '
          'if the temperature reaches 38°C or above, use the temperature rules.',
  '数据来源': 'Sources',
  '· {label}：{note}': '· {label}: {note}',
  '这些提示只根据本机记录做粗略提醒，不构成诊断，也不能替代医生。':
      'These alerts are rough reminders based only on local records. '
          'They are not a diagnosis and cannot replace a doctor.',
  '今天还没有体温、尿裤或睡眠记录，暂时无从判断。补一条体温或尿裤后，这里会自动给出提示。':
      'No temperature, diaper or sleep records today, so there is nothing '
          'to assess yet. Add a temperature or diaper record and alerts will '
          'appear here automatically.',
  '去记一条': 'Record one',
  '{name} 第 {dose} 剂': '{name} · Dose {dose}',
  '应种 {due}': 'Due {due}',
  ' · 上次 {last}': ' · last {last}',
  '{date} 已接种': '{date} · Vaccinated',
  '另有 1 项，临近提醒时会显示在前面':
      '1 more item, shown first when its reminder approaches',
  '另有 {n} 项，临近提醒时会显示在前面':
      '{n} more items, shown first when their reminders approach',

  // ---- 健康事项 ----
  '健康事项': 'Health items',
  '不受统计区间限制 · {n} 条': 'Not limited to stats range · {n} records',
  '全部': 'All',
  '还没有健康事项。出牙、测量、用药、疫苗会在这里按时间排好，不受 7 天窗口限制。':
      'No health items yet. Teething, measurements, medicine and vaccines '
          'will be listed here by time, not limited to the 7-day window.',
  '还没有健康事项。出牙、测量、用药、疫苗、就诊会在这里按时间排好，不受 7 天窗口限制。':
      'No health items yet. Teething, measurements, medicine, vaccines and '
          'visits will be listed here by time, not limited to the 7-day window.',
  '就诊记录': 'Visit records',
  '共 {n} 条': '{n} records',
  '还没有就诊记录。就诊、复诊与复诊预约可以记在这里，复诊日期临近时会在上面提示。':
      'No visits yet. Record visits, follow-ups and follow-up bookings here; '
          'upcoming follow-up dates will be highlighted above.',
  '记一次就诊': 'Record a visit',
  '复诊已逾期 1 天': 'Follow-up 1 day overdue',
  '复诊已逾期 {n} 天': 'Follow-up {n} days overdue',
  '今天复诊': 'Follow-up today',
  '复诊还剩 1 天': '1 day to follow-up',
  '复诊还剩 {n} 天': '{n} days to follow-up',
  '另有 {n} 条，可在下方健康事项里查看':
      '{n} more in health items below',
  '诊断 {v}': 'Diagnosis: {v}',
  '医嘱 {v}': 'Advice: {v}',
  '复诊 {date}': 'Follow-up {date}',
  '这个类别还没有记录。': 'No records in this category yet.',
  '出牙 · {name}': 'Teething · {name}',
  '出牙 · {name} 等 {n} 颗': 'Teething · {name} and {n} teeth in all',
  '已更新记录': 'Record updated',

  // ---- 健康规则 ----
  '建议咨询医生': 'Consult a doctor',
  '观察': 'Watch',
  '已逾期 1 天': '1 day overdue',
  '已逾期 {n} 天': '{n} days overdue',
  '今天': 'Today',
  '还剩 1 天': '1 day left',
  '还剩 {n} 天': '{n} days left',
  '已检查：体温 {t} 次 · 尿裤 {d} 次 · 大便 {p} 次 · 睡眠 {s} 小时':
      'Checked: temperature {t} · diapers {d} · stools {p} · sleep {s} hr',
  '来源：{clock} {what}': 'Source: {clock} {what}',
  '体温偏高，建议咨询医生': 'Temperature high — consult a doctor',
  '体温偏高，建议观察': 'Temperature high — keep watching',
  '体温偏低': 'Temperature low',
  '{age}体温换算成腋温约 {eq}°C，达到 {consult}°C。建议咨询医生，3 月龄以下发热应尽快评估。':
      '{age}: axillary temperature is about {eq}°C, reaching {consult}°C. '
          'Consult a doctor; fever under 3 months should be assessed promptly.',
  '{age}体温换算成腋温约 {eq}°C，达到 {consult}°C。建议咨询医生；若精神反应差、拒奶或呼吸急促请尽快就医。':
      '{age}: axillary temperature is about {eq}°C, reaching {consult}°C. '
          'Consult a doctor; seek care promptly if your baby is lethargic, '
          'refuses feeds or breathes fast.',
  '{age}体温换算成腋温约 {eq}°C，高于 {observe}°C 的留意值。建议复测并观察精神状态、吃奶与尿量；持续升高请咨询医生。':
      '{age}: axillary temperature is about {eq}°C, above the {observe}°C '
          'watch threshold. Recheck and watch mood, feeding and urine output; '
          'consult a doctor if it keeps rising.',
  '体温换算成腋温约 {eq}°C，低于 {low}°C。注意保暖并复测；若伴随反应差或拒奶，建议咨询医生。':
      'Axillary temperature is about {eq}°C, below {low}°C. Keep warm and '
          'recheck; consult a doctor if your baby is lethargic or refuses feeds.',
  '大便性状需要关注': 'Stool texture needs attention',
  '记录出现「{attr}」。建议保留尿裤并咨询医生；若伴随发热、频繁呕吐或精神差，请尽快就医。':
      'Recorded “{attr}”. Keep the diaper and consult a doctor; seek care '
          'promptly if there is fever, frequent vomiting or lethargy.',
  '大便 {text}': 'Stool {text}',
  '稀便次数偏多': 'Frequent loose stools',
  '今天已记录 {n} 次偏稀大便（留意值 {threshold} 次）。建议留意尿量与精神状态，必要时咨询医生。':
      '{n} loose stools recorded today (watch threshold {threshold}). '
          'Watch urine output and mood; consult a doctor if needed.',
  '尿量可能偏少': 'Urine output may be low',
  '尿裤次数偏少': 'Fewer wet diapers',
  '今天记录到 {wet} 次尿湿（尿尿或混合），少于{age}参考的 {floor} 次。建议增加喂养并观察尿液颜色；若尿量持续偏少或精神差，建议咨询医生。':
      'Wet diapers today: {wet} (pee or mixed), below the {floor} reference '
          'for {age}. Feed more often and watch urine color; consult a doctor '
          'if low output continues or your baby is lethargic.',
  '换尿裤 {type}': 'Diaper {type}',
  '来源：今日睡眠记录': 'Source: today’s sleep records',
  '睡眠 {type}': 'Sleep {type}',
  '睡眠时长明显偏少': 'Sleep clearly low',
  '睡眠时长偏少': 'Sleep a bit low',
  '今天累计睡眠 {h} 小时，低于{age}提示线 {limit} 小时。可先排查环境与喂养；持续偏少建议咨询医生。':
      'Total sleep today is {h} hours, below the {limit}-hour alert line for '
          '{age}. Check environment and feeding first; consult a doctor if it '
          'stays low.',
  '今天累计睡眠 {h} 小时，低于{age}留意值 {limit} 小时。建议观察接下来 24 小时的补觉情况。':
      'Total sleep today is {h} hours, below the {limit}-hour watch level for '
          '{age}. Watch how much your baby catches up on over the next 24 hours.',
  '疫苗已过应种日': 'Vaccine due date passed',
  '疫苗进入提醒期': 'Vaccine reminder period',
  '{name} 第 {dose} 剂，应种日 {due}，已逾期 {n} 天。若已在其他门诊接种，请补记一条；具体安排请咨询接种门诊。':
      '{name} · Dose {dose}, due {due}, overdue {n} days. If vaccinated '
          'elsewhere, add a record; ask the clinic for the schedule.',
  '{name} 第 {dose} 剂，应种日 {due}，提醒日 {reminder}。若已在其他门诊接种，请补记一条；具体安排请咨询接种门诊。':
      '{name} · Dose {dose}, due {due}, reminder {reminder}. If vaccinated '
          'elsewhere, add a record; ask the clinic for the schedule.',
  '来源：{name} 接种记录': 'Source: {name} vaccination record',
  '来源：疫苗计划（按出生日期推算）':
      'Source: vaccine plan (calculated from birth date)',

  // ---- 健康依据说明 ----
  '3 月龄以下婴儿发热应尽快由医生评估；腋温 ≥37.5°C 视为发热':
      'Fever in babies under 3 months should be assessed by a doctor promptly; '
          'axillary temperature ≥37.5°C counts as fever',
  '不同测量部位读数有偏差，这里统一换算成腋温来比较':
      'Readings differ by site; here all are converted to axillary '
          'temperature for comparison',
  '腋温 ≥37.5°C 定义为发热（文献，无稳定公开链接）':
      'Fever is defined as axillary temperature ≥37.5°C '
          '(literature; no stable public link)',
  '出生一周后每天 6 次以上湿尿裤；这里按经验取了偏保守的提醒数':
      'After the first week, 6 or more wet diapers a day; the alert count '
          'here is a conservative rule of thumb',
  '0–3 月龄 14–17 小时；4–11 月龄 12–16 小时；这里按偏低的两个范围作参考':
      '0–3 months: 14–17 hours; 4–11 months: 12–16 hours; the lower ends '
          'are used as reference here',
  '婴幼儿稀便、脱水与就医信号；稀便的判断界值来自经验':
      'Loose stools, dehydration and when to seek care in infants; the '
          'loose-stool threshold is based on experience',
  '疫苗应种月龄依据；具体接种以接种门诊安排为准':
      'Basis for vaccine due ages; follow the clinic’s schedule for actual '
          'vaccination',
  'P3–P97 参考范围来源；图表用的是近似取整值，只作示意':
      'Source of the P3–P97 reference range; the chart uses rounded '
          'approximations for illustration',

  // ---- 发育里程碑 ----
  '俯卧抬头': 'Tummy-time head lift',
  '翻身': 'Rolls over',
  '独坐': 'Sits unsupported',
  '匍匐爬': 'Combat crawl',
  '扶站': 'Pulls to stand',
  '独走': 'Walks alone',
  '追视红球': 'Tracks a red ball',
  '两手传递玩具': 'Passes toys hand to hand',
  '拇食指对捏': 'Pincer grasp',
  '逗笑出声': 'Laughs aloud',
  '咿呀学语': 'Babbles',
  '叫爸妈': 'Says mama / dada',
  '第一颗乳牙': 'First tooth',
  '大运动': 'Gross motor',
  '精细动作': 'Fine motor',
  '语言与社交': 'Language & social',
  '自定义': 'Custom',
  '下中切牙': 'Lower central incisor',
  '上中切牙': 'Upper central incisor',
  '上侧切牙': 'Upper lateral incisor',
  '下侧切牙': 'Lower lateral incisor',
  '第一乳磨牙': 'First molar',
  '尖牙': 'Canine',
  '第二乳磨牙': 'Second molar',
  '大多最先出，共 2 颗': 'Usually first; 2 teeth',
  '共 2 颗': '2 teeth',
  '上下各 2 颗': '2 on each jaw',
  '最后 4 颗': 'The last 4 teeth',

  // ---- 月龄口径（阶段 5） ----
  '{range} · {sex}{corrected}': '{range} · {sex}{corrected}',
  ' · 矫正月龄': ' · corrected age',
  '月龄口径': 'Age basis',
  '矫正月龄': 'Corrected age',
  '实际月龄': 'Chronological age',
  '{n} 月龄（矫正）': '{n} months (corrected)',
  '阴影带为 WHO 0–5 岁{sex} P3–P97 的近似值，内层细线为 P15 / P85；线条是宝宝的每一条真实测量。百分位由 LMS 近似估算，只作趋势参考，不构成医学结论。':
      'The shaded band approximates WHO P3–P97 for {sex} aged 0–5 years; '
          'the thinner inner lines are P15 / P85. Each line is a real '
          'measurement of your baby. Percentiles are estimated with an LMS '
          'approximation for trend reference only, not a medical conclusion.',
};
