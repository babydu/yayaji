import 'package:flutter/foundation.dart';

/// 一条记录。字段与 Web 版 store.js v5 的 entries 对齐；
/// 时段记录（睡眠/亲喂/日晒/抚触）以结束时刻 ts 归属育儿日。
@immutable
class Entry {
  const Entry({
    required this.id,
    required this.babyId,
    required this.category,
    required this.ts,
    required this.dayKey,
    this.customCategoryId = '',
    this.type = '',
    this.typeKind = '',
    this.amount = 0,
    this.unit = '',
    this.startTs,
    this.endTs,
    this.durationMin,
    this.side = '',
    this.leftSec = 0,
    this.rightSec = 0,
    this.heightCm,
    this.weightKg,
    this.headCm,
    this.vaxName = '',
    this.doseNo,
    this.clinic = '',
    this.batch = '',
    this.medName = '',
    this.visitDiagnosis = '',
    this.visitAdvice = '',
    this.followUp = '',
    this.routine = false,
    this.note = '',
    this.operator = '',
    required this.createdAt,
    required this.updatedAt,
    this.attrs = const <String, String>{},
  });

  final String id;
  final String babyId;

  /// milk / diaper / water / sun / sleep / vax / temp / measure / med / care / custom
  final String category;
  final String customCategoryId;

  /// 展示用类型名，如「母乳右」「配方奶」
  final String type;

  /// 语义类型，如 breast / bottle / solid / pee / poop / asleep …
  final String typeKind;
  final double amount;
  final String unit;

  /// 绝对时间戳（毫秒）。时段记录为结束时刻。
  final int ts;
  final String dayKey;

  final int? startTs;
  final int? endTs;
  final int? durationMin;

  final String side;
  final int leftSec;
  final int rightSec;

  final double? heightCm;
  final double? weightKg;
  final double? headCm;

  final String vaxName;
  final int? doseNo;
  final String clinic;
  final String batch;

  final String medName;
  final bool routine;

  /// 就诊：诊断与医嘱；复诊日期为 dayKey 字符串，空表示未安排。
  final String visitDiagnosis;
  final String visitAdvice;
  final String followUp;

  final String note;
  final String operator;
  final int createdAt;
  final int updatedAt;

  /// entry_attrs 附属键值。与旧版一致：key 是选项文本（如 {糊状: 糊状}、
  /// {淡黄: 淡黄}），不是属性名，因此多选属性可以并存多个键。
  final Map<String, String> attrs;

  DateTime get dateTime => DateTime.fromMillisecondsSinceEpoch(ts);

  bool get isSpan => startTs != null && endTs != null;

  factory Entry.fromMap(Map<String, Object?> row,
      {Map<String, String> attrs = const {}}) {
    return Entry(
      id: row['id'] as String,
      babyId: row['baby_id'] as String,
      category: row['category'] as String,
      customCategoryId: (row['custom_category_id'] as String?) ?? '',
      type: (row['type'] as String?) ?? '',
      typeKind: (row['type_kind'] as String?) ?? '',
      amount: ((row['amount'] as num?) ?? 0).toDouble(),
      unit: (row['unit'] as String?) ?? '',
      ts: (row['ts'] as int?) ?? 0,
      dayKey: (row['day_key'] as String?) ?? '',
      startTs: row['start_ts'] as int?,
      endTs: row['end_ts'] as int?,
      durationMin: row['duration_min'] as int?,
      side: (row['side'] as String?) ?? '',
      leftSec: (row['left_sec'] as int?) ?? 0,
      rightSec: (row['right_sec'] as int?) ?? 0,
      heightCm: (row['height_cm'] as num?)?.toDouble(),
      weightKg: (row['weight_kg'] as num?)?.toDouble(),
      headCm: (row['head_cm'] as num?)?.toDouble(),
      vaxName: (row['vax_name'] as String?) ?? '',
      doseNo: row['dose_no'] as int?,
      clinic: (row['clinic'] as String?) ?? '',
      batch: (row['batch'] as String?) ?? '',
      medName: (row['med_name'] as String?) ?? '',
      visitDiagnosis: (row['visit_diagnosis'] as String?) ?? '',
      visitAdvice: (row['visit_advice'] as String?) ?? '',
      followUp: (row['follow_up'] as String?) ?? '',
      routine: ((row['routine'] as int?) ?? 0) == 1,
      note: (row['note'] as String?) ?? '',
      operator: (row['operator'] as String?) ?? '',
      createdAt: (row['created_at'] as int?) ?? 0,
      updatedAt: (row['updated_at'] as int?) ?? 0,
      attrs: attrs,
    );
  }

  Map<String, Object?> toMap() => {
        'id': id,
        'baby_id': babyId,
        'category': category,
        'custom_category_id': customCategoryId,
        'type': type,
        'type_kind': typeKind,
        'amount': amount,
        'unit': unit,
        'ts': ts,
        'day_key': dayKey,
        'start_ts': startTs,
        'end_ts': endTs,
        'duration_min': durationMin,
        'side': side,
        'left_sec': leftSec,
        'right_sec': rightSec,
        'height_cm': heightCm,
        'weight_kg': weightKg,
        'head_cm': headCm,
        'vax_name': vaxName,
        'dose_no': doseNo,
        'clinic': clinic,
        'batch': batch,
        'med_name': medName,
        'visit_diagnosis': visitDiagnosis,
        'visit_advice': visitAdvice,
        'follow_up': followUp,
        'routine': routine ? 1 : 0,
        'note': note,
        'operator': operator,
        'created_at': createdAt,
        'updated_at': updatedAt,
      };

  Entry withAttrs(Map<String, String> value) => Entry(
        id: id,
        babyId: babyId,
        category: category,
        customCategoryId: customCategoryId,
        type: type,
        typeKind: typeKind,
        amount: amount,
        unit: unit,
        ts: ts,
        dayKey: dayKey,
        startTs: startTs,
        endTs: endTs,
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
        visitDiagnosis: visitDiagnosis,
        visitAdvice: visitAdvice,
        followUp: followUp,
        routine: routine,
        note: note,
        operator: operator,
        createdAt: createdAt,
        updatedAt: updatedAt,
        attrs: value,
      );
}
