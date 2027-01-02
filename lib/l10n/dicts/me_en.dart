/// 个人中心、设置、语言与通知设置等界面文案的英文表。
const Map<String, String> kEnMe = <String, String>{
  // 宝宝档案
  '已出生': 'Born',
  '未出生': 'Not born yet',
  '请选择预产期': 'Select a due date',
  '已存在同名或同出生日期的宝宝档案': 'A profile with the same name or birth date already exists',
  '出生日期不能晚于今天': 'Birth date cannot be in the future',
  '预产期须早于出生日期': 'Due date must be earlier than birth date',
  '日期格式不正确': 'Invalid date format',
  '宝宝档案': 'Baby profiles',
  '{a} / {b} 个档案': '{a} / {b} profiles',
  '未建档案': 'No profile',
  '先建立宝宝档案': 'Create a baby profile first',
  '出生 {date}': 'Born {date}',
  '编辑': 'Edit',
  '上传照片': 'Upload photo',
  '更换照片': 'Change photo',
  '编辑照片': 'Edit photo',
  '成长相册': 'Growth album',
  '移除照片': 'Remove photo',
  '选图后可拖动、双指缩放并左右转 90°，保存时裁成正方形并压缩为 256×256 JPEG，只保存在本机。':
      'After choosing a photo you can drag, pinch to zoom, and rotate 90° left or '
          'right; it is cropped to a square and saved as a 256×256 JPEG on this '
          'device only.',
  '全部记录': 'All records',
  '1 条': '1 entry',
  '{n} 条': '{n} entries',
  '今日记录': 'Today’s records',
  '家庭成员': 'Family members',
  '1 人': '1 member',
  '{n} 人': '{n} members',
  '未填出生日期': 'Birth date not set',
  '切换': 'Switch',
  '删除档案': 'Delete profile',
  '最多 {n} 个宝宝档案': 'Up to {n} baby profiles',
  '新建宝宝档案': 'New baby profile',
  '记录、里程碑与上次用量都按宝宝隔离；新建后自动切换过去。':
      'Records, milestones, and last-used amounts are kept per baby; a new '
          'profile is switched to automatically.',
  '{a} / {b} 位': '{a} / {b} members',
  '家人': 'Family',
  '默认记录人': 'Default recorder',
  '默认记录人：{name}': 'Default recorder: {name}',
  '设为默认': 'Set as default',
  '删除成员': 'Remove member',
  '最多 {n} 位家庭成员': 'Up to {n} family members',
  '添加家庭成员': 'Add family member',
  '记录表单里的记录人 chips 就是这份列表；删除成员不影响历史记录。':
      'The recorder chips in record forms come from this list; removing a '
          'member does not affect past records.',

  // 语言
  '语言': 'Language',
  '界面语言': 'App language',
  '默认简体中文': 'Defaults to Simplified Chinese',
  '跟随系统': 'System',
  '界面文字、日期与单位随语言切换；已记录的内容按写入时的名称保存，不会被改写。':
      'UI text, dates, and units follow the language; recorded content is saved '
          'with the name it had when written and is not rewritten.',

  // 显示与单位
  '提醒与通知': 'Reminders & notifications',
  '健康提醒数值': 'Health reminder thresholds',
  '提前 {lead} 天 · 逾期 {overdue} 天':
      '{lead} days early · {overdue} days overdue',
  '显示与单位': 'Display & units',
  '显示': 'Display',
  '本机生效': 'Applies to this device',
  '主题': 'Theme',
  '单位': 'Unit',
  'ml · 公制': 'ml · Metric',
  'fl oz · 英制': 'fl oz · Imperial',
  '四套主题与跟随系统已全部接入；切换只改显示，数据与统计结果不受影响。':
      'All four themes and system mode are available; switching only changes '
          'the display, not data or statistics.',
  '日期滑动': 'Date swipe',
  '右滑看前一天': 'Swipe right for previous day',
  '左滑看前一天': 'Swipe left for previous day',
  '只影响首页左右滑动；日期条上的箭头始终是「左＝前一天」。':
      'Only affects swiping on the Home page; arrows on the date bar always '
          'mean “left = previous day”.',
  '育儿日': 'Parenting day',
  '每天 {time} 换日': 'Starts a new day at {time}',
  '早于换日时间的记录算前一天。例如设成 05:00，18 日 05:00 换的尿裤会记在 17 日。':
      'Records before the day-start time count as the previous day. For '
          'example, with 05:00 set, a diaper change at 05:00 on the 18th is '
          'recorded on the 17th.',
  '修改换日时间': 'Change day-start time',

  // 数据
  '数据': 'Data',
  '自定义类别': 'Custom categories',
  '{a} / {b} 个': '{a} / {b}',
  '示例数据': 'Sample data',
  '已加载 {n} 条': '{n} loaded',
  '未加载': 'Not loaded',
  '示例记录覆盖近 45 天的全部类别，并带两张示例照片和头像，方便体验统计图表。\n示例记录都带独立标记，导入不会覆盖已有记录，清除时也只删这一批，自己记的内容、宝宝档案、里程碑和设置都会保留。':
      'Sample records cover every category over the past 45 days, with two sample '
          'photos and an avatar for trying out charts.\nSample records are tagged: '
          'importing never overwrites your entries, and clearing removes only this '
          'batch while keeping your own content, baby profiles, milestones, and settings.',
  '导入示例数据': 'Import sample data',
  '导入示例数据？': 'Import sample data?',
  '重新加载示例数据': 'Reload sample data',
  '重新加载示例数据？': 'Reload sample data?',
  '会先清掉当前这批示例记录，再按今天重新生成一份完整示例。自己记的内容、宝宝档案、里程碑与设置不受影响。':
      'The current sample batch will be cleared and regenerated for today. '
          'Your own entries, baby profiles, milestones, and settings are not affected.',
  '会在当前宝宝档案下生成近 45 天的示例记录（没有档案时自动新建），不会删除或修改你已有的记录。之后可随时在这里清除。':
      'Generates 45 days of sample records under the current baby profile '
          '(or creates one if none exists) without deleting or modifying your '
          'existing records. You can clear them here anytime.',
  '重新加载': 'Reload',
  '已加载 {n} 条示例记录': 'Loaded {n} sample records',
  '加载失败：{error}': 'Load failed: {error}',
  '正在生成示例数据…': 'Generating sample data…',
  '正在清除示例数据…': 'Clearing sample data…',
  '清除示例数据': 'Clear sample data',
  '清除示例数据？': 'Clear sample data?',
  '只会删掉示例记录、示例里程碑、示例照片与示例头像，你自己记的内容、宝宝档案、家人与设置都会保留。此操作不能撤销。':
      'Only sample records, milestones, photos, and the sample avatar are '
          'deleted. Your own entries, baby profiles, family members, and settings '
          'are kept. This cannot be undone.',
  '清除': 'Clear',
  '已清除 {n} 条示例记录': 'Cleared {n} sample records',
  '没有需要清除的示例记录': 'No sample records to clear',
  '清除失败：{error}': 'Clear failed: {error}',

  // 备份与导出
  '备份与导出': 'Backup & export',
  '完整备份 · JSON · CSV': 'Full backup · JSON · CSV',
  '导出完整备份（zip，含照片）': 'Export full backup (zip, with photos)',
  '只导出数据（JSON，不含照片）': 'Export data only (JSON, no photos)',
  '导出 CSV 表格': 'Export CSV table',
  '导入备份（zip 或 JSON）': 'Import backup (zip or JSON)',
  '完整备份把照片、缩略图与头像一起打进 zip，换机导入后图片会一起回来；只导出数据则只有文字记录与附件引用。早期版本的导出文件也可直接导入：无法识别的条目会跳过并告知数量；导入失败时原数据保持不动。':
      'A full backup packs photos, thumbnails, and the avatar into a zip, so '
          'images come back when imported on another device; exporting data only '
          'keeps just text records and attachment references. Export files from '
          'earlier versions can also be imported: unrecognized entries are '
          'skipped and reported, and existing data is left untouched if the '
          'import fails.',

  // 关于
  '关于': 'About',
  '关于芽芽记': 'About Yaya Journal',
  '芽芽记帮你把喂奶、睡眠、尿裤、成长与健康记录都留在本机。没有账号，也不需要联网，数据只保存在这台设备上。':
      'Yaya Journal keeps feeding, sleep, diaper, growth, and health records on '
          'this device. No account and no network needed; data stays on this '
          'device only.',
  '简介、隐私政策与用户协议': 'Overview, privacy policy & agreement',
  '应用简介': 'About the app',
  '数据和隐私': 'Data & privacy',
  '医疗免责声明': 'Medical disclaimer',
  '条款与支持': 'Terms & support',
  '隐私政策': 'Privacy Policy',
  '用户协议': 'User Agreement',
  '开源许可': 'Open-source licenses',
  '意见反馈': 'Feedback',
  '会打开系统浏览器访问官网反馈页，请勿附上宝宝的真实信息。':
      'Opens the official feedback page in your browser. Please do not include '
          'real information about your baby.',
  '点击复制邮箱': 'Tap to copy the email address',
  '邮箱已复制': 'Email address copied',
  '版本 {version}（{code}）': 'Version {version} ({code})',
  '本地记录 · 不上传 · 不联网': 'Local records · no upload · no network',
  '芽芽记是一款纯本地记录的宝宝日常应用：喂奶、睡眠、尿裤、成长、健康与就诊都可以随手记下，并用图表回看趋势。':
      'Yaya Journal is a fully local baby care journal: log feeding, sleep, '
          'diapers, growth, health, and doctor visits, then review trends in '
          'charts.',
  '所有数据只保存在这台设备上，应用没有账号体系，也没有网络权限，不会上传任何记录。卸载应用会同时删除全部本机数据，换机前请先在「我的 → 备份与导出」导出完整备份。':
      'All data stays on this device. The app has no account system and no '
          'network permission, and never uploads records. Uninstalling deletes '
          'all local data, so export a full backup under "Me → Backup & export" '
          'before switching devices.',
  '记录、统计、趋势与提醒仅供参考，不构成医疗建议、诊断或治疗方案，也不能替代医生判断。宝宝出现发热、呼吸异常、喂养困难等情况时，请及时就医，并遵医嘱用药与护理。':
      'Records, statistics, trends, and reminders are for reference only. They '
          'are not medical advice, diagnosis, or treatment, and cannot replace '
          'a doctor\'s judgment. If your baby has a fever, breathing problems, '
          'or feeding difficulties, seek medical care promptly and follow '
          'medical instructions for medication and care.',
  '无法打开浏览器，反馈链接已复制':
      'Could not open a browser; the feedback link was copied.',
  '条款内容读取失败，请重新安装应用后再试。':
      'Could not read the terms. Please reinstall the app and try again.',
  '口径与说明': 'Definitions & notes',
  '各页说明可在那一条旁边就地关闭；这里保留全文供事后查阅，「先关掉」的可以随时恢复。':
      'Hints on each page can be dismissed inline; the full text is kept here '
          'for later reference, and dismissed hints can be restored anytime.',
  '恢复显示': 'Show again',
  '今日数字由全部记录实时汇总，不设任何隐藏基数；长按概览可分享当天。':
      "Today's numbers are aggregated live from all records with no hidden base; "
          'long-press the overview to share the day.',
  '育儿日每天 {time} 换日；跨夜记录按结束时刻归属。':
      'A parenting day starts at {time}; overnight records belong to the day '
          'they end.',
  '小结只算当前宝宝的记录，没记的类别不显示。':
      "The summary only counts the current baby's records; categories without "
          'records are hidden.',
  '亲喂、睡眠、日晒、抚触的时长以起止时间为唯一依据，自动计算。':
      'Durations for nursing, sleep, sun exposure, and massage are calculated '
          'automatically from start and end times only.',
  '趋势里只有当天有记录才计入；没有记录的日期按 0 计。':
      'Trends count only days with records; days without records count as 0.',
  '对比基线为 0 时用「—」代替百分比；近 7 天均值取今天之前 7 天。':
      'When the baseline is 0, a dash replaces the percentage; the 7-day average '
          'uses the 7 days before today.',
  '睡眠条带按实际发生时段绘制，和今日按醒来日累计会差一天。':
      'Sleep strips are drawn by when sleep actually happened, which can differ '
          'by a day from the today totals counted by wake-up date.',
  '生长百分位按 WHO P3–P97 近似值估算，只作趋势参考。':
      'Growth percentiles are estimated from WHO P3–P97 approximations and are '
          'for trend reference only.',
  '里程碑月龄区间只是大致时间，早晚都正常。':
      'Milestone age ranges are approximate; earlier or later is normal.',
  '出牙时间个体差异大，一岁半还没出牙再咨询医生。':
      'Teething timing varies widely; consult a doctor if no teeth appear by 18 '
          'months.',
  '疫苗提醒只按出生日期推算，不替代接种门诊安排。':
      'Vaccine reminders are calculated from birth date only and do not replace '
          'clinic schedules.',
  '瓶喂只算奶液毫升；亲喂按分钟另算；日晒只有户外计入；睡眠跨夜记在醒来那天。':
      'Bottle feeding counts milk milliliters only; nursing is counted in '
          'minutes; only outdoor sun exposure counts; overnight sleep is '
          'recorded on the wake-up day.',
  '主题切换只改显示，数据与统计结果不受影响。':
      'Switching themes only changes the display, not data or statistics.',

  // 通知
  '夜间静默 {range}': 'Quiet hours {range}',
  '喂养间隔提醒': 'Feeding interval reminder',
  '只按亲喂与瓶喂计算两顿奶间隔 150 分钟，辅食记录不算；超过时间 20 分钟后不再补推。':
      'Only nursing and bottle feeding count toward the 150-minute gap between '
          'feeds; solids are excluded; reminders stop 20 minutes after that gap.',
  '疫苗提醒': 'Vaccine reminder',
  '提前 {n} 天，早上 8 点后提醒一次。':
      'Reminds once after 8 AM, {n} days early.',
  '用药提醒': 'Medicine reminder',
  '每天 20:00 后，若常规补剂还没记，提醒一次。':
      'Reminds once after 20:00 if the daily supplement has not been logged.',
  '夜间静默': 'Quiet hours',
  '{range} 不推送喂养、疫苗、用药提醒；计时通知不受影响。':
      'No feeding, vaccine, or medicine reminders during {range}; timer '
          'notifications still work.',
  '当前环境没有系统通知能力；在手机上由下方按钮主动申请权限，不会自动弹窗，也不会跳转系统设置。':
      'System notifications are unavailable in this environment; on a phone, '
          'request permission with the button below. Nothing pops up '
          'automatically, and system settings are not opened.',
  '系统通知 已允许': 'System notifications: allowed',
  '系统通知 未允许：提醒不会弹出，记录照常可用。':
      'System notifications: not allowed — reminders will not appear, but '
          'recording works as usual.',
  '当前环境不支持系统通知。':
      'System notifications are not supported in this environment.',
  '系统通知 尚未检查。': 'System notifications: not checked yet.',
  '允许系统通知': 'Allow system notifications',
  '系统通知已允许': 'System notifications allowed',
  '未获得通知权限，可稍后再试':
      'Notification permission not granted; try again later',

  // 导出 / 导入
  '正在打包照片与记录…': 'Packing photos and records…',
  '芽芽记完整备份': '芽芽记 full backup',
  '备份已生成（{size} MB，{files} 个文件）；有 {missing} 张照片已不在本机，未能打进包':
      'Backup created ({size} MB, {files} files); {missing} photos are no longer '
          'on this device and were skipped',
  '备份已生成（{size} MB，{files} 个文件）':
      'Backup created ({size} MB, {files} files)',
  '导出失败：{error}': 'Export failed: {error}',
  '芽芽记 JSON 备份': '芽芽记 JSON backup',
  'JSON 备份已生成（不含照片）': 'JSON backup created (without photos)',
  '芽芽记 CSV 表格': '芽芽记 CSV table',
  'CSV 表格已生成': 'CSV table created',
  '选择备份文件': 'Choose backup file',
  '无法打开文件选择器：{error}': 'Cannot open file picker: {error}',
  '读取文件失败，请换一个位置再试':
      'Could not read the file; try another location',
  '导入 {name}？': 'Import {name}?',
  '导入会用文件里的数据替换本机全部记录、宝宝档案与设置。zip 完整备份会同时还原照片；也支持早期版本导出的文件。如果文件无法识别，导入会整体取消，原数据不会丢失。':
      'Importing replaces all records, baby profiles, and settings on this '
          'device with the data in the file. A full zip backup also restores '
          'photos; files exported by earlier versions are supported. If the '
          'file is unrecognized, the import is cancelled entirely and existing '
          'data is kept.',
  '取消': 'Cancel',
  '导入': 'Import',
  '正在校验并还原备份…': 'Validating and restoring backup…',
  '导入失败，原数据已保留：{error}':
      'Import failed; existing data was kept: {error}',

  // 换日时间
  '选择每天换日时间': 'Choose daily day-start time',
  '确定': 'OK',
  '改为 {time} 换日？': 'Change day start to {time}?',
  '已有记录会按新起点重新归日，统计、历史日详情、分享与导出会一起更新。记录本身与时间戳不会改变。':
      'Existing records are re-dated to the new start, and statistics, history '
          'details, sharing, and exports update together. The records and their '
          'timestamps do not change.',
  '已改为 {time} 换日，重算 {n} 条记录':
      'Day start changed to {time}; {n} records re-dated',
  '已改为 {time} 换日': 'Day start changed to {time}',
  '修改失败：{error}': 'Change failed: {error}',

  // 导入报告
  '导入完成': 'Import complete',
  '来源：早期版本备份（数据版本 v{version}）':
      'Source: backup from an earlier version (data version v{version})',
  '来源：芽芽记备份': 'Source: Yaya Journal backup',
  '已把 {n} 个照片 / 头像文件还原到本机':
      'Restored {n} photo / avatar files to this device',
  '今日概览与每日小结已按导入数据重新计算。':
      "Today's overview and daily summary have been recalculated from the "
          'imported data.',
  '知道了': 'Got it',

  // 健康提醒数值
  '疫苗提前几天提醒': 'Remind how many days before vaccination',
  '提前 {n} 天': '{n} days early',
  '逾期几天后建议咨询': 'Suggest consulting after how many days overdue',
  '{n} 天': '{n} days',
  '健康页的提醒与疫苗计划都直接读这两个数字，改完立即生效。':
      'Health page reminders and the vaccine plan use these two values directly; '
          'changes take effect immediately.',

  // 自定义类别
  '还没有自定义类别。可以建「拍嗝」「黄疸观察」这类自带类别里没有的记录。':
      'No custom categories yet. You can create records not covered by built-in '
          'categories, such as burping or jaundice checks.',
  '默认': 'Default',
  '首页': 'Home',
  '次数': 'Count',
  '容量': 'Volume',
  '时长': 'Duration',
  '数值': 'Number',
  '已保存类别': 'Category saved',
  '删除类别': 'Delete category',
  '最多 {n} 个自定义类别': 'Up to {n} custom categories',
  '已创建自定义类别': 'Custom category created',
  '新建类别': 'New category',
  '最多 {n} 个，重名会被拦下；删除类别不会删掉已经记过的条目。':
      'Up to {n}; duplicate names are rejected. Deleting a category does not '
          'delete entries already logged.',
  '删除这个类别？': 'Delete this category?',
  '「{name}」会从记录入口里消失，已经记过的条目不删，仍能在时间线里查看和编辑。':
      '“{name}” will disappear from record entry points; existing entries are '
          'kept and can still be viewed and edited in the timeline.',
  '删除': 'Delete',
  '已删除类别：{name}': 'Category deleted: {name}',

  // 头像与相册
  '还没有计入相册的照片': 'No photos in the album yet',
  '这张图片读不出来，请换一张': 'Cannot read this image; try another one',
  '头像已更新': 'Avatar updated',
  '已移除照片': 'Photo removed',
  '头像处理失败，请换一张图片再试':
      'Failed to process the avatar; try another image',
  '编辑头像': 'Edit avatar',
  '双指缩放、拖动调整位置，可左右转 90°':
      'Pinch to zoom, drag to reposition, and rotate 90° left or right',
  '重置': 'Reset',
  '头像最终以圆形显示，取景框内的内容都会保留；保存前不会改动原照片。':
      'The avatar is displayed as a circle and everything inside the frame is '
          'kept; the original photo is not changed until you save.',
  '缩放': 'Zoom',
  '向左转': 'Rotate left',
  '向右转': 'Rotate right',
  '保存中…': 'Saving…',
  '保存头像': 'Save avatar',
  '头像预览，双指缩放，单指拖动调整位置':
      'Avatar preview; pinch to zoom and drag to reposition',

  // 宝宝 / 成员编辑
  '编辑宝宝档案': 'Edit baby profile',
  '名字': 'Name',
  '如：芽芽': 'e.g. Yaya',
  '选择出生日期': 'Choose birth date',
  '选择日期': 'Select date',
  '请填写宝宝名字': 'Please enter a baby name',
  '保存': 'Save',
  '已新建宝宝档案': 'Baby profile created',
  '已保存宝宝档案': 'Baby profile saved',
  '删除宝宝档案？': 'Delete baby profile?',
  '「{name}」的记录、里程碑与上次用量会一并删除，无法恢复。':
      '“{name}” records, milestones, and last-used amounts will be deleted and '
          'cannot be restored.',
  '已删除：{name}': 'Deleted: {name}',
  '如：奶奶': 'e.g. Grandma',
  '称呼 / 分工': 'Role / duty',
  '如：主带、夜班': 'e.g. Primary caregiver, night shift',
  '添加': 'Add',
  '已添加家庭成员': 'Family member added',
  '删除家庭成员？': 'Remove family member?',
  '删除「{name}」不影响历史记录，只从记录人列表移除。':
      'Removing “{name}” does not affect past records; it only removes them '
          'from the recorder list.',

  // 主题
  '跟随系统：{desc}。': 'Follow system: {desc}.',
  '系统深色 → 夜览': 'Dark system → Night',
  '系统浅色 → 暖砂': 'Light system → Warm Sand',
  '当前：{name}。四套主题共用同一组组件令牌。':
      'Current: {name}. All four themes share the same component tokens.',
  '暖砂': 'Warm Sand',
  '青岚': 'Mist',
  '夜览': 'Night',
  '松影': 'Pine',
  '系统': 'System',

  // 状态层提示
  '未填生日': 'No birth date',
  '请填写名称': 'Please enter a name',
  '已经有同名的类别了': 'A category with this name already exists',
  '这个名称和自带类别重名了，换一个吧':
      'This name clashes with a built-in category; choose another',
  '请填写单位，比如 次、ml、分': 'Please enter a unit, e.g. times, ml, min',
  '这个类别已经不在了': 'This category no longer exists',
  '请填写选项内容': 'Please enter an option',
  '选项最多 12 个字': 'Options can be at most 12 characters',
  '每组属性最多 20 个自定义选项': 'Up to 20 custom options per attribute group',
  '这个类别里已经有「{value}」了': 'This category already has “{value}”',
  '内置选项不能改名': 'Built-in options cannot be renamed',
  '这个选项已经不在了': 'This option no longer exists',
  '内置选项不能删除': 'Built-in options cannot be deleted',
  '请填写名字': 'Please enter a name',
  '名字最多 12 个字': 'Names can be at most 12 characters',
  '已经有「{name}」了': '“{name}” already exists',
  '至少保留一位家庭成员': 'Keep at least one family member',
  '至少保留一个宝宝档案': 'Keep at least one baby profile',
  '头像保存失败，请换一张图片再试':
      'Failed to save avatar; try another image',

  // ---- 记录检索 ----
  '记录检索': 'Search records',
  '跨年搜索 · 按类别筛选': 'All-time search · filter by category',
  '打开记录检索': 'Open record search',
  '按关键词、类别、日期范围查找全部历史记录，结果可直接点开编辑。':
      'Find any past record by keyword, category, or date range. '
          'Tap a result to edit it.',
  '搜索': 'Search',
  '搜索备注、药品、疫苗或属性':
      'Search notes, medicine, vaccines, or attributes',
  '全部时间': 'All time',
  '今年': 'This year',
  '仅含有附件的记录': 'Only records with attachments',
  '全部记录人': 'Everyone',
  '最多显示 300 条，请加关键词缩小范围。':
      'Showing at most 300 results; add a keyword to narrow down.',
  '没有找到相关记录': 'No matching records',
  '换个关键词，或放宽类别与日期范围。':
      'Try another keyword, or widen the category and date range.',
  '共 {n} 条': '{n} in total',

  // ---- 自定义提醒 ----
  '自定义提醒': 'Custom reminders',
  '新增': 'Add',
  '按自己的节奏配置间隔或每天固定时刻，最多 12 条。':
      'Set your own intervals or a daily time, up to 12 reminders.',
  '每 {n} 分钟': 'Every {n} min',
  '每天 {time}': 'Daily at {time}',
  '每周 {days}': 'Weekly on {days}',
  '每天': 'Every day',
  '已关闭 · {summary}': 'Off · {summary}',
  '新增提醒': 'New reminder',
  '编辑提醒': 'Edit reminder',
  '类别': 'Category',
  '类型': 'Type',
  '全部类型': 'All types',
  '触发方式': 'Trigger',
  '距上次记录': 'Since last record',
  '每天固定时刻': 'Daily at a fixed time',
  '间隔（分钟）': 'Interval (minutes)',
  '提醒时刻': 'Reminder time',
  '重复': 'Repeat',
  '不选表示每天；提醒只在 App 运行时检查。':
      'Leave empty for every day. Reminders are checked only while the app '
          'is running.',
  '间隔请填 15–720 分钟': 'Enter an interval of 15–720 minutes',
  '删除提醒': 'Delete reminder',
  '确定删除「{name}」这条提醒吗？': 'Delete the reminder "{name}"?',
  '{name}提醒': '{name} reminder',
  '距离上次{name}已 {n} 分钟。': '{n} minutes since the last {name}.',
  '今天的{name}还没记录，方便时补一条吧。':
      'No {name} recorded today yet. Add one when convenient.',
  '周一': 'Mon',
  '周二': 'Tue',
  '周三': 'Wed',
  '周四': 'Thu',
  '周五': 'Fri',
  '周六': 'Sat',
  '周日': 'Sun',

  // ---- 预产期 / 早产矫正 ----
  '未填预产期（早产儿可填）': 'No due date (optional for preemies)',
  '预产期 {date}': 'Due date {date}',
  '选择预产期': 'Select the due date',

  // ---- 隐私同意与条款 ----
  '本地育儿记录 · 不需要账号': 'Local baby journal · no account needed',
  '开始前请阅读': 'Before you start',
  '芽芽记的所有记录只保存在这台设备上，不会上传或共享。在开始使用前，请阅读并同意《隐私政策》与《用户协议》。':
      'Everything recorded in Yaya Journal stays on this device and is never '
          'uploaded or shared. Please read and accept the Privacy Policy and '
          'User Agreement before you start.',
  '我已阅读并同意《隐私政策》和《用户协议》':
      'I have read and agree to the Privacy Policy and User Agreement',
  '同意并开始使用': 'Agree and start',
  '不同意': 'Disagree',
  '未同意前，应用不会创建本地数据库、不会读取相册或相机，也不会申请任何权限。':
      'Until you agree, the app does not create a local database, does not '
          'access the camera or photo library, and does not request any '
          'permission.',
  '需要同意后才能使用': 'Agreement required',
  '芽芽记需要在你同意《隐私政策》和《用户协议》后才能记录数据。你可以先只读查看条款，或退出应用。':
      'Yaya Journal can only record data after you accept the Privacy Policy '
          'and User Agreement. You can read the terms first or exit the app.',
  '查看隐私政策': 'Read the Privacy Policy',
  '退出应用': 'Exit the app',
  '本地数据库打开失败': 'Could not open the local database',
  '重试': 'Retry',
};
