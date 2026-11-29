import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yayangji/core/theme/tokens.dart';
import 'package:yayangji/core/theme/yaya_theme.dart';
import 'package:yayangji/data/models/entry.dart';
import 'package:yayangji/features/record/entry_brief_sheet.dart';

void main() {
  testWidgets('点时间轴记录弹出面板，可直接进入编辑', (tester) async {
    final ts = DateTime(2026, 3, 18, 20, 30).millisecondsSinceEpoch;
    final entry = Entry(
      id: 'e1',
      babyId: 'b1',
      category: 'diaper',
      type: '小便',
      amount: 0,
      unit: '',
      ts: ts,
      dayKey: '2026-03-18',
      createdAt: ts,
      updatedAt: ts,
    );
    bool? result;

    await tester.pumpWidget(
      MaterialApp(
        theme: buildYayaTheme(AppTokens.sand),
        home: Scaffold(
          body: Builder(
            builder: (ctx) => TextButton(
              onPressed: () async {
                result = await showEntryBriefSheet(
                  ctx,
                  category: 'diaper',
                  entry: entry,
                );
              },
              child: const Text('打开'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('打开'));
    await tester.pumpAndSettle();

    expect(find.text('换尿裤 · 小便'), findsOneWidget);
    expect(find.textContaining('20:30'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('entry-brief-edit')));
    await tester.pumpAndSettle();
    expect(result, isTrue);
  });
}
