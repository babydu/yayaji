import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:yayangji/data/categories.dart';
import 'package:yayangji/data/db/app_database.dart';
import 'package:yayangji/data/seed/seed_data.dart';

import '../helpers/test_env.dart';

void main() {
  late TestEnv env;

  setUp(() async {
    env = await createTestEnv();
  });

  tearDown(() async {
    await env.dispose();
  });

  group('自定义属性选项', () {
    test('新增后持久化，重开 AppState 仍在候选里', () async {
      final state = env.state;
      expect(
        await state.addAttrOption(
          categoryKey: 'diaper',
          attrId: 'stool',
          value: '玉米粒状',
        ),
        isNull,
      );
      expect(state.customAttrOptions('diaper', 'stool'), ['玉米粒状']);
      final def = kCategories['diaper']!.attrs!;
      expect(state.attrOptionsFor('diaper', def), contains('玉米粒状'));

      await state.load();
      expect(state.customAttrOptions('diaper', 'stool'), ['玉米粒状']);
    });

    test('同类别文本唯一、长度与数量有上限', () async {
      final state = env.state;
      expect(
        await state.addAttrOption(
          categoryKey: 'diaper',
          attrId: 'stool',
          value: '糊状',
        ),
        '这个类别里已经有「糊状」了',
      );
      expect(
        await state.addAttrOption(
          categoryKey: 'diaper',
          attrId: 'stool',
          value: '',
        ),
        '请填写选项内容',
      );
      expect(
        await state.addAttrOption(
          categoryKey: 'diaper',
          attrId: 'stool',
          value: '一二三四五六七八九十一二三',
        ),
        '选项最多 12 个字',
      );

      for (var i = 0; i < 20; i++) {
        expect(
          await state.addAttrOption(
            categoryKey: 'diaper',
            attrId: 'stool',
            value: '自定义$i',
          ),
          isNull,
        );
      }
      expect(
        await state.addAttrOption(
          categoryKey: 'diaper',
          attrId: 'stool',
          value: '再来一个',
        ),
        '每组属性最多 20 个自定义选项',
      );
    });

    test('改名同步改写历史记录与上次使用，删选项不碰历史', () async {
      final state = env.state;
      const oldValue = '玉米粒状';
      expect(
        await state.addAttrOption(
          categoryKey: 'diaper',
          attrId: 'stool',
          value: oldValue,
        ),
        isNull,
      );

      final babyId = state.baby!.id;
      final nowMs = kTestNow.millisecondsSinceEpoch;
      await env.db.db.insert('entries', {
        'id': 'attr-history-1',
        'baby_id': babyId,
        'category': 'diaper',
        'type': '拉屎',
        'type_kind': 'poop',
        'ts': nowMs,
        'day_key': '2026-03-18',
        'created_at': nowMs,
        'updated_at': nowMs,
      });
      await env.db.db.insert('entry_attrs', {
        'entry_id': 'attr-history-1',
        'attr_key': oldValue,
        'attr_value': oldValue,
      });
      await env.db.db.insert('last_used_attrs', {
        'baby_id': babyId,
        'category': 'diaper',
        'attr_key': oldValue,
        'attr_value': oldValue,
      });

      expect(
        await state.renameAttrOption(
          categoryKey: 'diaper',
          attrId: 'stool',
          oldValue: oldValue,
          newValue: '玉米渣',
        ),
        isNull,
      );
      expect(state.customAttrOptions('diaper', 'stool'), ['玉米渣']);

      final attrs = await env.db.db.query(
        'entry_attrs',
        where: 'entry_id = ?',
        whereArgs: ['attr-history-1'],
      );
      expect(attrs.single['attr_key'], '玉米渣');
      expect(attrs.single['attr_value'], '玉米渣');

      final lastAttrs = await env.db.db.query(
        'last_used_attrs',
        where: 'baby_id = ?',
        whereArgs: [babyId],
      );
      expect(lastAttrs.single['attr_key'], '玉米渣');

      expect(
        await state.deleteAttrOption(
          categoryKey: 'diaper',
          attrId: 'stool',
          value: '玉米渣',
        ),
        isNull,
      );
      expect(state.customAttrOptions('diaper', 'stool'), isEmpty);
      final kept = await env.db.db.query(
        'entry_attrs',
        where: 'entry_id = ?',
        whereArgs: ['attr-history-1'],
      );
      expect(kept.single['attr_key'], '玉米渣');
    });

    test('内置选项只读，不能改名或删除', () async {
      final state = env.state;
      expect(
        await state.renameAttrOption(
          categoryKey: 'sleep',
          attrId: 'wakeState',
          oldValue: '哭醒',
          newValue: '大哭醒',
        ),
        '内置选项不能改名',
      );
      expect(
        await state.deleteAttrOption(
          categoryKey: 'sleep',
          attrId: 'wakeState',
          value: '哭醒',
        ),
        '内置选项不能删除',
      );
    });
  });

  group('奶粉品牌记忆', () {
    test('按宝宝记住上次品牌与段位，重开仍在', () async {
      final state = env.state;
      expect(state.formulaBrand, isEmpty);
      expect(state.formulaStage, isEmpty);

      await state.rememberFormula(brand: '爱他美', stage: '2 段');
      expect(state.formulaBrand, '爱他美');
      expect(state.formulaStage, '2 段');

      await state.load();
      expect(state.formulaBrand, '爱他美');
      expect(state.formulaStage, '2 段');

      // 换成 B 品牌后，默认值跟着换；段位不受影响。
      await state.rememberFormula(brand: '飞鹤');
      expect(state.formulaBrand, '飞鹤');
      expect(state.formulaStage, '2 段');
      await state.load();
      expect(state.formulaBrand, '飞鹤');
    });
  });

  group('加号面板排序', () {
    test('手动顺序持久化，未列出的类别追加，恢复自动后清空', () async {
      final state = env.state;
      expect(state.hasManualPickerOrder, isFalse);
      expect(state.pickerKeys, contains('tooth'));

      await state.setPickerOrder(['sleep', 'diaper', 'milk']);
      expect(state.hasManualPickerOrder, isTrue);
      expect(state.pickerKeys.take(3).toList(), ['sleep', 'diaper', 'milk']);
      expect(state.pickerKeys.toSet(), state.allCategoryKeys.toSet());

      await state.load();
      expect(state.pickerKeys.take(3).toList(), ['sleep', 'diaper', 'milk']);

      await state.clearPickerOrder();
      expect(state.hasManualPickerOrder, isFalse);
    });
  });

  group('v2 → 最新版本迁移', () {
    late Directory dir;

    setUp(() {
      dir = Directory.systemTemp.createTempSync('yayangji_migrate_');
    });

    tearDown(() {
      dir.deleteSync(recursive: true);
    });

    Future<String> prepareV2Database() async {
      final path = '${dir.path}/yayangji.db';
      final seeded = await createTestEnv(path: path);
      await seeded.db.db.execute('DROP TABLE attr_options');
      // 当前版本新建的库里已经有 v4 计时表，这里换成 v2 的旧结构再升级。
      await seeded.db.db.execute('DROP TABLE running_timers');
      await seeded.db.db.execute('''
        CREATE TABLE running_timers (
          baby_id TEXT PRIMARY KEY,
          category TEXT NOT NULL,
          custom_category_id TEXT NOT NULL DEFAULT '',
          type TEXT NOT NULL DEFAULT '',
          type_kind TEXT NOT NULL DEFAULT '',
          started_at INTEGER NOT NULL,
          side TEXT NOT NULL DEFAULT '',
          left_sec INTEGER NOT NULL DEFAULT 0,
          right_sec INTEGER NOT NULL DEFAULT 0,
          side_started_at INTEGER,
          paused_at INTEGER
        )
      ''');
      await seeded.db.db.insert('settings', {
        'key': 'trackNotify',
        'value': '1',
      });
      await seeded.db.db.insert('settings', {
        'key': 'lastBreastSide:${seeded.state.baby!.id}',
        'value': '右',
      });
      await seeded.db.db.execute('PRAGMA user_version = 2');
      await seeded.dispose();
      return path;
    }

    test('进行中的睡眠先结算成记录，再删表并清理设置', () async {
      final path = await prepareV2Database();
      final nowMs = DateTime.now().millisecondsSinceEpoch;
      final db = await databaseFactory.openDatabase(path);
      await db.insert('running_timers', {
        'baby_id': SeedData.babyId,
        'category': 'sleep',
        'type': '奶睡',
        'type_kind': 'asleep',
        'started_at': nowMs - 25 * 60 * 1000,
        'side': '',
        'left_sec': 0,
        'right_sec': 0,
      });
      await db.close();

      final migrated = await AppDatabase.open(path: path, enableSeed: false);
      addTearDown(migrated.close);

      final tables = await migrated.db.rawQuery(
        "SELECT name FROM sqlite_master WHERE type = 'table'",
      );
      expect(tables.map((r) => r['name']), contains('attr_options'));
      // v4 重新建了计时表，但 v2 的旧计时已先结算成记录，不能复活。
      expect(tables.map((r) => r['name']), contains('running_timers'));
      expect(await migrated.db.query('running_timers'), isEmpty);

      final settled = await migrated.db.query(
        'entries',
        where: 'note = ?',
        whereArgs: ['由计时自动结算'],
      );
      expect(settled, hasLength(1));
      expect(settled.single['category'], 'sleep');
      expect(settled.single['type'], '奶睡');
      expect(settled.single['duration_min'], inInclusiveRange(24, 26));
      expect(settled.single['start_ts'], isNotNull);

      final settings = await migrated.db.query('settings');
      final keys = settings.map((r) => r['key']).toSet();
      expect(keys, isNot(contains('trackNotify')));
      expect(
        keys.where((k) => (k as String).startsWith('lastBreastSide:')),
        isEmpty,
      );
    });

    test('进行中的亲喂按两侧秒数结算，起始时间保留', () async {
      final path = await prepareV2Database();
      final nowMs = DateTime.now().millisecondsSinceEpoch;
      final start = nowMs - 5 * 60 * 1000;
      final db = await databaseFactory.openDatabase(path);
      await db.insert('running_timers', {
        'baby_id': SeedData.babyId,
        'category': 'milk',
        'type': '母乳左',
        'type_kind': 'breast',
        'started_at': start,
        'side': '左',
        'left_sec': 120,
        'right_sec': 0,
        'side_started_at': nowMs - 60 * 1000,
      });
      await db.close();

      final migrated = await AppDatabase.open(path: path, enableSeed: false);
      addTearDown(migrated.close);
      final settled = await migrated.db.query(
        'entries',
        where: 'note = ?',
        whereArgs: ['由计时自动结算'],
      );
      expect(settled, hasLength(1));
      expect(settled.single['category'], 'milk');
      expect(settled.single['type'], '母乳左');
      expect(settled.single['start_ts'], start);
      expect(settled.single['duration_min'], inInclusiveRange(3, 4));
    });
  });
}
