import 'package:flutter_test/flutter_test.dart';
import 'package:yayangji/core/share/day_share_options.dart';
import 'package:yayangji/core/share/day_share_text.dart';
import 'package:yayangji/data/models/entry.dart';

const _day = '2026-03-18';

Entry _entry({
  required String id,
  required String category,
  String type = '',
  String typeKind = '',
  String customCategoryId = '',
  double amount = 0,
  String unit = '',
  DateTime? at,
  int? durationMin,
  Map<String, String> attrs = const {},
}) {
  final time = at ?? DateTime(2026, 3, 18, 8);
  final ms = time.millisecondsSinceEpoch;
  return Entry(
    id: id,
    babyId: 'baby',
    category: category,
    customCategoryId: customCategoryId,
    type: type,
    typeKind: typeKind,
    amount: amount,
    unit: unit,
    ts: ms,
    dayKey: _day,
    durationMin: durationMin,
    createdAt: ms,
    updatedAt: ms,
    attrs: attrs,
  );
}

String _fullDayText({bool imperial = false}) => buildDayShareText(
      dayKey: _day,
      babyName: '小满',
      isToday: true,
      imperial: imperial,
      entries: [
        _entry(
          id: 'e_milk_1',
          category: 'milk',
          type: '瓶喂',
          typeKind: 'bottle',
          amount: 120,
          unit: 'ml',
          at: DateTime(2026, 3, 18, 8, 10),
        ),
        _entry(
          id: 'e_milk_2',
          category: 'milk',
          type: '瓶喂',
          typeKind: 'bottle',
          amount: 100,
          unit: 'ml',
          at: DateTime(2026, 3, 18, 12),
        ),
        _entry(
          id: 'e_milk_3',
          category: 'milk',
          type: '母乳右',
          typeKind: 'breast',
          amount: 38,
          unit: '分',
          at: DateTime(2026, 3, 18, 15),
        ),
        _entry(
          id: 'e_sleep_1',
          category: 'sleep',
          type: '入睡',
          typeKind: 'asleep',
          amount: 535,
          unit: '分',
          durationMin: 535,
          at: DateTime(2026, 3, 18, 20, 10),
        ),
        _entry(
          id: 'e_diaper_1',
          category: 'diaper',
          type: '尿尿',
          typeKind: 'pee',
          at: DateTime(2026, 3, 18, 9, 20),
          attrs: const {'尿尿': '尿尿', '适中': '适中'},
        ),
        _entry(
          id: 'e_water_1',
          category: 'water',
          amount: 30,
          unit: 'ml',
          at: DateTime(2026, 3, 18, 10),
        ),
      ],
    );

