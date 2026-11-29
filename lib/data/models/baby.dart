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
    this.avatarPath = '',
    this.color = '',
    this.sortOrder = 0,
  });

  final String id;
  final String name;
  final String gender;

  /// 出生日期 yyyy-MM-dd；空串表示未填写。
  final String birth;
  final String avatarPath;
  final String color;
  final int sortOrder;

  factory Baby.fromMap(Map<String, Object?> row) => Baby(
        id: row['id'] as String,
        name: row['name'] as String,
        gender: (row['gender'] as String?) ?? '女宝',
        birth: (row['birth'] as String?) ?? '',
        avatarPath: (row['avatar_path'] as String?) ?? '',
        color: (row['color'] as String?) ?? '',
        sortOrder: (row['sort_order'] as int?) ?? 0,
      );

  Map<String, Object?> toMap() => {
        'id': id,
        'name': name,
        'gender': gender,
        'birth': birth,
        'avatar_path': avatarPath,
        'color': color,
        'sort_order': sortOrder,
      };
}
