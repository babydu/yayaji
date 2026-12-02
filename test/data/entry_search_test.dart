import 'package:flutter_test/flutter_test.dart';
import 'package:yayangji/core/stats/day_stats.dart';
import 'package:yayangji/core/time/day_window.dart';
import 'package:yayangji/data/dao/entry_dao.dart';
import 'package:yayangji/data/models/entry.dart';

import '../helpers/test_env.dart';

void main() {
  late TestEnv env;

  setUp(() async {
    env = await createTestEnv();
  });

  tearDown(() async {
    await env.dispose();
  });

  Future<Entry> add({
    required String category,
    required DateTime at,
    String type = '',
    String typeKind = '',
    double amount = 0,
    String unit = '',
    String note = '',
    String medName = '',
    Map<String, String> attrs = const {},
    String customId = '',
  }) async {
    final baby = env.state.baby!;
    final entry = Entry(
      id: 'test-${at.microsecondsSinceEpoch}-${type.hashCode}',
      babyId: baby.id,
      category: category,
      customCategoryId: customId,
      type: type,
      typeKind: typeKind,
      amount: amount,
      unit: unit,
      ts: at.millisecondsSinceEpoch,
      dayKey: parentingDayKey(at),
      medName: medName,
      note: note,
      operator: '妈妈',
      createdAt: at.millisecondsSinceEpoch,
      updatedAt: at.millisecondsSinceEpoch,
      attrs: attrs,
    );
    await env.state.saveEntry(entry);
    return entry;
  }

  test('关键词命中属性选项与备注，且可按类别与日期收窄', () async {
    final at = DateTime(2026, 3, 10, 9, 20);
    await add(
      category: 'diaper',
      at: at,
      type: '拉屎',
      typeKind: 'poop',
      attrs: const {'有血丝': '有血丝'},
      note: '换尿裤时发现的',
    );
    await add(
      category: 'milk',
      at: at.add(const Duration(hours: 2)),
      type: '辅食',
      typeKind: 'solid',
      amount: 30,
      unit: 'g',
      attrs: const {'南瓜泥': '南瓜泥'},
    );
    await add(
      category: 'med',
      at: at.add(const Duration(days: 1)),
      type: '退热药',
      typeKind: 'medicine',
      amount: 5,
      unit: 'ml',
      medName: '布洛芬混悬液',
    );

    final byAttr = await env.state.searchEntries(
      const EntrySearchFilter(keyword: '有血丝'),
    );
    expect(byAttr.map((e) => e.category), ['diaper']);

    final byMed = await env.state.searchEntries(
      const EntrySearchFilter(keyword: '布洛芬'),
    );
    expect(byMed.map((e) => e.medName), ['布洛芬混悬液']);

    final onlyMilk = await env.state.searchEntries(
      const EntrySearchFilter(keyword: '南瓜泥', categoryKeys: {'milk'}),
    );
    expect(onlyMilk.length, 1);

    final byRange = await env.state.searchEntries(
      EntrySearchFilter(
        keyword: '南瓜泥',
        categoryKeys: const {'milk'},
        fromDayKey: calendarKey(at),
        toDayKey: calendarKey(at),
      ),
    );
    expect(byRange.length, 1);
    expect(byRange.first.type, '辅食');
  });

  test('只有带附件的记录才会命中附件筛选', () async {
    final at = DateTime(2026, 3, 12, 10);
    final withFile = await add(
      category: 'journal',
      at: at,
      type: '随手记',
      typeKind: 'journal',
      note: '第一次去公园',
    );
    await add(
      category: 'journal',
      at: at.add(const Duration(minutes: 5)),
      type: '随手记',
      typeKind: 'journal',
      note: '只写了文字',
    );
    await env.db.db.insert('attachments', {
      'id': 'att-1',
      'entry_id': withFile.id,
      'path': 'attachments/b1/x.jpg',
      'thumb_path': '',
      'mime': 'image/jpeg',
      'created_at': at.millisecondsSinceEpoch,
    });

    final result = await env.state.searchEntries(
      const EntrySearchFilter(
        keyword: '第一次去公园',
        onlyWithAttachment: true,
      ),
    );
    expect(result.length, 1);
    expect(result.first.id, withFile.id);
  });

  test('吸出量单独统计，不并入瓶喂与喂奶次数', () async {
    final at = DateTime(2026, 3, 14, 11);
    await add(
      category: 'pump',
      at: at,
      type: '吸奶双侧',
      typeKind: 'pump',
      amount: 120,
      unit: 'ml',
    );
    await add(
      category: 'pump',
      at: at.add(const Duration(hours: 4)),
      type: '吸奶左',
      typeKind: 'pump',
      amount: 60,
      unit: 'ml',
    );
    await add(
      category: 'milk',
      at: at.add(const Duration(hours: 1)),
      type: '母乳瓶喂',
      typeKind: 'bottle',
      amount: 100,
      unit: 'ml',
    );

    final day = parentingDayKey(at);
    final mine = (await env.state.entriesOn(day))
        .where((e) => e.id.startsWith('test-'))
        .toList();
    final stats = DayStats.of(mine);
    expect(stats.pumpMl, 180);
    expect(stats.pumpCount, 2);
    expect(stats.base.bottleMl, 100);
    expect(stats.base.feedCount, 1);
  });
}
