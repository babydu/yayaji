import 'package:sqflite/sqflite.dart';

import '../../core/time/day_window.dart';
import '../../l10n/tr.dart';
import '../models/entry.dart';

/// P1 种子数据：真实记录，不再有「隐藏基数」。
/// 今日概览、时间线、趋势全部由这些记录直接算出。
class SeedData {
  static const String babyId = 'baby-yaya';

  static const Map<String, String> defaultSettings = {
    'theme': 'light',
    'units': 'metric',
    'defaultOperator': '',
    'remindLeadMin': '10',
    'quietOn': '1',
    'quietStart': '22',
    'quietEnd': '6',
    'leadDays': '3',
    'leadHour': '20',
    'vaxOverdueDays': '14',
    'vaxNotify': '1',
    'quietHintOn': '0',
    'summaryOn': '1',
    'predictOn': '1',
    'weeklyOn': '1',
    'currentBabyId': babyId,
    'seeded': 'p1',
  };

  static Future<void> ensure(Database db, {DateTime? now}) async {
    final rows = await db.query(
      'settings',
      columns: ['value'],
      where: 'key = ?',
      whereArgs: ['seeded'],
      limit: 1,
    );
    if (rows.isNotEmpty) return;
    await apply(db, now: now ?? DateTime.now());
  }

  static Future<void> apply(Database db, {required DateTime now}) async {
    final nowMs = now.millisecondsSinceEpoch;
    final birth = now.subtract(const Duration(days: 42));
    final birthKey = calendarKey(birth);

    await db.transaction((txn) async {
      await txn.insert('babies', {
        'id': babyId,
        'name': '芽芽',
        'gender': '女宝',
        'birth': birthKey,
        'avatar_path': '',
        'color': '#b05630',
        'sort_order': 0,
        'created_at': nowMs,
        'updated_at': nowMs,
      });

      final settings = Map<String, String>.from(defaultSettings);
      for (final entry in settings.entries) {
        await txn.insert('settings', {'key': entry.key, 'value': entry.value});
      }

      final entries = _entries(now);
      for (final entry in entries) {
        await txn.insert('entries', entry.toMap());
        for (final attr in entry.attrs.entries) {
          await txn.insert('entry_attrs', {
            'entry_id': entry.id,
            'attr_key': attr.key,
            'attr_value': attr.value,
          });
        }
      }

      final milestones = [
        ('ms-1', tr('俯卧抬头 45°'), 1, _dateOffset(now, -14)),
        ('ms-2', tr('追视红球'), 1, _dateOffset(now, -7)),
        ('ms-3', tr('逗笑出声'), 0, ''),
      ];
      for (final m in milestones) {
        await txn.insert('milestones', {
          'id': m.$1,
          'baby_id': babyId,
          'name': m.$2,
          'done': m.$3,
          'date': m.$4,
          'note': '',
          'created_at': nowMs,
          'updated_at': nowMs,
        });
      }

      for (final member in [
        ('fam-1', '妈妈', '主带', 58, 0),
        ('fam-2', '爸爸', '夜班', 27, 1),
      ]) {
        await txn.insert('family_members', {
          'id': member.$1,
          'name': member.$2,
          'role': member.$3,
          'share': member.$4,
          'sort_order': member.$5,
          'created_at': nowMs,
        });
      }

      for (final last in [
        ('milk', '配方奶', 120.0, 'ml'),
        ('water', '白开水', 30.0, 'ml'),
        ('diaper', '尿尿', 0.0, ''),
        ('sun', '户外', 15.0, '分'),
        ('temp', '腋温', 36.8, '°C'),
      ]) {
        await txn.insert('last_used', {
          'baby_id': babyId,
          'category': last.$1,
          'type': last.$2,
          'amount': last.$3,
          'unit': last.$4,
          'updated_at': nowMs,
        });
      }
    });
  }

