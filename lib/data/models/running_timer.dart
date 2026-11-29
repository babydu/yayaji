/// 一段进行中的时段计时。只记录开始时刻，时长由「现在 - started_at」现算，
/// 因此进程被杀、跨天、跨夜都不需要额外状态。
class RunningTimer {
  const RunningTimer({
    required this.id,
    required this.babyId,
    required this.category,
    required this.type,
    required this.startedAt,
    required this.createdAt,
    this.side = '',
    this.leftSec = 0,
    this.rightSec = 0,
    this.sideStartedAt,
  });

  final String id;
  final String babyId;

  /// 类别 key（sleep / milk / sun / care / 自定义类别…）。
  final String category;

  /// 类型 value（自然入睡 / 母乳左 / 户外 / 抚触…）。
  final String type;

  /// 开始时刻（毫秒时间戳）。
  final int startedAt;

  final int createdAt;

  /// 亲喂当前侧（'左' / '右'）；其它类别为空。
  final String side;

  /// 已经换下来的两侧累计秒数，不含当前这一段。
  final int leftSec;
  final int rightSec;

  /// 当前这一段从何时开始；为空时退回 [startedAt]。
  final int? sideStartedAt;

  DateTime get start => DateTime.fromMillisecondsSinceEpoch(startedAt);

  DateTime get segmentStart => DateTime.fromMillisecondsSinceEpoch(
    sideStartedAt ?? startedAt,
  );

  factory RunningTimer.fromRow(Map<String, Object?> row) => RunningTimer(
    id: (row['id'] as String?) ?? '',
    babyId: (row['baby_id'] as String?) ?? '',
    category: (row['category'] as String?) ?? '',
    type: (row['type'] as String?) ?? '',
    startedAt: (row['started_at'] as int?) ?? 0,
    createdAt: (row['created_at'] as int?) ?? 0,
    side: (row['side'] as String?) ?? '',
    leftSec: (row['left_sec'] as int?) ?? 0,
    rightSec: (row['right_sec'] as int?) ?? 0,
    sideStartedAt: row['side_started_at'] as int?,
  );

  Map<String, Object?> toRow() => {
    'id': id,
    'baby_id': babyId,
    'category': category,
    'type': type,
    'started_at': startedAt,
    'created_at': createdAt,
    'side': side,
    'left_sec': leftSec,
    'right_sec': rightSec,
    'side_started_at': sideStartedAt,
  };
}
