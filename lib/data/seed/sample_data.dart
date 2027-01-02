import 'dart:typed_data';

import 'package:image/image.dart' as img;
import 'package:sqflite/sqflite.dart';

import '../../core/time/day_window.dart';
import '../../l10n/tr.dart';
import '../attachment/attachment_store.dart';
import '../dao/attachment_dao.dart';
import '../dao/custom_category_dao.dart';
import '../dao/entry_dao.dart';
import '../dao/milestone_dao.dart';
import '../models/attachment.dart';
import '../models/custom_category.dart';
import '../models/entry.dart';
import '../models/milestone.dart';

/// 示例数据：覆盖全部类别与统计口径，供首次启动体验。
///
/// 所有记录 id 以 [prefix] 开头，里程碑与自定义类别同样带前缀，
/// 「清除示例数据」按前缀即可干净删除，不和真实记录混在一起。
class SampleData {
  const SampleData._();

  static const String prefix = 'sample-';
  static const String customCategoryId = 'sample-cc-burp';

  /// 往后 45 天（含今天）铺数据，7 天 / 30 天 / 本月 / 上周区间都有内容。
  static const int spanDays = 45;

  static Future<int> apply(
    Database db, {
    required DateTime now,
    required String babyId,
    AttachmentStore? store,
    String operator = '妈妈',
    bool insertCustomCategory = true,
  }) async {
    final gen = now.millisecondsSinceEpoch;
    var seq = 0;
    String nextId() => '$prefix$gen-${seq++}';

    final entries = <Entry>[];

    Entry add({
      required String category,
      required DateTime at,
      String type = '',
      String typeKind = '',
      double amount = 0,
      String unit = '',
      DateTime? start,
      DateTime? end,
      int? durationMin,
      String side = '',
      int leftSec = 0,
      int rightSec = 0,
      double? heightCm,
      double? weightKg,
      double? headCm,
      String vaxName = '',
      int? doseNo,
      String clinic = '',
      String batch = '',
      String medName = '',
      bool routine = false,
      String note = '',
      String customId = '',
      Map<String, String> attrs = const <String, String>{},
    }) {
      final ts = at.millisecondsSinceEpoch;
      final entry = Entry(
        id: nextId(),
        babyId: babyId,
        category: category,
        customCategoryId: customId,
        type: type,
        typeKind: typeKind,
        amount: amount,
        unit: unit,
        ts: ts,
        dayKey: parentingDayKey(at),
        startTs: start?.millisecondsSinceEpoch,
        endTs: end?.millisecondsSinceEpoch,
        durationMin: durationMin,
        side: side,
        leftSec: leftSec,
        rightSec: rightSec,
        heightCm: heightCm,
        weightKg: weightKg,
        headCm: headCm,
        vaxName: vaxName,
        doseNo: doseNo,
        clinic: clinic,
        batch: batch,
        medName: medName,
        routine: routine,
        note: note,
        operator: operator,
        createdAt: ts,
        updatedAt: ts,
        attrs: attrs,
      );
      entries.add(entry);
      return entry;
    }

    final nowMs = now.millisecondsSinceEpoch;
    if (insertCustomCategory) {
      await CustomCategoryDao(db).insert(
        CustomCategory(
          id: customCategoryId,
          label: tr('拍嗝'),
          icon: '🫧',
          color: 'milk',
          measure: 'count',
          unit: '次',
          amount: 1,
          step: 1,
          minValue: 0,
          maxValue: 5,
          decimals: 0,
          span: false,
          home: false,
          sortOrder: 90,
          presets: const [1, 2, 3],
          createdAt: nowMs,
          updatedAt: nowMs,
        ),
      );
    }

    const brands = ['爱他美', '美素佳儿', '飞鹤', 'A2'];
    const solids = [
      ['米粉'],
      ['南瓜泥', '鸡蛋'],
      ['胡萝卜泥'],
      ['面条', '鸡肉'],
      ['牛油果', '香蕉'],
      ['粥', '猪肉'],
    ];
    const diaperKinds = [
      ('pee', '尿尿'),
      ('poop', '拉屎'),
      ('mixed', '混合'),
      ('dry', '干爽'),
    ];

    final baseDay = DateTime(now.year, now.month, now.day);

    for (var d = spanDays; d >= 0; d--) {
      final day = baseDay.subtract(Duration(days: d));
      final wobble = (d * 37) % 23;
      DateTime at(int h, int m) => DateTime(day.year, day.month, day.day, h, m);

      // 夜间睡眠：从昨晚 22 点后到今早 6 点半左右。
      final nightStart =
          DateTime(day.year, day.month, day.day - 1, 21, 40 + wobble % 50);
      final nightEnd = at(6, 10 + wobble % 40);
      final nightMin = nightEnd.difference(nightStart).inMinutes;
      add(
        category: 'sleep',
        at: nightEnd,
        type: '夜间睡眠',
        typeKind: 'asleep',
        amount: nightMin.toDouble(),
        unit: '分',
        start: nightStart,
        end: nightEnd,
        durationMin: nightMin,
      );

      // 夜醒：每 4 天一次，短时段。
      if (d % 4 == 1) {
        final wakeStart = at(2, 10 + wobble % 40);
        final wakeEnd = wakeStart.add(Duration(minutes: 15 + wobble % 15));
        final min = wakeEnd.difference(wakeStart).inMinutes;
        add(
          category: 'sleep',
          at: wakeEnd,
          type: '夜醒',
          typeKind: 'wake',
          amount: min.toDouble(),
          unit: '分',
          start: wakeStart,
          end: wakeEnd,
          durationMin: min,
          note: tr('抱起来拍了一会儿又睡了'),
        );
      }

      // 午睡。
      final napStart = at(12, 25 + wobble % 35);
      final napEnd = napStart.add(Duration(minutes: 65 + wobble % 55));
      add(
        category: 'sleep',
        at: napEnd,
        type: '白天小睡',
        typeKind: 'asleep',
        amount: napEnd.difference(napStart).inMinutes.toDouble(),
        unit: '分',
        start: napStart,
        end: napEnd,
        durationMin: napEnd.difference(napStart).inMinutes,
      );

      // 傍晚小睡，隔天一次。
      if (d % 2 == 0) {
        final duskStart = at(16, 40 + wobble % 20);
        final duskEnd = duskStart.add(const Duration(minutes: 35));
        add(
          category: 'sleep',
          at: duskEnd,
          type: '白天小睡',
          typeKind: 'asleep',
          amount: 35,
          unit: '分',
          start: duskStart,
          end: duskEnd,
          durationMin: 35,
        );
      }

      // 瓶喂：一天 4 次，其中两条带品牌与段位。
      final bottleTimes = [at(7, 20 + wobble % 30), at(11, 5), at(15, 20), at(19, 30)];
      for (var i = 0; i < bottleTimes.length; i++) {
        final brand = brands[(d + i) % brands.length];
        add(
          category: 'milk',
          at: bottleTimes[i],
          type: '配方奶',
          typeKind: 'bottle',
          amount: 150 + ((d * 7 + i * 13) % 60).toDouble(),
          unit: 'ml',
          attrs: i < 2
              ? {'配方奶': '配方奶', brand: brand, '2 段': '2 段'}
              : {'配方奶': '配方奶'},
        );
      }

      // 亲喂：早晚各一次。
      add(
        category: 'milk',
        at: at(9, 10 + wobble % 20),
        type: '母乳左',
        typeKind: 'breast',
        amount: 16 + wobble % 8,
        unit: '分',
        side: 'left',
      );
      add(
        category: 'milk',
        at: at(17, 5),
        type: '母乳右',
        typeKind: 'breast',
        amount: 14 + wobble % 6,
        unit: '分',
        side: 'right',
      );

      // 吸奶：最近 25 天每天一次，让背奶妈妈一眼看到「吸出量」卡片。
      if (d <= 24) {
        add(
          category: 'pump',
          at: at(10, 35 + wobble % 20),
          type: '吸奶双侧',
          typeKind: 'pump',
          amount: 105 + ((d * 9) % 50).toDouble(),
          unit: 'ml',
          note: d % 6 == 0 ? tr('背奶存了一袋') : '',
        );
      }

      // 辅食：最近 33 天（8 个月宝宝）每天一到两餐，一餐多选。
      if (d <= 32) {
        final foods = solids[d % solids.length];
        add(
          category: 'milk',
          at: at(12, 0),
          type: '辅食',
          typeKind: 'solid',
          amount: 60 + ((d * 11) % 50).toDouble(),
          unit: 'g',
          attrs: {for (final f in foods) f: f},
        );
        if (d % 3 == 0) {
          add(
            category: 'milk',
            at: at(18, 5),
            type: '辅食',
            typeKind: 'solid',
            amount: 45 + ((d * 5) % 30).toDouble(),
            unit: 'g',
            attrs: const {'米粉': '米粉', '苹果': '苹果'},
          );
        }
      }

      // 尿裤：一天 5 片，四种类型轮换。
      final diaperTimes = [at(6, 50), at(10, 20), at(13, 40), at(17, 30), at(21, 10)];
      for (var i = 0; i < diaperTimes.length; i++) {
        final kind = diaperKinds[(d + i) % diaperKinds.length];
        add(
          category: 'diaper',
          at: diaperTimes[i],
          type: kind.$2,
          typeKind: kind.$1,
          amount: 1,
          unit: '次',
        );
      }

      // 喝水。
      add(
        category: 'water',
        at: at(10, 50),
        type: '白开水',
        typeKind: 'plain',
        amount: 50 + wobble % 30,
        unit: 'ml',
      );
      add(
        category: 'water',
        at: at(16, 10),
        type: '白开水',
        typeKind: 'plain',
        amount: 40 + wobble % 25,
        unit: 'ml',
      );

      // 日晒：户外 20–40 分钟。
      final sunStart = at(9, 30 + wobble % 20);
      final sunEnd = sunStart.add(Duration(minutes: 20 + wobble % 20));
      add(
        category: 'sun',
        at: sunEnd,
        type: '户外',
        typeKind: 'outdoor',
        amount: sunEnd.difference(sunStart).inMinutes.toDouble(),
        unit: '分',
        start: sunStart,
        end: sunEnd,
        durationMin: sunEnd.difference(sunStart).inMinutes,
      );

      // 体温：每天一次；第 9 天有一次发热并用药。
      if (d == 9) {
        add(
          category: 'temp',
          at: at(15, 20),
          type: '腋温',
          typeKind: 'axillary',
          amount: 38.4,
          unit: '°C',
          attrs: const {'稍蔫': '稍蔫', '流涕': '流涕'},
          note: tr('打完疫苗第二天，精神一般'),
        );
        add(
          category: 'med',
          at: at(15, 40),
          type: '退热药',
          typeKind: 'medicine',
          amount: 4,
          unit: 'ml',
          medName: '布洛芬混悬液',
          note: tr('按体重给的剂量'),
        );
      } else {
        add(
          category: 'temp',
          at: at(19, 50),
          type: '腋温',
          typeKind: 'axillary',
          amount: 36.5 + (wobble % 6) / 10,
          unit: '°C',
          attrs: const {'精神好': '精神好'},
        );
      }

      // 常规补剂：维生素 D 每天 400 IU。
      add(
        category: 'med',
        at: at(8, 10),
        type: '维生素D',
        typeKind: 'supplement',
        amount: 400,
        unit: 'IU',
        routine: true,
      );

      // 洗护：洗澡每天，抚触隔两天。
      add(
        category: 'care',
        at: at(19, 40),
        type: '洗澡',
        typeKind: 'bath',
        amount: 1,
        unit: '次',
        attrs: const {'正常': '正常'},
      );
      if (d % 3 == 0) {
        add(
          category: 'care',
          at: at(20, 5),
          type: '抚触',
          typeKind: 'touch',
          amount: 12,
          unit: '分',
          start: at(20, 5),
          end: at(20, 17),
          durationMin: 12,
        );
      }

      // 自定义类别：拍嗝。
      if (d % 2 == 1) {
        add(
          category: 'custom',
          at: at(7, 55),
          type: tr('拍嗝'),
          typeKind: 'custom',
          amount: 1,
          unit: '次',
          customId: customCategoryId,
        );
      }

      // 测量：每周一次。
      if (d % 7 == 0) {
        add(
          category: 'measure',
          at: at(10, 0),
          type: '身高体重头围',
          typeKind: 'body',
          heightCm: 68.5 + (spanDays - d) / 40,
          weightKg: 8.1 + (spanDays - d) / 90,
          headCm: 43.2 + (spanDays - d) / 120,
          attrs: const {'上午': '上午'},
        );
      }
    }

    // 疫苗：两针已接种，一针已预约。
    add(
      category: 'vax',
      at: baseDay.subtract(const Duration(days: 34)).add(const Duration(hours: 10)),
      type: '已接种',
      typeKind: 'done',
      amount: 1,
      unit: '剂',
      vaxName: '脊灰灭活',
      doseNo: 3,
      clinic: '社区预防接种门诊',
      batch: 'A20260812',
      attrs: const {'左上臂': '左上臂', '低热': '低热'},
    );
    add(
      category: 'vax',
      at: baseDay.subtract(const Duration(days: 12)).add(const Duration(hours: 10)),
      type: '已接种',
      typeKind: 'done',
      amount: 1,
      unit: '剂',
      vaxName: '百白破',
      doseNo: 2,
      clinic: '社区预防接种门诊',
      batch: 'B20260903',
      attrs: const {'右大腿': '右大腿'},
    );
    add(
      category: 'vax',
      at: baseDay.add(const Duration(days: 6, hours: 9)),
      type: '已预约',
      typeKind: 'booked',
      amount: 1,
      unit: '剂',
      vaxName: '麻腮风',
      doseNo: 1,
      clinic: '社区预防接种门诊',
    );

    // 出牙：下面两颗门牙。
    add(
      category: 'tooth',
      at: baseDay.subtract(const Duration(days: 21)).add(const Duration(hours: 9)),
      type: '乳牙',
      typeKind: 'tooth',
      amount: 1,
      unit: '颗',
      attrs: const {
        '下颌左中切牙': '下颌左中切牙',
        '流口水': '流口水',
      },
    );
    add(
      category: 'tooth',
      at: baseDay.subtract(const Duration(days: 6)).add(const Duration(hours: 9)),
      type: '乳牙',
      typeKind: 'tooth',
      amount: 1,
      unit: '颗',
      attrs: const {
        '下颌右中切牙': '下颌右中切牙',
        '爱咬东西': '爱咬东西',
        '睡眠变差': '睡眠变差',
      },
    );

    await EntryDao(db).insertAll(entries);

    // 里程碑。
    final milestoneDao = MilestoneDao(db);
    final milestones = [
      (tr('俯卧抬头 45°'), baseDay.subtract(const Duration(days: 160))),
      (tr('追视红球'), baseDay.subtract(const Duration(days: 140))),
      (tr('逗笑出声'), baseDay.subtract(const Duration(days: 120))),
      (tr('翻身'), baseDay.subtract(const Duration(days: 80))),
      (tr('独坐'), baseDay.subtract(const Duration(days: 18))),
      (tr('匍匐爬'), baseDay.subtract(const Duration(days: 4))),
    ];
    for (var i = 0; i < milestones.length; i++) {
      await milestoneDao.upsert(
        Milestone(
          id: '${prefix}ms-$gen-$i',
          babyId: babyId,
          name: milestones[i].$1,
          done: true,
          date: calendarKey(milestones[i].$2),
        ),
      );
    }

    // 附件照片：挑两条真实存在的记录各挂一张。
    if (store != null) {
      try {
        final careEntry = entries.firstWhere(
          (e) => e.category == 'care' && e.type == '洗澡',
        );
        final measureEntry = entries.lastWhere(
          (e) => e.category == 'measure',
        );
        final photoA = await store.putPhoto(
          bytes: _photoBytes(0),
          babyId: babyId,
          entryId: careEntry.id,
          width: 480,
          height: 360,
          now: now.subtract(const Duration(minutes: 32)),
        );
        final photoB = await store.putPhoto(
          bytes: _photoBytes(1),
          babyId: babyId,
          entryId: measureEntry.id,
          width: 480,
          height: 360,
          now: now.subtract(const Duration(minutes: 31)),
        );
        await AttachmentDao(db).insertAll(<Attachment>[photoA, photoB]);
      } catch (_) {
        // 测试或受限环境没有可写目录时跳过照片，不影响其余示例数据。
      }
    }

    return entries.length;
  }

