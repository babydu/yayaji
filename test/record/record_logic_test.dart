import 'package:flutter_test/flutter_test.dart';
import 'package:yayangji/data/categories.dart';
import 'package:yayangji/data/dao/last_used_dao.dart';
import 'package:yayangji/features/record/record_logic.dart';

void main() {
  final now = DateTime(2026, 3, 18, 20, 30);

  group('时段校验', () {
    test('同一天结束晚于开始：当日一段', () {
      final r = checkSpan(
        start: DateTime(2026, 3, 18, 13, 0),
        end: DateTime(2026, 3, 18, 14, 20),
        now: now,
      );
      expect(r.ok, isTrue);
      expect(r.minutes, 80);
      expect(r.cross, isFalse);
    });

    test('结束时刻不大于开始时刻时自动顺延到第二天（跨夜）', () {
      final r = checkSpan(
        start: DateTime(2026, 3, 18, 22, 0),
        end: DateTime(2026, 3, 18, 6, 10),
        now: DateTime(2026, 3, 19, 10, 0),
      );
      expect(r.ok, isTrue);
      expect(r.minutes, 490);
      expect(r.cross, isTrue);
      final end = DateTime.fromMillisecondsSinceEpoch(r.endTs!);
      expect(end.day, 19);
    });

    test('结束日期早于开始日期：报错，不自动纠正', () {
      final r = checkSpan(
        start: DateTime(2026, 3, 18, 9, 0),
        end: DateTime(2026, 3, 17, 10, 0),
        now: now,
      );
      expect(r.ok, isFalse);
      expect(r.reason, 'order');
    });

    test('单段超过 24 小时报错', () {
      final r = checkSpan(
        start: DateTime(2026, 3, 17, 10, 0),
        end: DateTime(2026, 3, 18, 11, 0),
        now: now,
      );
      expect(r.ok, isFalse);
      expect(r.reason, 'max');
    });

    test('结束晚于现在报错', () {
      final r = checkSpan(
        start: DateTime(2026, 3, 18, 20, 0),
        end: DateTime(2026, 3, 18, 21, 0),
        now: now,
      );
      expect(r.ok, isFalse);
      expect(r.reason, 'future');
    });
  });

  group('快记取值', () {
    final milk = kCategories['milk']!;

    test('首次快记用类型默认量', () {
      final e = buildQuickEntry(
        def: milk,
        type: milk.quickType(),
        last: null,
        babyId: 'b',
        id: 'x',
        now: now,
        operator: '妈妈',
      );
      expect(e.type, '配方奶');
      expect(e.amount, 120);
      expect(e.unit, 'ml');
      expect(e.startTs, isNull);
      expect(e.dayKey, '2026-03-18');
    });

    test('沿用上次用量与属性', () {
      final e = buildQuickEntry(
        def: kCategories['diaper']!,
        type: kCategories['diaper']!.types[1],
        last: const LastUsed(type: '拉屎', amount: 0, unit: '', attrs: {'糊状': '糊状'}),
        babyId: 'b',
        id: 'x',
        now: now,
        operator: '妈妈',
      );
      expect(e.type, '拉屎');
      expect(e.attrs['糊状'], '糊状');
    });

    test('沿用上次的全部可见属性（多组属性一起带）', () {
      final mixed = kCategories['diaper']!.byValue('混合')!;
      final e = buildQuickEntry(
        def: kCategories['diaper']!,
        type: mixed,
        last: const LastUsed(
          type: '混合',
          amount: 0,
          unit: '',
          attrs: {'糊状': '糊状', '淡黄': '淡黄', '不存在': 'x'},
        ),
        babyId: 'b',
        id: 'x',
        now: now,
        operator: '妈妈',
      );
      expect(e.attrs, {'糊状': '糊状', '淡黄': '淡黄'});
    });

    test('时段类快记：结束=现在，时长沿用上次', () {
      final sun = kCategories['sun']!;
      final e = buildQuickEntry(
        def: sun,
        type: sun.types.first,
        last: const LastUsed(type: '户外', amount: 25, unit: '分'),
        babyId: 'b',
        id: 'x',
        now: now,
        operator: '妈妈',
      );
      expect(e.durationMin, 25);
      expect(e.endTs, now.millisecondsSinceEpoch);
      expect(e.startTs, now.millisecondsSinceEpoch - 25 * 60000);
      expect(e.dayKey, '2026-03-18');
    });
  });

  group('单位换算', () {
    test('ml 与 fl oz 双向换算，落库仍是 ml', () {
      final t = kCategories['milk']!.types[3];
      expect(qtyDisplay(t, 120, true), closeTo(4.06, 0.01));
      expect(qtyToMetric(t, 4, true), closeTo(118.29, 0.05));
      expect(qtyUnitOf(t, true), 'fl oz');
      expect(qtyUnitOf(t, false), 'ml');
    });

    test('辅食可切 g / ml，英制下都不换算', () {
      final solid = kCategories['milk']!.byValue('辅食')!;
      expect(solid.unit, 'g');
      expect(solid.units, ['g', 'ml']);
      expect(solid.convertImperial, isFalse);

      final ml = solid.withUnit('ml');
      expect(qtyUnitOf(ml, true), 'ml');
      expect(qtyDisplay(ml, 30, true), 30);
      expect(qtyToMetric(ml, 30, true), 30);
      expect(qtyUnitOf(solid, true), 'g');

      // 类型其它字段不能被 withUnit 丢掉。
      expect(ml.max, 500);
      expect(ml.presets, solid.presets);
      expect(ml.units, ['g', 'ml']);
    });
  });

  group('类别定义', () {
    test('类别顺序与类型桶齐全，且每个类别都有默认类型', () {
      expect(kCategoryOrder.length, 13);
      for (final key in kCategoryOrder) {
        final def = kCategories[key]!;
        expect(def.types, isNotEmpty, reason: key);
        expect(def.quickType(), isNotNull, reason: key);
      }
    });

    test('时段类别与即时类别区分正确', () {
      expect(kCategories['sleep']!.span, isTrue);
      expect(kCategories['sun']!.span, isTrue);
      final milkDef = kCategories['milk']!;
      expect(milkDef.isSpanType(milkDef.byValue('母乳左')!), isTrue);
      expect(milkDef.isSpanType(milkDef.byValue('配方奶')!), isFalse);
      expect(kCategories['care']!.isSpanType(kCategories['care']!.types[1]), isTrue);
    });

    test('亲喂与瓶喂分桶记忆，互不串值', () {
      expect(lastUsedBucket('milk', kCategories['milk']!.types[0]), 'milk:breast');
      expect(lastUsedBucket('milk', kCategories['milk']!.types[3]), 'milk:bottle');
      expect(lastUsedBucket('diaper', kCategories['diaper']!.types[0]), 'diaper');
    });

    test('一次行为即一条记录：洗护与皮肤用药不再让用户填次数', () {
      final care = kCategories['care']!;
      for (final value in ['洗澡', '脐部护理', '剪指甲']) {
        final t = care.byValue(value)!;
        expect(t.hasQty, isFalse, reason: value);
        expect(t.unit, '次');
        expect(t.amount, 1);
      }
      // 抚触是时段，仍按时长记录。
      expect(care.isSpanType(care.byValue('抚触')!), isTrue);

      final topical = kCategories['med']!.byValue('皮肤用药')!;
      expect(topical.hasQty, isFalse);
      expect(topical.unit, '次');

      // 「常规补剂」只对补剂有意义，退热药 / 抗生素 / 皮肤用药不该出现。
      final med = kCategories['med']!;
      final toggle = med.toggle!;
      expect(toggle.visibleFor(med.byValue('维生素D')!), isTrue);
      expect(toggle.visibleFor(med.byValue('益生菌')!), isTrue);
      expect(toggle.visibleFor(med.byValue('退热药')!), isFalse);
      expect(toggle.visibleFor(med.byValue('皮肤用药')!), isFalse);
    });

    test('随手记是独立入口，不混进统计类别顺序', () {
      final journal = kCategories['journal']!;
      expect(journal.types, hasLength(1));
      expect(journal.types.single.kind, 'journal');
      expect(journal.types.single.hasQty, isFalse);
      expect(kCategoryOrder, isNot(contains('journal')));
    });
  });
}
