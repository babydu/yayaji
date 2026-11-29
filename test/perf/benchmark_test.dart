import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yayangji/app.dart';
import 'package:yayangji/data/attachment/attachment_store.dart';
import 'package:yayangji/data/db/app_database.dart';

import '../helpers/test_env.dart';

/// P8 性能基线：本机能测的部分（数据加载、首屏构建、整包导出/导入内存）。
/// 真机冷启动、滚动帧率、峰值内存无法在本机测，边界见 真机验收清单.md。
void main() {
  double mb(int bytes) => bytes / 1024 / 1024;

  Future<void> fillEntries(AppDatabase db, String babyId, int count) async {
    final base = DateTime(2026, 3, 18, 20, 30).millisecondsSinceEpoch;
    await db.db.transaction((txn) async {
      final batch = txn.batch();
      for (var i = 0; i < count; i++) {
        final ts = base - i * 47 * 60 * 1000;
        final day = DateTime.fromMillisecondsSinceEpoch(ts);
        batch.insert('entries', {
          'id': 'perf-$i',
          'baby_id': babyId,
          'category': i % 3 == 0 ? 'milk' : (i % 3 == 1 ? 'diaper' : 'sleep'),
          'type': i % 3 == 0 ? '配方奶' : (i % 3 == 1 ? '尿尿' : '自然入睡'),
          'type_kind': i % 3 == 2 ? 'asleep' : 'bottle',
          'amount': i % 3 == 2 ? 45.0 : 120.0,
          'unit': i % 3 == 2 ? '分' : 'ml',
          'ts': ts,
          'day_key':
              '${day.year.toString().padLeft(4, '0')}-'
                  '${day.month.toString().padLeft(2, '0')}-'
                  '${day.day.toString().padLeft(2, '0')}',
          'duration_min': i % 3 == 2 ? 45 : null,
          'created_at': ts,
          'updated_at': ts,
        });
      }
      await batch.commit(noResult: true);
    });
  }

  test('数据加载：5000 条记录下 state.load()', () async {
    final env = await createTestEnv();
    addTearDown(env.dispose);
    await fillEntries(env.db, env.state.baby!.id, 5000);

    final sw = Stopwatch()..start();
    await env.state.load();
    sw.stop();

    // ignore: avoid_print
    print('[perf] load 5000：${sw.elapsedMilliseconds} ms · '
        '总计 ${env.state.totalEntries} 条 · 今日 ${env.state.todayEntries.length} 条');
    expect(env.state.totalEntries, greaterThanOrEqualTo(5000));
  });

  Future<void> measureFirstFrame(WidgetTester tester, TestEnv env) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    // 先完整跑一遍同样的树再卸掉，把 JIT / 字体初始化排除在首帧计时之外。
    await tester.pumpWidget(YayaApp(state: env.state));
    await tester.pumpAndSettle();
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();

    final sw = Stopwatch()..start();
    await tester.pumpWidget(YayaApp(state: env.state));
    await tester.pump();
    sw.stop();

    // ignore: avoid_print
    print('[perf] 首屏构建（debug/JIT，非真机）：${sw.elapsedMilliseconds} ms');
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  }

  group('首屏 · 空库', () {
    late TestEnv env;

    setUp(() async {
      env = await createTestEnv();
    });

    tearDown(() async {
      await Future<void>.delayed(const Duration(milliseconds: 120));
      await env.dispose();
    });

    testWidgets('无记录时今日页首帧', (tester) async {
      await measureFirstFrame(tester, env);
    });
  });

  group('首屏 · 5000 条', () {
    late TestEnv env;

    setUp(() async {
      env = await createTestEnv();
      await fillEntries(env.db, env.state.baby!.id, 5000);
      await env.state.load();
    });

    tearDown(() async {
      await Future<void>.delayed(const Duration(milliseconds: 120));
      await env.dispose();
    });

    testWidgets('5000 条记录下今日页首帧', (tester) async {
      await measureFirstFrame(tester, env);
    });
  });

  test('完整备份：20 张 2MB 照片导出 + 导入的内存与耗时', () async {
    final tmp = await Directory.systemTemp.createTemp('yayangji-perf');
    addTearDown(() => tmp.delete(recursive: true));

    Future<TestEnv> open(String name) => createTestEnv(
      path: '${tmp.path}/$name.db',
      attachmentStore: AttachmentStore(
        baseDirectory: () async => Directory('${tmp.path}/$name'),
      ),
    );

    final src = await open('src');
    addTearDown(src.dispose);
    final store = src.state.attachmentStore;
    final root = await store.base();

    const photoBytes = 2 * 1024 * 1024;
    const photos = 20;
    final payload = List<int>.filled(photoBytes, 7);
    for (var i = 0; i < photos; i++) {
      final rel = 'attachments/perf/entry$i.jpg';
      final file = File('${root.path}/$rel');
      await file.parent.create(recursive: true);
      await file.writeAsBytes(payload, flush: true);
      final entryId = src.state.todayEntries[i % src.state.todayEntries.length].id;
      await src.db.db.insert('attachments', {
        'id': 'perf-att-$i',
        'entry_id': entryId,
        'path': rel,
        'thumb_path': rel,
        'mime': 'image/jpeg',
        'width': 1600,
        'height': 1200,
        'bytes': photoBytes,
        'created_at': DateTime(2026, 3, 18).millisecondsSinceEpoch,
      });
    }

    var peak = ProcessInfo.currentRss;
    final sampler = Timer.periodic(const Duration(milliseconds: 20), (_) {
      final rss = ProcessInfo.currentRss;
      if (rss > peak) peak = rss;
    });
    final before = ProcessInfo.currentRss;

    final sw = Stopwatch()..start();
    final bundle = await src.state.exportBundle();
    final exportMs = sw.elapsedMilliseconds;
    sw.reset();
    final dst = await open('dst');
    addTearDown(dst.dispose);
    final report = await dst.state.importBackupFile(bundle.path);
    final importMs = sw.elapsedMilliseconds;
    sampler.cancel();

    final after = ProcessInfo.currentRss;
    // ignore: avoid_print
    print('[perf] 备份 ${mb(bundle.bytes).toStringAsFixed(1)} MB · '
        '导出 $exportMs ms · 导入 $importMs ms · '
        '还原 ${report.restoredFiles} 个文件 · '
        '进程内存 ${mb(before).toStringAsFixed(0)} → '
        '${mb(after).toStringAsFixed(0)} MB（峰值 ${mb(peak).toStringAsFixed(0)} MB）');

    expect(report.restoredFiles, photos * 2); // 主图 + 缩略图各算一个文件
    expect(bundle.files, photos);
    // 流式读写：40MB 的整包不应该把内存顶上去。
    expect(peak - before, lessThan(200 * 1024 * 1024));
  });
}
