import 'package:flutter_test/flutter_test.dart';
import 'package:yayangji/core/format/entry_text.dart';
import 'package:yayangji/core/stats/day_summary.dart';
import 'package:yayangji/data/models/custom_category.dart';
import 'package:yayangji/data/models/entry.dart';
import 'package:yayangji/state/app_state.dart';

import 'helpers/test_env.dart';

void main() {
  late TestEnv env;

  setUp(() async {
    env = await createTestEnv();
  });

  tearDown(() async {
    await env.dispose();
  });

  Future<CustomCategory> addCustom({
    String label = '拍嗝',
    String icon = '🍼',
    String color = 'milk',
    String measure = 'count',
    String unit = '次',
    double step = 1,
    double amount = 1,
    List<double> presets = const [1, 2],
    bool home = true,
  }) async {
    final error = await env.state.addCustomCategory(
      label: label,
      icon: icon,
      color: color,
      measure: measure,
      unit: unit,
      step: step,
      amount: amount,
      span: measure == 'duration',
      presets: presets,
      home: home,
    );
    expect(error, isNull);
    return env.state.customCategories.last;
  }

  test('新建类别后快记，记录字段与时间线文案正确', () async {
    final category = await addCustom();
    expect(category.key, 'custom:${category.id}');

    final entry = await env.state.quickAdd(category.toDef());
    expect(entry.category, 'custom');
    expect(entry.customCategoryId, category.id);
    expect(entry.type, '拍嗝');
    expect(entry.unit, '次');
    expect(entry.amount, 1);
    expect(entryTitle(entry), '拍嗝');
    expect(categoryLabel(entry), '拍嗝');
    expect(env.state.entryById(entry.id), isNotNull);
  });

  test('两个自定义类别在每日小结里各占一行，不合并', () async {
    final burp = await addCustom();
    final jaundice = await addCustom(
      label: '黄疸观察',
      icon: '📝',
      color: 'temp',
      measure: 'number',
      unit: 'mg/dL',
      step: 0.1,
      amount: 12.5,
      presets: [12.5],
      home: false,
    );
    await env.state.quickAdd(burp.toDef());
    await env.state.quickAdd(jaundice.toDef());

    final rows = daySummaryRows(
      env.state.todayEntries,
      customLabels: {for (final c in env.state.customCategories) c.id: c.label},
    );
    final labels = rows.map((r) => r.label).toList();
    expect(labels, containsAll(['拍嗝', '黄疸观察']));
    final jaundiceRow = rows.firstWhere((r) => r.label == '黄疸观察');
    expect(jaundiceRow.text, contains('12.5 mg/dL'));
  });

  test('重名、自带类别名与 12 个上限都会被拦下', () async {
    await addCustom();
    expect(
      await env.state.addCustomCategory(
        label: '拍嗝',
        icon: '⭐',
        color: 'care',
        measure: 'count',
        unit: '次',
        step: 1,
        amount: 1,
        span: false,
        presets: const [],
        home: false,
      ),
      '已经有同名的类别了',
    );
    expect(
      await env.state.addCustomCategory(
        label: '喂奶',
        icon: '⭐',
        color: 'care',
        measure: 'count',
        unit: '次',
        step: 1,
        amount: 1,
        span: false,
        presets: const [],
        home: false,
      ),
      '这个名称和自带类别重名了，换一个吧',
    );

    for (var i = 1; i < kMaxCustomCategories; i++) {
      await addCustom(label: '类别$i', home: false);
    }
    expect(env.state.customCategories, hasLength(kMaxCustomCategories));
    expect(
      await env.state.addCustomCategory(
        label: '再来一个',
        icon: '⭐',
        color: 'care',
        measure: 'count',
        unit: '次',
        step: 1,
        amount: 1,
        span: false,
        presets: const [],
        home: false,
      ),
      '最多 $kMaxCustomCategories 个自定义类别',
    );
  });

  test('删除类别保留历史记录，仍能按记录里的名称编辑', () async {
    final category = await addCustom();
    final entry = await env.state.quickAdd(category.toDef());
    await env.state.deleteCustomCategory(category.id);

    expect(env.state.customCategories, isEmpty);
    final kept = env.state.entryById(entry.id);
    expect(kept, isNotNull);
    expect(kept!.type, '拍嗝');

    final def = env.state.categoryDefForEntry(kept);
    expect(def, isNotNull);
    expect(def!.label, '拍嗝');
    expect(def.customId, category.id);
    expect(def.types.single.unit, '次');

    // 编辑数量后保存，历史条目原地更新，不会新增一条。
    final before = env.state.totalEntries;
    final edited = Entry(
      id: kept.id,
      babyId: kept.babyId,
      category: kept.category,
      customCategoryId: kept.customCategoryId,
      type: kept.type,
      typeKind: kept.typeKind,
      amount: 2,
      unit: kept.unit,
      ts: kept.ts,
      dayKey: kept.dayKey,
      note: '拍了两下',
      operator: kept.operator,
      createdAt: kept.createdAt,
      updatedAt: env.state.now.millisecondsSinceEpoch,
    );
    await env.state.saveEntry(edited, isNew: false);

    expect(env.state.totalEntries, before);
    final after = env.state.entryById(kept.id)!;
    expect(after.amount, 2);
    expect(after.note, '拍了两下');
  });

  test('类别写入数据库，重新加载仍在', () async {
    final category = await addCustom();
    final reopened = AppState(env.db, clock: () => kTestNow);
    await reopened.load();
    expect(reopened.customCategories, hasLength(1));
    expect(reopened.customCategories.single.label, '拍嗝');
    expect(reopened.customCategories.single.presets, [1, 2]);
    expect(reopened.customCategories.single.id, category.id);
    reopened.dispose();
  });

  test('时长类别可以带起止时间，次数类别强制不带', () async {
    final cry = await addCustom(
      label: '哭闹',
      measure: 'duration',
      unit: '分',
      step: 5,
      amount: 15,
      presets: [5, 10],
    );
    expect(cry.span, isTrue);
    expect(cry.toDef().span, isTrue);

    final pat = await addCustom(label: '拍嗝2', measure: 'count');
    expect(pat.span, isFalse);
    expect(pat.toDef().span, isFalse);
  });
}
