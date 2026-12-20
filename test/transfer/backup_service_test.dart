import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:yayaji/core/app_info.dart';
import 'package:yayaji/core/stats/day_summary.dart';
import 'package:yayaji/data/dao/attachment_dao.dart';
import 'package:yayaji/data/transfer/backup_service.dart';

import '../helpers/test_env.dart';

String loadLegacy() =>
    File('test/fixtures/legacy_0_7_2_v5.json').readAsStringSync();

Future<int> countOf(TestEnv env, String table) async {
  final rows = await env.db.db.rawQuery('SELECT COUNT(*) AS c FROM $table');
  return rows.first['c'] as int;
}

void main() {
  final now = DateTime(2026, 3, 18, 20, 30);

  test('旧版导出导入后今日概览与旧版 computeStats 完全一致（bases 忽略）', () async {
    final env = await createTestEnv(now: now);
    addTearDown(env.dispose);
    final state = env.state;

    final report = await state.importBackup(loadLegacy());
    expect(report.legacy, isTrue);
    expect(report.sourceVersion, 5);
    expect(report.babies, 1);
    expect(report.entries, 8);
    expect(report.milestones, 2);
    expect(report.customCategories, 1);
    expect(report.familyMembers, 2);
    expect(report.skippedEntries, 0);
    expect(report.ignoredAttachmentRefs, 2);

    expect(state.baby!.name, '小满');
    expect(state.babies.length, 1);
    expect(state.totalEntries, 8);

    // 与旧版 store.js computeStats（bases 清零）逐项一致。
    final totals = state.todayTotals;
    expect(totals.bottleMl, 120);
    expect(totals.breastMin, 15);
    expect(totals.feedCount, 2);
    expect(totals.sleepMin, 90);
    expect(totals.diaperCount, 1);
    expect(totals.waterMl, 60);
    expect(totals.sunMin, 20);

    // 旧版 bases 是 500/3/2，导入后绝不能叠加进来。
    expect(totals.bottleMl, isNot(620));
    expect(totals.feedCount, isNot(5));
    expect(totals.diaperCount, isNot(3));

    final labels = {
      for (final c in state.customCategories) c.id: c.label,
    };
    final rows = daySummaryRows(state.todayEntries, customLabels: labels);
    expect(rows.map((r) => r.key).toList(), [
      'milk',
      'diaper',
      'water',
      'sun',
      'sleep',
      'custom:c1',
    ]);
    final text = {for (final r in rows) r.key: r.text};
    expect(text['milk'], '2 次 · 瓶喂 120 ml · 亲喂 15 分');
    expect(text['sleep'], '共 1 小时 30 分 · 1 次');
    expect(text['diaper'], '1 次 · 尿尿 ×1');
    expect(text['water'], '1 次 · 60 ml');
    expect(text['sun'], '1 次 · 20 分');
    expect(text['custom:c1'], '1 次 · 10 分');

    // 时间线：今日 7 条，按时间倒序；昨天的夜奶不混进今天。
    final timeline = state.todayEntries;
    expect(timeline.length, 7);
    for (var i = 1; i < timeline.length; i++) {
      expect(timeline[i - 1].ts >= timeline[i].ts, isTrue);
    }
    expect(timeline.first.category, 'custom');
    expect(timeline.last.id, 'e-milk-1');

    // 旧版进行中的计时不再导入，但不能因此让整次导入失败。
    expect(state.todayEntries, isNotEmpty);

    // 设置按白名单迁移。
    expect(state.themeChoice, 'cool');
    expect(state.quietStartHour, 22);
    expect(state.quietEndHour, 6);
    expect(state.vaxLeadDays, 7);
  });

  test('导入失败整体回滚，原数据一条不少', () async {
    final env = await createTestEnv(now: now);
    addTearDown(env.dispose);
    final state = env.state;
    final entriesBefore = await countOf(env, 'entries');
    final babiesBefore = await countOf(env, 'babies');
    expect(entriesBefore, greaterThan(0));

    final data =
        jsonDecode(await state.backup.exportJson(now: now)) as Map<String, Object?>;
    final babies = List<Object?>.from(data['babies']! as List);
    // 重复的宝宝 id 会在事务里撞主键，用来验证回滚。
    babies.add(Map<String, Object?>.from(babies.first as Map));
    data['babies'] = babies;

    await expectLater(
      state.importBackup(jsonEncode(data)),
      throwsA(isA<Exception>()),
    );

    expect(await countOf(env, 'entries'), entriesBefore);
    expect(await countOf(env, 'babies'), babiesBefore);
    await state.load();
    expect(state.baby!.name, '芽芽', reason: '原宝宝档案不能被半份数据替换');
    expect(state.totalEntries, entriesBefore);
    expect(state.todayTotals.feedCount, 4);
  });

  test('JSON 导出再导入：记录、附件引用与设置完整往返', () async {
    final source = await createTestEnv(now: now);
    addTearDown(source.dispose);
    final entryId = source.state.todayEntries.first.id;
    // v3 新增的自定义属性选项也要能原样往返，包括软删除的项。
    await source.state.addAttrOption(
      categoryKey: 'diaper',
      attrId: 'stool',
      value: '玉米粒状',
    );
    await source.state.addAttrOption(
      categoryKey: 'diaper',
      attrId: 'stool',
      value: '偏绿',
    );
    await source.state.deleteAttrOption(
      categoryKey: 'diaper',
      attrId: 'stool',
      value: '偏绿',
    );
    const attachmentId = 'att-round-trip';
    await source.db.db.insert('attachments', {
      'id': attachmentId,
      'entry_id': entryId,
      'path': '/data/user/0/site.foxzzz.yayaji/files/photos/a.jpg',
      'thumb_path': '/data/user/0/site.foxzzz.yayaji/files/photos/a.thumb.jpg',
      'mime': 'image/jpeg',
      'width': 1200,
      'height': 1600,
      'bytes': 300000,
      'created_at': now.millisecondsSinceEpoch,
    });

    final text = await source.state.backup.exportJson(now: now);
    final decoded = jsonDecode(text) as Map<String, Object?>;
    expect(decoded['format'], kExportFormat);
    // 备份格式标记属于对外契约，改名要带着测试一起改。
    expect(kExportFormat, 'yayaji.export');
    expect(decoded['appVersion'], kAppVersion);
    expect(decoded['schemaVersion'], 1);
    final exportedEntries = decoded['entries']! as List;
    expect(exportedEntries.length, source.state.totalEntries);
    expect((decoded['attrOptions']! as List).length, 2);
    final withAttachments = exportedEntries.cast<Map<String, Object?>>()
        .firstWhere((e) => e['id'] == entryId);
    expect(
      (withAttachments['attachments']! as List).single['path'],
      '/data/user/0/site.foxzzz.yayaji/files/photos/a.jpg',
    );

    final dir = await Directory.systemTemp.createTemp('yayaji-round-trip');
    addTearDown(() => dir.delete(recursive: true));
    final target = await createTestEnv(
      now: now,
      path: '${dir.path}/target.db',
    );
    addTearDown(target.dispose);
    final report = await target.state.importBackup(text);
    expect(report.legacy, isFalse);
    expect(report.sourceVersion, 1);
    expect(report.entries, source.state.totalEntries);
    expect(report.babies, 1);

    expect(target.state.totalEntries, source.state.totalEntries);
    expect(target.state.todayTotals.bottleMl, source.state.todayTotals.bottleMl);
    expect(target.state.todayTotals.sleepMin, source.state.todayTotals.sleepMin);
    expect(target.state.customAttrOptions('diaper', 'stool'), ['玉米粒状']);
    final restoredOptions = await target.db.db.query(
      'attr_options',
      where: 'category_key = ?',
      whereArgs: ['diaper'],
    );
    expect(restoredOptions, hasLength(2));
    expect(
      restoredOptions.where((r) => r['deleted'] == 1).map((r) => r['value']),
      ['偏绿'],
    );

    final attachments = await AttachmentDao(target.db.db).all();
    expect(attachments.length, 1);
    expect(attachments.single.id, attachmentId);
    expect(attachments.single.entryId, entryId);
    expect(attachments.single.thumbPath, endsWith('a.thumb.jpg'));
    expect(attachments.single.bytes, 300000);
  });

  test('CSV 导出：列名与旧版一致，带 BOM，行数等于记录数加表头', () async {
    final env = await createTestEnv(now: now);
    addTearDown(env.dispose);
    final csv = await env.state.backup.exportCsv(now: now);
    expect(csv.startsWith('\uFEFF'), isTrue);
    final lines = csv.replaceFirst('\uFEFF', '').split('\r\n');
    expect(
      lines.first,
      '宝宝,宝宝ID,日期,时间,类别,类型,数值,数量,单位,开始,结束,时长(分),'
      '左侧(秒),右侧(秒),侧别,属性,颜色,药品,疫苗,备注,记录人',
    );
    expect(lines.length, env.state.totalEntries + 1);
    expect(csv, contains('配方奶'));
    expect(csv, contains('芽芽'));
    // 每条记录都是 21 列。
    for (final line in lines.skip(1)) {
      expect(line.split(',').length, 21, reason: line);
    }
  });

  test('不是备份的文件给出明确提示，不碰库', () async {
    final env = await createTestEnv(now: now);
    addTearDown(env.dispose);
    final before = await countOf(env, 'entries');

    await expectLater(
      env.state.importBackup('{"hello":1}'),
      throwsA(
        isA<BackupException>().having(
          (e) => e.message,
          'message',
          contains('entries'),
        ),
      ),
    );
    await expectLater(
      env.state.importBackup('not json'),
      throwsA(isA<BackupException>()),
    );
    expect(await countOf(env, 'entries'), before);
  });
}