  static List<Entry> _entries(DateTime now) {
    final list = <Entry>[];
    var seq = 0;

    Entry add({
      required String category,
      required String type,
      String typeKind = '',
      double amount = 0,
      String unit = '',
      DateTime? ts,
      DateTime? start,
      DateTime? end,
      String operator = '妈妈',
      String note = '',
      Map<String, String> attrs = const {},
      double? height,
      double? weight,
      double? head,
      String vaxName = '',
      bool routine = false,
      String idPrefix = 'seed',
    }) {
      final startTs = start?.millisecondsSinceEpoch;
      final endTs = end?.millisecondsSinceEpoch;
      final stamp = ts ?? end ?? start;
      if (stamp == null) {
        throw ArgumentError('记录 $category 缺少时间');
      }
      final entry = Entry(
        id: '$idPrefix-${++seq}',
        babyId: babyId,
        category: category,
        type: type,
        typeKind: typeKind,
        amount: amount,
        unit: unit,
        ts: stamp.millisecondsSinceEpoch,
        dayKey: parentingDayKey(stamp),
        startTs: startTs,
        endTs: endTs,
        durationMin: startTs != null && endTs != null
            ? (endTs - startTs) ~/ 60000
            : null,
        heightCm: height,
        weightKg: weight,
        headCm: head,
        vaxName: vaxName,
        routine: routine,
        note: note,
        operator: operator,
        createdAt: now.millisecondsSinceEpoch,
        updatedAt: now.millisecondsSinceEpoch,
        attrs: attrs,
      );
      list.add(entry);
      return entry;
    }

    DateTime ago(int minutes) => now.subtract(Duration(minutes: minutes));

    // ── 今天：真实发生的记录（相对当前时刻） ──────────────────
    add(
      category: 'sleep',
      type: '自然入睡',
      typeKind: 'asleep',
      amount: 400,
      unit: '分',
      start: ago(920),
      end: ago(520),
      attrs: const {'自主接觉': '自主接觉'},
    );
    add(
      category: 'sleep',
      type: '抱睡',
      typeKind: 'asleep',
      amount: 90,
      unit: '分',
      start: ago(400),
      end: ago(310),
      attrs: const {'需哄睡': '需哄睡'},
    );
    add(
      category: 'milk',
      type: '母乳左',
      typeKind: 'breast',
      amount: 20,
      unit: '分',
      ts: ago(330),
      note: tr('吃到一半睡着了'),
    );
    add(category: 'diaper', type: '尿尿', typeKind: 'pee', ts: ago(300),
        attrs: const {'清亮': '清亮'}, operator: '爸爸');
    add(
      category: 'milk',
      type: '配方奶',
      typeKind: 'bottle',
      amount: 100,
      unit: 'ml',
      ts: ago(240),
    );
    add(category: 'diaper', type: '拉屎', typeKind: 'poop', ts: ago(200),
        attrs: const {'糊状': '糊状'});
    add(
      category: 'sun',
      type: '户外',
      typeKind: 'outdoor',
      amount: 15,
      unit: '分',
      start: ago(165),
      end: ago(150),
      note: tr('已戴遮阳帽'),
      attrs: const {'晴': '晴'},
    );
    add(
      category: 'milk',
      type: '配方奶',
      typeKind: 'bottle',
      amount: 120,
      unit: 'ml',
      ts: ago(77),
    );
    add(category: 'water', type: '白开水', typeKind: 'water', amount: 30,
        unit: 'ml', ts: ago(96), operator: '爸爸');
    add(
      category: 'sleep',
      type: '自然入睡',
      typeKind: 'asleep',
      amount: 45,
      unit: '分',
      start: ago(132),
      end: ago(87),
      attrs: const {'自主接觉': '自主接觉'},
    );
    add(
      category: 'diaper',
      type: '尿尿',
      typeKind: 'pee',
      ts: ago(52),
      attrs: const {'淡黄': '淡黄'},
      operator: '爸爸',
    );
    add(
      category: 'milk',
      type: '母乳右',
      typeKind: 'breast',
      amount: 18,
      unit: '分',
      ts: ago(18),
    );
    add(category: 'med', type: '维生素D', typeKind: 'supplement', amount: 400,
        unit: 'IU', ts: ago(400), routine: true);
    add(category: 'care', type: '洗澡', typeKind: 'bath', amount: 1,
        unit: '次', ts: ago(430));
    add(
      category: 'temp',
      type: '腋温',
      typeKind: 'axillary',
      amount: 36.8,
      unit: '°C',
      ts: ago(35),
    );
    add(
      category: 'measure',
      type: '身高体重头围',
      typeKind: 'body',
      amount: 53.8,
      unit: 'cm',
      ts: ago(28),
      height: 53.8,
      weight: 4.3,
      head: 37.2,
    );

    // ── 过去 6 个育儿日：每天固定作息，供趋势使用 ─────────────
    for (var d = 1; d <= 6; d++) {
      final day = DateTime(now.year, now.month, now.day - d);
      DateTime at(int hour, int minute) =>
          DateTime(day.year, day.month, day.day, hour, minute);

      add(
        category: 'sleep',
        type: '自然入睡',
        typeKind: 'asleep',
        amount: 540,
        unit: '分',
        start: at(21, 30).subtract(const Duration(days: 1)),
        end: at(6, 30),
        idPrefix: 'hist$d',
      );
      add(
        category: 'sleep',
        type: '抱睡',
        typeKind: 'asleep',
        amount: 90,
        unit: '分',
        start: at(13, 0),
        end: at(14, 30),
        idPrefix: 'hist$d',
      );
      for (final feed in [
        (8, 10, 120.0),
        (11, 40, 110.0),
        (15, 20, 120.0),
        (18, 50, 130.0),
        (22, 10, 110.0),
      ]) {
        add(
          category: 'milk',
          type: '配方奶',
          typeKind: 'bottle',
          amount: feed.$3,
          unit: 'ml',
          ts: at(feed.$1, feed.$2),
          idPrefix: 'hist$d',
        );
      }
      add(
        category: 'milk',
        type: '母乳左',
        typeKind: 'breast',
        amount: 16,
        unit: '分',
        ts: at(6, 45),
        idPrefix: 'hist$d',
      );
      for (final diaper in [
        (9, 0, '淡黄'),
        (12, 30, '清亮'),
        (16, 10, '淡黄'),
        (19, 30, '清亮'),
        (23, 0, '淡黄'),
      ]) {
        add(
          category: 'diaper',
          type: '尿尿',
          typeKind: 'pee',
          ts: at(diaper.$1, diaper.$2),
          attrs: {diaper.$3: diaper.$3},
          idPrefix: 'hist$d',
        );
      }
      add(
        category: 'water',
        type: '白开水',
        typeKind: 'water',
        amount: 40,
        unit: 'ml',
        ts: at(14, 40),
        idPrefix: 'hist$d',
      );
    }

    // ── 历史测量与疫苗 ─────────────────────────────────────────
    final measure21 = DateTime(now.year, now.month, now.day - 21, 10, 0);
    add(
      category: 'measure',
      type: '身高体重头围',
      typeKind: 'body',
      amount: 52.1,
      unit: 'cm',
      ts: measure21,
      height: 52.1,
      weight: 3.8,
      head: 36.1,
      idPrefix: 'histm',
    );
    final measure42 = DateTime(now.year, now.month, now.day - 42, 10, 0);
    add(
      category: 'measure',
      type: '身高体重头围',
      typeKind: 'body',
      amount: 49.6,
      unit: 'cm',
      ts: measure42,
      height: 49.6,
      weight: 3.2,
      head: 34.6,
      idPrefix: 'histm',
    );
    add(
      category: 'vax',
      type: '已接种',
      typeKind: 'done',
      ts: measure42,
      vaxName: '卡介苗',
      idPrefix: 'histv',
    );
    add(
      category: 'vax',
      type: '已接种',
      typeKind: 'done',
      ts: measure42,
      vaxName: '乙肝疫苗',
      idPrefix: 'histv',
    );
    final nextVax = DateTime(now.year, now.month, now.day + 7, 10, 0);
    add(
      category: 'vax',
      type: '已预约',
      typeKind: 'booked',
      ts: nextVax,
      vaxName: '脊灰灭活',
      idPrefix: 'histv',
    );

    return list;
  }

  static String _dateOffset(DateTime now, int days) =>
      calendarKey(DateTime(now.year, now.month, now.day + days));
}
