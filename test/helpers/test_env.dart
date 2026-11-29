import 'dart:io';

import 'package:flutter/services.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:yayangji/data/attachment/attachment_store.dart';
import 'package:yayangji/data/db/app_database.dart';
import 'package:yayangji/data/seed/seed_data.dart';
import 'package:yayangji/state/app_state.dart';

/// 固定时钟：所有测试与 golden 用同一个「现在」，保证截图可复现。
final DateTime kTestNow = DateTime(2026, 3, 18, 20, 30);

class TestEnv {
  TestEnv(this.db, this.state);

  final AppDatabase db;
  final AppState state;

  Future<void> dispose() async {
    state.dispose();
    await db.close();
  }
}

bool _ffiReady = false;

Future<TestEnv> createTestEnv({
  DateTime? now,
  DateTime Function()? clock,
  AttachmentStore? attachmentStore,
  /// 需要同时开两个库（如导出→导入往返）时传不同路径：
  /// sqflite 对同一路径默认复用同一连接，`:memory:` 会互相干扰。
  String? path,
}) async {
  if (!_ffiReady) {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    _ffiReady = true;
  }
  final db = await AppDatabase.open(
    path: path ?? inMemoryDatabasePath,
    enableSeed: false,
  );
  await SeedData.apply(db.db, now: now ?? kTestNow);
  final state = AppState(
    db,
    clock: clock ?? () => now ?? kTestNow,
    attachmentStore: attachmentStore,
  );
  await state.load();
  return TestEnv(db, state);
}

/// 测试环境没有系统字体，golden 会画成方块。
/// 这里把本机中文字体注册成 serif / sans-serif / monospace 三个家族名，
/// 与生产代码使用的字体栈完全同名，不改任何组件样式。
Future<void> loadTestFonts() async {
  final home = Platform.environment['HOME'] ?? '';
  final candidates = [
    '$home/.local/share/fonts/微软正黑体.ttf',
    '$home/.local/share/fonts/方正黑体_GBK.TTF',
  ];
  File? file;
  for (final path in candidates) {
    final f = File(path);
    if (f.existsSync()) {
      file = f;
      break;
    }
  }
  if (file != null) {
    final bytes = await file.readAsBytes();
    for (final family in ['serif', 'sans-serif', 'monospace']) {
      final loader = FontLoader(family)
        ..addFont(Future.value(ByteData.view(bytes.buffer)));
      await loader.load();
    }
  }

  // flutter_tester 默认把所有字体替换成 Ahem，图标会变方块。
  // 手动注册 SDK 里的 MaterialIcons，截图才和真机一致。
  final iconFile = File(
    '$home/flutter-sdk/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
  );
  if (iconFile.existsSync()) {
    final iconBytes = await iconFile.readAsBytes();
    final iconLoader = FontLoader('MaterialIcons')
      ..addFont(Future.value(ByteData.view(iconBytes.buffer)));
    await iconLoader.load();
  }
}