  /// 示例头像：柔和渐变加一颗小圆点，避免使用任何外部图片资源。
  static Uint8List avatarBytes() {
    const size = 256;
    final image = img.Image(width: size, height: size);
    for (var y = 0; y < size; y++) {
      for (var x = 0; x < size; x++) {
        final t = (x + y) / (2 * size);
        image.setPixelRgba(
          x,
          y,
          (233 + 18 * t).round(),
          (214 - 28 * t).round(),
          (183 - 40 * t).round(),
          255,
        );
      }
    }
    img.fillCircle(
      image,
      x: 128,
      y: 150,
      radius: 62,
      color: img.ColorRgba8(255, 253, 249, 235),
    );
    img.fillCircle(
      image,
      x: 104,
      y: 136,
      radius: 7,
      color: img.ColorRgba8(78, 31, 12, 255),
    );
    img.fillCircle(
      image,
      x: 152,
      y: 136,
      radius: 7,
      color: img.ColorRgba8(78, 31, 12, 255),
    );
    return Uint8List.fromList(img.encodeJpg(image, quality: 88));
  }

  static Uint8List _photoBytes(int variant) {
    const w = 480;
    const h = 360;
    final image = img.Image(width: w, height: h);
    final warm = variant == 0;
    for (var y = 0; y < h; y++) {
      for (var x = 0; x < w; x++) {
        final v = (x / w + y / h) / 2;
        image.setPixelRgba(
          x,
          y,
          warm ? (246 - 26 * v).round() : (232 - 18 * v).round(),
          warm ? (228 - 30 * v).round() : (238 - 24 * v).round(),
          warm ? (208 - 34 * v).round() : (232 - 28 * v).round(),
          255,
        );
      }
    }
    img.fillCircle(
      image,
      x: warm ? 150 : 330,
      y: 150,
      radius: 86,
      color: img.ColorRgba8(255, 252, 246, 210),
    );
    img.fillCircle(
      image,
      x: warm ? 345 : 140,
      y: 268,
      radius: 54,
      color: img.ColorRgba8(176, 86, 48, 175),
    );
    return Uint8List.fromList(img.encodeJpg(image, quality: 84));
  }
}
