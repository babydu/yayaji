/// 新建宝宝按顺序取色，与 Web 版 BABY_COLORS 一致。
const List<String> kBabyColors = [
  '#b05630',
  '#2b6b74',
  '#8a6d1c',
  '#5b6340',
  '#8f3b45',
  '#4a6b62',
];

class Baby {
  const Baby({
    required this.id,
    required this.name,
    required this.gender,
    required this.birth,
    this.dueDate = '',
    this.avatarPath = '',
    this.color = '',
    this.sortOrder = 0,
  });

  final String id;
  final String name;
  final String gender;

  /// 出生日期 yyyy-MM-dd；空串表示未填写。
  final String birth;

  /// 预产期 yyyy-MM-dd；空串表示足月或未填。晚于出生日期时按早产处理，
  /// 成长页可用矫正月龄。只作参考，不构成医学结论。
  final String dueDate;
  final String avatarPath;
  final String color;
  final int sortOrder;

  factory Baby.fromMap(Map<String, Object?> row) => Baby(
        id: row['id'] as String,
        name: row['name'] as String,
        gender: (row['gender'] as String?) ?? '女宝',
        birth: (row['birth'] as String?) ?? '',
        dueDate: (row['due_date'] as String?) ?? '',
        avatarPath: (row['avatar_path'] as String?) ?? '',
        color: (row['color'] as String?) ?? '',
        sortOrder: (row['sort_order'] as int?) ?? 0,
      );

  Map<String, Object?> toMap() => {
        'id': id,
        'name': name,
        'gender': gender,
        'birth': birth,
        'due_date': dueDate,
        'avatar_path': avatarPath,
        'color': color,
        'sort_order': sortOrder,
      };
}
