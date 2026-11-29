import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yayangji/core/theme/tokens.dart';
import 'package:yayangji/core/theme/yaya_theme.dart';
import 'package:yayangji/data/models/baby.dart';
import 'package:yayangji/data/models/entry.dart';
import 'package:yayangji/features/share/day_share_card.dart';

import '../helpers/test_env.dart';

const _baby = Baby(
  id: 'baby',
  name: '小满',
  gender: '女宝',
  birth: '2026-01-20',
  color: '#b05630',
);

const _day = '2026-03-18';

Entry _entry({
  required int index,
  required String category,
  String type = '',
  String typeKind = '',
  String customCategoryId = '',
  double amount = 0,
  String unit = '',
  int hour = 8,
  int minute = 0,
  int? durationMin,
  Map<String, String> attrs = const {},
}) {
  final at = DateTime(2026, 3, 18, hour, minute);
  final ms = at.millisecondsSinceEpoch;
  return Entry(
    id: 'e_$index',
    babyId: 'baby',
    category: category,
    customCategoryId: customCategoryId,
    type: type,
    typeKind: typeKind,
    amount: amount,
    unit: unit,
    ts: ms,
    dayKey: _day,
    durationMin: durationMin,
    createdAt: ms,
    updatedAt: ms,
    attrs: attrs,
  );
}

/// 14 条明细覆盖常用类别，用来验证长图完整展开与各类统计行。
List<Entry> _entries() => [
      _entry(
        index: 1,
        category: 'milk',
        type: '瓶喂',
        typeKind: 'bottle',
        amount: 120,
        unit: 'ml',
        hour: 7,
        minute: 40,
      ),
      _entry(
        index: 2,
        category: 'diaper',
        type: '大便',
        typeKind: 'poop',
        hour: 8,
        attrs: const {'大便': '大便', '适中': '适中'},
      ),
      _entry(
        index: 3,
        category: 'milk',
        type: '母乳右',
        typeKind: 'breast',
        amount: 18,
        unit: '分',
        hour: 9,
        minute: 15,
      ),
      _entry(
        index: 4,
        category: 'water',
        type: '饮水',
        amount: 20,
        unit: 'ml',
        hour: 10,
      ),
      _entry(
        index: 5,
        category: 'sun',
        type: '户外',
        typeKind: 'outdoor',
        amount: 25,
        unit: '分',
        durationMin: 25,
        hour: 10,
        minute: 40,
      ),
      _entry(
        index: 6,
        category: 'milk',
        type: '瓶喂',
        typeKind: 'bottle',
        amount: 100,
        unit: 'ml',
        hour: 12,
      ),
      _entry(
        index: 7,
        category: 'diaper',
        type: '尿尿',
        typeKind: 'pee',
        hour: 12,
        minute: 40,
      ),
      _entry(
        index: 8,
        category: 'sleep',
        type: '午睡',
        typeKind: 'asleep',
        amount: 90,
        unit: '分',
        durationMin: 90,
        hour: 13,
      ),
      _entry(
        index: 9,
        category: 'temp',
        type: '腋温',
        amount: 36.6,
        unit: '°C',
        hour: 15,
      ),
      _entry(
        index: 10,
        category: 'milk',
        type: '瓶喂',
        typeKind: 'bottle',
        amount: 110,
        unit: 'ml',
        hour: 16,
        minute: 10,
      ),
      _entry(
        index: 11,
        category: 'diaper',
        type: '尿尿',
        typeKind: 'pee',
        hour: 17,
      ),
      _entry(
        index: 12,
        category: 'care',
        type: '洗澡',
        amount: 0,
        hour: 18,
        minute: 10,
      ),
      _entry(
        index: 13,
        category: 'custom',
        customCategoryId: 'c_1',
        amount: 1,
        unit: '次',
        hour: 19,
      ),
      _entry(
        index: 14,
        category: 'sleep',
        type: '入睡',
        typeKind: 'asleep',
        amount: 480,
        unit: '分',
        durationMin: 480,
        hour: 20,
      ),
    ];

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await loadTestFonts();
  });

  testWidgets('分享卡 golden：390 宽缩放预览', (tester) async {
    tester.view.physicalSize = const Size(390, 2600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final boundaryKey = GlobalKey();
    await tester.pumpWidget(
      MaterialApp(
        theme: buildYayaTheme(AppTokens.sand),
        home: Scaffold(
          backgroundColor: AppTokens.sand.bg,
          body: SingleChildScrollView(
            child: RepaintBoundary(
              key: boundaryKey,
              child: SizedBox(
                width: 390,
                child: FittedBox(
                  fit: BoxFit.fitWidth,
                  alignment: Alignment.topCenter,
                  child: DayShareCard(
                    baby: _baby,
                    dayKey: _day,
                    entries: _entries(),
                    isToday: true,
                    customLabels: const {'c_1': '抚触'},
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final context = tester.element(find.byType(DayShareCard));
    await tester.runAsync(
      () => precacheImage(
        const AssetImage('assets/images/app_icon.png'),
        context,
      ),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    await expectLater(
      find.byKey(boundaryKey),
      matchesGoldenFile('goldens/day_share_card_light.png'),
    );
  });
}
