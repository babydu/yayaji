import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yayangji/core/theme/tokens.dart';
import 'package:yayangji/core/theme/yaya_theme.dart';
import 'package:yayangji/data/models/entry.dart';
import 'package:yayangji/widgets/day_timeline.dart';

var _seq = 0;

Entry _entry({
  required String category,
  String type = '',
  String typeKind = '',
  double amount = 0,
  int? start,
  int? end,
  int? durationMin,
  String dayKey = '2026-03-18',
}) {
  const stamp = 1773849600000; // 2026-03-18 12:00 +08:00 附近，仅作占位
  return Entry(
    id: 'e${_seq++}',
    babyId: 'b',
    category: category,
    ts: end ?? start ?? stamp,
    dayKey: dayKey,
    type: type,
    typeKind: typeKind,
    amount: amount,
    startTs: start,
    endTs: end,
    durationMin: durationMin,
    createdAt: stamp,
    updatedAt: stamp,
  );
}

int _ms(DateTime d) => d.millisecondsSinceEpoch;

Widget _host(
  Widget child, {
  double width = 320,
  double textScale = 1,
}) => MaterialApp(
  theme: buildYayaTheme(AppTokens.sand),
  home: Scaffold(
    body: Builder(
      builder: (context) => MediaQuery(
        data: MediaQuery.of(
          context,
        ).copyWith(textScaler: TextScaler.linear(textScale)),
        child: Center(
          child: SizedBox(
            width: width,
            child: SingleChildScrollView(child: child),
          ),
        ),
      ),
    ),
  ),
);

void main() {
  setUp(() => _seq = 0);

  testWidgets('睡眠画成色带、尿裤与喂奶画成图标，都在时间轴范围内', (tester) async {
    final sleep = _entry(
      category: 'sleep',
      typeKind: 'asleep',
      start: _ms(DateTime(2026, 3, 18, 22)),
      end: _ms(DateTime(2026, 3, 19, 6)),
      durationMin: 480,
    );
    final diaper = _entry(
      category: 'diaper',
      type: '尿尿',
      typeKind: 'pee',
    );
    final milk = _entry(
      category: 'milk',
      type: '瓶喂',
      typeKind: 'bottle',
      amount: 120,
    );

    await tester.pumpWidget(
      _host(
        DayTimeline(
          dayKey: '2026-03-18',
          entries: [sleep, diaper, milk],
          isToday: true,
          now: DateTime(2026, 3, 18, 20, 30),
          categoryOf: (e) => e.category,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byIcon(Icons.bedtime), findsOneWidget);
    expect(find.byIcon(Icons.water_drop), findsOneWidget);
    expect(find.byIcon(Icons.local_drink), findsOneWidget);

    final timeline = tester.getRect(find.byType(DayTimeline));
    for (final icon in [
      Icons.bedtime,
      Icons.water_drop,
      Icons.local_drink,
    ]) {
      final rect = tester.getRect(find.byIcon(icon));
      expect(rect.left, greaterThanOrEqualTo(timeline.left - 0.01));
      expect(rect.right, lessThanOrEqualTo(timeline.right + 0.01));
      expect(rect.top, greaterThanOrEqualTo(timeline.top - 0.01));
      expect(rect.bottom, lessThanOrEqualTo(timeline.bottom + 0.01));
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('点图标选中，长按进入编辑', (tester) async {
    final diaper = _entry(category: 'diaper', type: '尿尿', typeKind: 'pee');
    Entry? tapped;
    String? editedCategory;
    Entry? editedEntry;
    await tester.pumpWidget(
      _host(
        DayTimeline(
          dayKey: '2026-03-18',
          entries: [diaper],
          isToday: false,
          now: DateTime(2026, 3, 18),
          categoryOf: (e) => e.category,
          onTap: (e) => tapped = e,
          onEdit: (category, e) {
            editedCategory = category;
            editedEntry = e;
          },
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.water_drop));
    expect(tapped?.id, diaper.id);

    await tester.longPress(find.byIcon(Icons.water_drop));
    expect(editedCategory, 'diaper');
    expect(editedEntry?.id, diaper.id);
  });

  testWidgets('同一分钟的多条记录上下错层，不糊在一起', (tester) async {
    final same = DateTime(2026, 3, 18, 12);
    final entries = [
      for (var i = 0; i < 10; i++)
        _entry(
          category: 'water',
          type: '白开水',
          amount: 10,
          start: _ms(same.add(Duration(seconds: i))),
        ),
    ];
    await tester.pumpWidget(
      _host(
        DayTimeline(
          dayKey: '2026-03-18',
          entries: entries,
          isToday: false,
          now: DateTime(2026, 3, 18),
          categoryOf: (e) => e.category,
        ),
      ),
    );
    await tester.pumpAndSettle();

    final icons = find.byIcon(Icons.emoji_food_beverage);
    expect(icons, findsNWidgets(10));
    final tops = <double>{};
    for (var i = 0; i < 10; i++) {
      tops.add(tester.getTopLeft(icons.at(i)).dy);
    }
    expect(tops.length, 8);
    expect(tester.takeException(), isNull);
  });

  testWidgets('窄屏 320 + 2 倍字号不溢出，空态有说明', (tester) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      _host(
        DayTimeline(
          dayKey: '2026-03-18',
          entries: const [],
          isToday: false,
          now: DateTime(2026, 3, 18),
          categoryOf: (e) => e.category,
        ),
        width: 280,
        textScale: 2,
      ),
    );
    expect(tester.takeException(), isNull);
    expect(find.textContaining('还没有记录'), findsOneWidget);
  });
}
