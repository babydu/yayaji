/// 内置类别、类型、属性选项、疫苗名、单位等名称的英文表。
///
/// 键是简体中文规范名（也是旧记录里保存的快照原文），值是英文。
const Map<String, String> kEnNames = <String, String>{
  // ---- 类别 ----
  '喂奶': 'Feeding',
  '换尿裤': 'Diaper',
  '喝水': 'Water',
  '晒太阳': 'Sunlight',
  '睡眠': 'Sleep',
  '疫苗': 'Vaccines',
  '体温': 'Temperature',
  '测量': 'Measurements',
  '用药': 'Medicine',
  '洗护': 'Care',
  '出牙': 'Teething',
  '随手记': 'Notes',
  '记录': 'Record',
  '自定义记录': 'Custom record',
  '记录喂奶': 'Record feeding',
  '记录换尿裤': 'Record diaper',
  '记录喝水': 'Record water',
  '记录晒太阳': 'Record sunlight',
  '记录睡眠': 'Record sleep',
  '记录疫苗': 'Record vaccine',
  '记录体温': 'Record temperature',
  '记录测量': 'Record measurements',
  '记录用药': 'Record medicine',
  '记录洗护': 'Record care',
  '记录出牙': 'Record teething',
  '吸奶': 'Pumping',
  '记录吸奶': 'Record pumping',
  '吸奶左': 'Pump left',
  '吸奶右': 'Pump right',
  '吸奶双侧': 'Pump both sides',

  // ---- 喂奶类型 / 模式 ----
  '母乳左': 'Left breast',
  '母乳右': 'Right breast',
  '母乳双侧': 'Both breasts',
  '配方奶': 'Formula',
  '母乳瓶喂': 'Pumped milk',
  '辅食': 'Solids',
  '亲喂': 'Breastfeed',
  '瓶喂': 'Bottle',
  '分': 'min',
  '次': 'times',
  '袋': 'sachet',

  // ---- 尿裤 ----
  '尿尿': 'Pee',
  '拉屎': 'Poop',
  '混合': 'Mixed',
  '干爽': 'Dry',

  // ---- 喝水 ----
  '白开水': 'Water',
  '水杯': 'Cup',
  '吸管杯': 'Straw cup',

  // ---- 晒太阳 ----
  '户外': 'Outdoors',
  '阳台': 'Balcony',
  '窗边': 'By the window',

  // ---- 睡眠 ----
  '自然入睡': 'Self-settled',
  '奶睡': 'Fed to sleep',
  '抱睡': 'Held to sleep',
  '夜醒': 'Night waking',
  '醒着': 'Awake',

  // ---- 疫苗 ----
  '已接种': 'Vaccinated',
  '已预约': 'Booked',
  '已推迟': 'Delayed',
  '待接种': 'Due',

  // ---- 体温 ----
  '腋温': 'Axillary',
  '耳温': 'Ear',
  '额温': 'Forehead',
  '肛温': 'Rectal',

  // ---- 测量 ----
  '身高体重头围': 'Height / weight / head',
  '身长': 'Length',
  '体重': 'Weight',
  '头围': 'Head circumference',

  // ---- 用药 ----
  '维生素D': 'Vitamin D',
  '益生菌': 'Probiotics',
  '退热药': 'Fever reducer',
  '皮肤用药': 'Topical medicine',
  '常规补剂': 'Daily supplement',
  '固定每天补充（如维生素 D），不按需使用':
      'Given every day (e.g. vitamin D), not as needed',
  '药品名称': 'Medicine name',
  '选填': 'Optional',
  '如：布洛芬混悬液': 'e.g. Ibuprofen suspension',

  // ---- 洗护 ----
  '洗澡': 'Bath',
  '抚触': 'Massage',
  '脐部护理': 'Cord care',
  '剪指甲': 'Nail trim',

  // ---- 出牙 ----
  '乳牙': 'Baby tooth',

  // ---- 属性组名 ----
  '辅食种类': 'Food types',
  '奶粉品牌': 'Formula brand',
  '段位': 'Stage',
  '拍嗝': 'Burping',
  '大便性状': 'Stool texture',
  '尿液颜色': 'Urine color',
  '尿量': 'Urine amount',
  '便量': 'Stool amount',
  '容器': 'Container',
  '天气': 'Weather',
  '防晒方式': 'Sun protection',
  '醒来状态': 'Waking state',
  '接种后反应': 'Reactions',
  '推迟原因': 'Delay reason',
  '接种部位': 'Injection site',
  '精神状态': 'Mood',
  '伴随症状': 'Symptoms',
  '给药方式': 'Route',
  '脐部状态': 'Cord condition',
  '皮肤状态': 'Skin condition',
  '牙位': 'Tooth position',
  '出牙表现': 'Teething signs',

  // ---- 辅食 ----
  '米粉': 'Rice cereal',
  '米糊': 'Rice paste',
  '粥': 'Porridge',
  '面条': 'Noodles',
  '南瓜泥': 'Pumpkin puree',
  '胡萝卜泥': 'Carrot puree',
  '西兰花泥': 'Broccoli puree',
  '土豆泥': 'Mashed potato',
  '蛋黄': 'Egg yolk',
  '肉泥': 'Meat puree',
  '鱼泥': 'Fish puree',
  '肝泥': 'Liver puree',
  '豆腐': 'Tofu',
  '果泥': 'Fruit puree',
  '酸奶': 'Yogurt',
  '手指食物': 'Finger food',
  '南瓜': 'Pumpkin',
  '胡萝卜': 'Carrot',
  '红薯': 'Sweet potato',
  '山药': 'Yam',
  '鸡蛋': 'Egg',
  '鸡肉': 'Chicken',
  '猪肉': 'Pork',
  '牛肉': 'Beef',
  '苹果': 'Apple',
  '香蕉': 'Banana',
  '牛油果': 'Avocado',

  // ---- 奶粉品牌 ----
  '爱他美': 'Aptamil',
  '诺优能': 'Nutrilon',
  '惠氏': 'Wyeth',
  '启赋': 'Illuma',
  '美赞臣': 'Mead Johnson',
  '蓝臻': 'Enfamil',
  '雅培': 'Similac',
  '美素佳儿': 'Friso',
  '合生元': 'Biostime',
  '飞鹤': 'Feihe',
  '星飞帆': 'Astrobaby',
  '君乐宝': 'Junlebao',
  '伊利': 'Yili',
  '金领冠': 'Jinlingguan',
  '贝因美': 'Beingmate',
  '佳贝艾特': 'Kabrita',
  '雀巢': 'Nestlé',
  '明治': 'Meiji',
  '喜宝': 'HiPP',
  '1 段': 'Stage 1',
  '2 段': 'Stage 2',
  '3 段': 'Stage 3',

  // ---- 拍嗝 ----
  '已拍嗝': 'Burped',
  '没拍出': 'No burp',
  '未拍嗝': 'Not burped',

  // ---- 大便性状 ----
  '糊状': 'Paste',
  '软条': 'Soft log',
  '成形': 'Formed',
  '偏稀': 'Loose',
  '水样': 'Watery',
  '偏干': 'Hard',
  '颗粒状': 'Granular',
  '泡沫状': 'Foamy',
  '有奶瓣': 'Curds',
  '有血丝': 'Blood streaks',
  '有黏液': 'Mucus',

  // ---- 尿液颜色 ----
  '清亮': 'Clear',
  '淡黄': 'Pale yellow',
  '深黄': 'Dark yellow',
  '橙黄': 'Orange',
  '茶色': 'Tea-colored',

  // ---- 量 ----
  '偏少': 'Low',
  '正常': 'Normal',
  '偏多': 'High',
  '一点点': 'A little',
  '适中': 'Moderate',
  '较多': 'A lot',

  // ---- 容器 ----
  '奶瓶': 'Bottle',
  '鸭嘴杯': 'Spout cup',
  '敞口杯': 'Open cup',
  '勺喂': 'Spoon-fed',

  // ---- 天气 ----
  '晴': 'Sunny',
  '多云': 'Cloudy',
  '阴': 'Overcast',
  '雨后': 'After rain',

  // ---- 防晒 ----
  '未防晒': 'No protection',
  '涂防晒': 'Sunscreen',
  '遮阳帽': 'Sun hat',
  '遮阳棚': 'Canopy',
  '树荫下': 'In the shade',

  // ---- 醒来状态 ----
  '自主接觉': 'Self-soothed',
  '需哄睡': 'Needs soothing',
  '需抱哄': 'Needs holding',
  '需喂奶': 'Needs feeding',
  '需安抚奶嘴': 'Needs pacifier',
  '哭醒': 'Woke crying',
  '惊醒': 'Startled awake',
  '被吵醒': 'Woken by noise',

  // ---- 接种反应 ----
  '低热': 'Mild fever',
  '红肿': 'Redness / swelling',
  '硬结': 'Induration',
  '哭闹': 'Fussiness',
  '食欲差': 'Poor appetite',
  '嗜睡': 'Drowsiness',
  '皮疹': 'Rash',
  '无反应': 'No reaction',

  // ---- 推迟原因 ----
  '生病中': 'Sick',
  '缺苗缺种': 'Out of stock',
  '外出未归': 'Away',
  '时间冲突': 'Schedule conflict',
  '其他': 'Other',

  // ---- 接种部位 ----
  '左上臂': 'Left upper arm',
  '右上臂': 'Right upper arm',
  '左大腿': 'Left thigh',
  '右大腿': 'Right thigh',
  '口服': 'Oral',

  // ---- 精神状态 ----
  '精神好': 'Good spirits',
  '稍蔫': 'A bit listless',
  '烦躁': 'Irritable',

  // ---- 伴随症状 ----
  '咳嗽': 'Cough',
  '流涕': 'Runny nose',
  '鼻塞': 'Stuffy nose',
  '呕吐': 'Vomiting',
  '腹泻': 'Diarrhea',
  '无': 'None',

  // ---- 给药方式 ----
  '外用': 'Topical',
  '滴剂': 'Drops',
  '鼻喷': 'Nasal spray',
  '雾化': 'Nebulizer',
  '栓剂': 'Suppository',

  // ---- 脐部 ----
  '干燥': 'Dry',
  '结痂': 'Scabbed',
  '渗液': 'Oozing',
  '有异味': 'Odor',

  // ---- 皮肤 ----
  '红臀': 'Diaper rash',
  '湿疹': 'Eczema',
  '痱子': 'Heat rash',

  // ---- 牙位 ----
  '上颌左中切牙': 'Upper left central incisor',
  '上颌左侧切牙': 'Upper left lateral incisor',
  '上颌左尖牙': 'Upper left canine',
  '上颌左第一乳磨牙': 'Upper left first molar',
  '上颌左第二乳磨牙': 'Upper left second molar',
  '上颌右中切牙': 'Upper right central incisor',
  '上颌右侧切牙': 'Upper right lateral incisor',
  '上颌右尖牙': 'Upper right canine',
  '上颌右第一乳磨牙': 'Upper right first molar',
  '上颌右第二乳磨牙': 'Upper right second molar',
  '下颌左中切牙': 'Lower left central incisor',
  '下颌左侧切牙': 'Lower left lateral incisor',
  '下颌左尖牙': 'Lower left canine',
  '下颌左第一乳磨牙': 'Lower left first molar',
  '下颌左第二乳磨牙': 'Lower left second molar',
  '下颌右中切牙': 'Lower right central incisor',
  '下颌右侧切牙': 'Lower right lateral incisor',
  '下颌右尖牙': 'Lower right canine',
  '下颌右第一乳磨牙': 'Lower right first molar',
  '下颌右第二乳磨牙': 'Lower right second molar',
  '中切牙': 'Central incisor',
  '侧切牙': 'Lateral incisor',
  '尖牙': 'Canine',
  '第一乳磨牙': 'First molar',
  '第二乳磨牙': 'Second molar',

  // ---- 出牙表现 ----
  '流口水': 'Drooling',
  '爱咬东西': 'Chewing',
  '睡眠变差': 'Poor sleep',
  '牙龈红肿': 'Swollen gums',

  // ---- 疫苗名 ----
  '卡介苗': 'BCG',
  '乙肝疫苗': 'Hepatitis B',
  '脊灰灭活': 'IPV',
  '百白破': 'DTaP',
  '脊灰减毒': 'OPV',
  'A群流脑': 'MenA',
  '乙脑减毒': 'Japanese encephalitis',
  '麻腮风': 'MMR',
  '甲肝减毒': 'Hepatitis A',
  '水痘疫苗': 'Varicella',
  '13价肺炎': 'PCV13',
  '轮状病毒': 'Rotavirus',
  '流感疫苗': 'Influenza',
  '手足口疫苗': 'Hand-foot-mouth',

  // ---- 侧别 / 记录人 / 性别 ----
  '左': 'Left',
  '右': 'Right',
  '双侧': 'Both',
  '妈妈': 'Mom',
  '爸爸': 'Dad',
  '女宝': 'Girl',
  '男宝': 'Boy',

  // ---- 数值文案 ----
  '1 次': '1 time',
  '{n} 次': '{n} times',
  '1 项': '1 item',
  '{n} 项': '{n} items',
  '第 {n} 剂': 'Dose {n}',
  '第 {n} 天': 'Day {n}',
  '{from}–{to} 月龄': '{from}–{to} months',
  '{n} 月龄': '{n} months',
  '身长 {v} cm': 'Length {v} cm',
  '体重 {v} kg': 'Weight {v} kg',
  '头围 {v} cm': 'Head {v} cm',

  // ---- 就诊 ----
  '就诊': 'Visit',
  '记录就诊': 'Record visit',
  '复诊': 'Follow-up',
  '复诊预约': 'Follow-up booking',
  '科室': 'Department',
  '儿科': 'Pediatrics',
  '儿保科': 'Well-child care',
  '急诊': 'Emergency',
  '皮肤科': 'Dermatology',
  '眼科': 'Ophthalmology',
  '口腔科': 'Dentistry',
};
