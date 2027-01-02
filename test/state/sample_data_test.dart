import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../helpers/test_env.dart';

import 'package:yayaji/data/attachment/attachment_store.dart';
import 'package:yayaji/data/categories.dart';
import 'package:yayaji/data/models/custom_category.dart';
import 'package:yayaji/data/db/app_database.dart';
import 'package:yayaji/state/app_state.dart';

void main() {
  late Directory temp;
  late AppDatabase db;
  late AppState state;

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  setUp(() async {
    temp = await Directory.systemTemp.createTemp('yaya_sample_');
    db = await AppDatabase.open(path: inMemoryDatabasePath, enableSeed: false);
    state = AppState(
      db,
      clock: () => kTestNow,
      attachmentStore: AttachmentStore(baseDirectory: () async => temp),
    );
    await state.load();
  });

  tearDown(() async {
    await db.close();
    if (temp.existsSync()) await temp.delete(recursive: true);
  });

  test('空库首次启动需要询问是否加载示例数据', () async {
    expect(state.needsSamplePrompt, isTrue);
    expect(state.hasSampleData, isFalse);
    expect(state.baby, isNull);
  });

  test('加载示例数据覆盖全部类别、多天跨度、附件与头像', () async {
    final count = await state.loadSampleData();

    expect(count, greaterThan(300));
    expect(state.needsSamplePrompt, isFalse);
    expect(state.hasSampleData, isTrue);
    expect(state.sampleEntryCount, count);
    expect(state.baby, isNotNull);
    expect(state.baby!.avatarPath, isNotEmpty);

    final dbRows = await db.db.rawQuery(
      'SELECT COUNT(DISTINCT day_key) AS c FROM entries',
    );
    expect((dbRows.first['c'] as int?) ?? 0, greaterThan(40));

    final cats = await db.db.rawQuery(
      'SELECT DISTINCT category FROM entries ORDER BY category',
    );
    final set = {for (final row in cats) row['category'] as String};
    for (final key in [
      'milk',
      'sleep',
      'diaper',
      'water',
      'sun',
      'vax',
      'temp',
      'measure',
      'med',
      'care',
      'tooth',
      'custom',
    ]) {
      expect(set, contains(key), reason: '示例数据缺少 $key');
    }

    expect(state.customCategories.any((c) => c.label == '拍嗝'), isTrue);
    expect(
      state.milestones.where((m) => m.done).length,
      greaterThanOrEqualTo(6),
    );

    final attachments = await db.db.rawQuery(
      'SELECT COUNT(*) AS c FROM attachments',
    );
    expect((attachments.first['c'] as int?) ?? 0, 2);
  });

  test('清除示例数据后记录、附件、自定义类别与头像一起清掉', () async {
    await state.loadSampleData();
    final removed = await state.clearSampleData();

    expect(removed, greaterThan(300));
    expect(state.hasSampleData, isFalse);
    expect(state.sampleEntryCount, 0);
    expect(state.customCategories.any((c) => c.label == '拍嗝'), isFalse);
    expect(state.baby, isNotNull, reason: '宝宝档案要保留');
    expect(state.baby!.avatarPath, isEmpty);

    final rows = await db.db.rawQuery(
      "SELECT COUNT(*) AS c FROM entries WHERE id LIKE 'sample-%'",
    );
    expect((rows.first['c'] as int?) ?? 0, 0);

    final files = <String>[];
    await for (final entity in temp.list(recursive: true)) {
      if (entity is File && entity.path.endsWith('.jpg')) {
        files.add(entity.path);
      }
    }
    expect(files, isEmpty, reason: '附件与头像文件不应残留');
  });

  test('清除后可以重新加载一份新的示例数据', () async {
    await state.loadSampleData();
    await state.clearSampleData();
    final again = await state.loadSampleData();

    expect(again, greaterThan(300));
    expect(state.hasSampleData, isTrue);
    final rows = await db.db.rawQuery('SELECT COUNT(*) AS c FROM entries');
    expect((rows.first['c'] as int?) ?? 0, again);
  });

  test('从空白开始会建一份可用档案，不写入示例记录', () async {
    await state.startBlankData();

    expect(state.needsSamplePrompt, isFalse);
    expect(state.hasSampleData, isFalse);
    expect(state.baby?.name, '我的宝宝');
    final rows = await db.db.rawQuery('SELECT COUNT(*) AS c FROM entries');
    expect((rows.first['c'] as int?) ?? 0, 0);
    expect(state.familyMembers, isNotEmpty);
  });

  test('未填出生日期时龄期文案是「未填生日」，不显示第 0 天', () async {
    await state.startBlankData();
    expect(state.baby!.birth, isEmpty);
    expect(state.ageLabel, '未填生日');
  });

  test('重新加载示例数据不会覆盖用户自己设置的头像', () async {
    await state.startBlankData();
    final baby = state.baby!;
    expect(
      await state.saveBabyAvatar(baby, Uint8List.fromList([1, 2, 3, 4])),
      isNull,
    );
    final own = state.baby!.avatarPath;
    expect(own, isNotEmpty);
    expect(own, isNot(state.setting('sampleAvatar')));

    await state.loadSampleData();
    expect(state.baby!.avatarPath, own, reason: '用户头像要保留');
    expect(state.hasSampleData, isTrue);

    // 再加载一次仍然不覆盖。
    await state.loadSampleData();
    expect(state.baby!.avatarPath, own);
  });

  test('自有记录与里程碑在导入重载和清除示例后都完整保留', () async {
    await state.startBlankData();
    await state.quickAdd(kCategories['milk']!);
    await state.saveMilestone(name: '第一次叫妈妈', done: true, date: '2026-04-01');
    final ownEntryId = (await db.db.rawQuery('SELECT id FROM entries'))
        .single['id'];
    expect(ownEntryId.toString(), isNot(startsWith('sample-')));

    await state.loadSampleData();
    expect(state.sampleEntryCount, greaterThan(300));
    await state.loadSampleData(); // 重复导入不叠加

    var allIds = await db.db.rawQuery('SELECT id FROM entries');
    expect(
      allIds.where((r) => r['id'] == ownEntryId).length,
      1,
      reason: '自有记录不能被清除或重载示例影响',
    );

    final removed = await state.clearSampleData();
    expect(removed, greaterThan(300));
    allIds = await db.db.rawQuery('SELECT id FROM entries');
    expect(allIds.map((r) => r['id']).toList(), [ownEntryId]);
    final milestones = await db.db.rawQuery('SELECT name FROM milestones');
    expect(milestones.map((r) => r['name']).toList(), ['第一次叫妈妈']);
  });

  test('自定义类别满 12 个时导入示例不覆盖也不挤占用户类别', () async {
    await state.startBlankData();
    for (var i = 0; i < kMaxCustomCategories; i++) {
      final err = await state.addCustomCategory(
        label: '自定义$i',
        icon: '⭐',
        color: 'care',
        measure: 'count',
        unit: '次',
        step: 1,
        amount: 1,
        span: false,
        presets: const [],
        home: false,
      );
      expect(err, isNull);
    }
    expect(state.customCategories.length, kMaxCustomCategories);

    await state.loadSampleData();
    expect(state.customCategories.length, kMaxCustomCategories);
    expect(state.hasSampleData, isTrue);

    await state.clearSampleData();
    expect(state.customCategories.length, kMaxCustomCategories);
    for (var i = 0; i < kMaxCustomCategories; i++) {
      expect(state.customCategories.any((c) => c.label == '自定义$i'), isTrue);
    }
  });
}
