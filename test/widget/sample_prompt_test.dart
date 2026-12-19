import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:yayangji/app.dart';
import 'package:yayangji/data/attachment/attachment_store.dart';
import 'package:yayangji/data/db/app_database.dart';
import 'package:yayangji/state/app_state.dart';

import '../helpers/test_env.dart';

void main() {
  late Directory temp;
  late AppDatabase db;
  late AppState state;

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  setUp(() async {
    temp = await Directory.systemTemp.createTemp('yaya_prompt_');
    db = await AppDatabase.open(
      path: inMemoryDatabasePath,
      enableSeed: false,
    );
    state = AppState(
      db,
      clock: () => kTestNow,
      attachmentStore: AttachmentStore(baseDirectory: () async => temp),
    );
    await state.load();
  });

  tearDown(() async {
    state.dispose();
    await db.close();
    if (temp.existsSync()) await temp.delete(recursive: true);
  });

  testWidgets('空库首次启动只说明一次，不再询问示例数据', (tester) async {
    await tester.pumpWidget(YayaApp(state: state));
    await tester.pumpAndSettle();

    expect(find.text('欢迎使用芽芽记'), findsOneWidget);
    expect(find.text('开始使用'), findsOneWidget);
    // 正式版不再提供示例数据入口。
    expect(find.text('加载示例数据'), findsNothing);
    expect(find.text('从空白开始'), findsNothing);
  });

  testWidgets('已有宝宝就不再弹首启说明', (tester) async {
    await tester.runAsync(state.startBlankData);
    await tester.pumpWidget(YayaApp(state: state));
    await tester.pumpAndSettle();

    expect(find.text('欢迎使用芽芽记'), findsNothing);
    expect(find.text('今日概览'), findsOneWidget);
  });
}