void main() {
  test('完整一天：概览、小结、记录与页脚齐全，且不含内部字段', () {
    final text = _fullDayText();

    expect(text.split('\n').first, '芽芽记 · 3 月 18 日 · 小满');
    expect(text, contains('今日概览'));
    expect(
      text,
      contains('瓶喂 220 ml｜喂奶 3 次｜睡眠 8 小时 55 分｜尿裤 1 次｜饮水 30 ml'),
    );
    expect(text, contains('今日小结'));
    expect(text, contains('喂奶：3 次 · 瓶喂 220 ml · 亲喂 38 分'));
    expect(text, contains('睡眠：共 8 小时 55 分 · 1 次'));

    // 明细按时间正序，只保留可读文案。
    final detail = text.substring(text.indexOf('今日记录'));
    expect(detail.indexOf('08:10 喂奶 · 瓶喂 120 ml'), greaterThan(0));
    expect(detail.indexOf('09:20 换尿裤 · 尿尿 · 适中'), greaterThan(0));
    expect(
      detail.indexOf('08:10'),
      lessThan(detail.indexOf('09:20')),
    );
    expect(text, contains('—— 由芽芽记生成，数据只保存在本机'));
    expect(text, isNot(contains('e_milk_1')));
    expect(text, isNot(contains('baby')));
  });

  test('空日：仍给概览，但不编造小结', () {
    final text = buildDayShareText(
      dayKey: _day,
      babyName: '小满',
      isToday: true,
      entries: const [],
    );

    expect(text, contains('瓶喂 0 ml｜喂奶 0 次｜睡眠 0 分｜尿裤 0 次｜饮水 0 ml'));
    expect(text, isNot(contains('今日小结')));
    expect(text, contains('今天还没有记录。'));
    expect(text, contains('—— 由芽芽记生成，数据只保存在本机'));
  });

  test('历史日：文案改为「当日」，空态用「这一天」', () {
    final text = buildDayShareText(
      dayKey: '2026-02-01',
      babyName: '小满',
      entries: const [],
    );

    expect(text.split('\n').first, '芽芽记 · 2 月 1 日 · 小满');
    expect(text, contains('当日概览'));
    expect(text, contains('当日记录'));
    expect(text, contains('这一天还没有记录。'));
    expect(text, isNot(contains('今日')));
  });

  test('自定义类别用自定义名称，不暴露内部 id', () {
    final text = buildDayShareText(
      dayKey: _day,
      babyName: '小满',
      isToday: true,
      customLabels: const {'c_1': '洗澡'},
      entries: [
        _entry(
          id: 'e_custom_1',
          category: 'custom',
          customCategoryId: 'c_1',
          amount: 1,
          unit: '次',
          at: DateTime(2026, 3, 18, 18, 30),
        ),
      ],
    );

    expect(text, contains('洗澡：1 次'));
    expect(text, contains('18:30 洗澡 1 次'));
    expect(text, isNot(contains('c_1')));
  });

  test('英制单位：瓶喂与饮水都换算成 fl oz', () {
    final text = _fullDayText(imperial: true);

    expect(text, contains('瓶喂 7.4 fl oz'));
    expect(text, contains('饮水 1 fl oz'));
    expect(text, contains('瓶喂 4.1 fl oz'));
    expect(text, isNot(contains('瓶喂 220 ml')));
  });

  test('自定义容量类别在英制统计里也显示 fl oz', () {
    final text = buildDayShareText(
      dayKey: _day,
      babyName: '小满',
      isToday: true,
      imperial: true,
      customLabels: const {'c_1': '洗澡'},
      entries: [
        _entry(
          id: 'e_custom_1',
          category: 'custom',
          customCategoryId: 'c_1',
          amount: 120,
          unit: 'ml',
          at: DateTime(2026, 3, 18, 18, 30),
        ),
      ],
      options: const DayShareOptions(
        blocks: {ShareBlock.charts},
        categories: {'custom:c_1'},
      ),
    );

    expect(text, contains('今日统计'));
    expect(text, contains('洗澡：4.1 fl oz · 1 次'));
    expect(text, isNot(contains('120 ml')));
  });

  test('明细最多 20 条，超出写明剩余数量', () {
    final text = buildDayShareText(
      dayKey: _day,
      babyName: '小满',
      isToday: true,
      entries: [
        for (var i = 0; i < 25; i++)
          _entry(
            id: 'e_$i',
            category: 'milk',
            type: '瓶喂',
            typeKind: 'bottle',
            amount: 10,
            unit: 'ml',
            at: DateTime(2026, 3, 18, 8).add(Duration(minutes: i)),
          ),
      ],
    );

    final lines = text
        .split('\n')
        .where((l) => RegExp(r'^\d{2}:\d{2} ').hasMatch(l))
        .toList();
    expect(lines, hasLength(20));
    expect(text, contains('另有 5 条，完整明细见分享长图'));
    expect(text, isNot(contains('另有 6 条')));
  });

  test('勾选只保留睡眠与喂养：文字不含其他类别与完整明细', () {
    final text = buildDayShareText(
      dayKey: _day,
      babyName: '小满',
      isToday: true,
      entries: [
        _entry(
          id: 'e_milk_1',
          category: 'milk',
          type: '瓶喂',
          typeKind: 'bottle',
          amount: 120,
          unit: 'ml',
          at: DateTime(2026, 3, 18, 8),
        ),
        _entry(
          id: 'e_sleep_1',
          category: 'sleep',
          type: '入睡',
          typeKind: 'asleep',
          amount: 60,
          unit: '分',
          durationMin: 60,
          at: DateTime(2026, 3, 18, 13),
        ),
        _entry(
          id: 'e_water_1',
          category: 'water',
          amount: 30,
          unit: 'ml',
          at: DateTime(2026, 3, 18, 10),
        ),
      ],
      options: const DayShareOptions(
        blocks: {
          ShareBlock.overview,
          ShareBlock.charts,
          ShareBlock.summary,
        },
        categories: {'milk', 'sleep'},
      ),
    );

    expect(text, contains('今日概览'));
    expect(text, contains('今日小结'));
    expect(text, contains('睡眠：共 1 小时 · 1 次'));
    expect(text, isNot(contains('喝水：')));
    expect(text, isNot(contains('今日记录')));
    expect(text, isNot(contains('10:00 喝水')));
  });

  test('只勾统计图不勾小结：文字改用紧凑分类统计', () {
    final text = buildDayShareText(
      dayKey: _day,
      babyName: '小满',
      isToday: true,
      entries: [
        _entry(
          id: 'e_milk_1',
          category: 'milk',
          type: '瓶喂',
          typeKind: 'bottle',
          amount: 120,
          unit: 'ml',
          at: DateTime(2026, 3, 18, 8),
        ),
        _entry(
          id: 'e_diaper_1',
          category: 'diaper',
          type: '尿尿',
          typeKind: 'pee',
          at: DateTime(2026, 3, 18, 9),
        ),
      ],
      options: const DayShareOptions(
        blocks: {ShareBlock.charts},
        categories: {'milk'},
      ),
    );

    expect(text, contains('今日统计'));
    expect(text, contains('喂奶：120 ml · 喂奶 1 次'));
    expect(text, isNot(contains('今日小结')));
    expect(text, isNot(contains('换尿裤')));
    expect(text, isNot(contains('今日记录')));
  });
}
