import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yayangji/app.dart';
import 'package:yayangji/features/record/record_sheet.dart';
import 'package:yayangji/features/shell/home_shell.dart';

import '../helpers/test_env.dart';

/// 英文界面的两张基准：今日页与记录表单。
/// 中文基准仍在 screens_golden_test.dart，本次不改动它们的像素。
void main() {
  late TestEnv env;

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await loadTestFonts();
  });

  setUp(() async {
    env = await createTestEnv();
  });

  tearDown(() async {
    await Future<void>.delayed(const Duration(milliseconds: 60));
    await env.dispose();
  });

  Future<void> pumpEnglish(WidgetTester tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.runAsync(() => env.state.setLang('en'));
    await tester.pumpWidget(YayaApp(state: env.state));
    await tester.pumpAndSettle();
  }

  testWidgets('今日 · English', (tester) async {
    await pumpEnglish(tester);
    await expectLater(
      find.byType(HomeShell),
      matchesGoldenFile('goldens/today_en.png'),
    );
  });

  testWidgets('记录表单 · 瓶喂 · English', (tester) async {
    await pumpEnglish(tester);
    await tester.tap(find.bySemanticsLabel('New record'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('cat-tile-milk-bottle')));
    await tester.pumpAndSettle();
    expect(find.byType(RecordSheet), findsOneWidget);
    await expectLater(
      find.byType(RecordSheet),
      matchesGoldenFile('goldens/record_en.png'),
    );
  });
}
