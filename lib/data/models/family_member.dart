/// 家庭成员：记录人 chips 的唯一来源（与 Web 版 family_members 对齐）。
class FamilyMember {
  const FamilyMember({
    required this.id,
    required this.name,
    this.role = '',
    this.share = 0,
    this.sortOrder = 0,
  });

  final String id;
  final String name;
  final String role;

  /// 旧版是「承担比例」，当前只存不参与统计。
  final int share;
  final int sortOrder;

  factory FamilyMember.fromMap(Map<String, Object?> row) => FamilyMember(
        id: row['id'] as String,
        name: (row['name'] as String?) ?? '',
        role: (row['role'] as String?) ?? '',
        share: (row['share'] as int?) ?? 0,
        sortOrder: (row['sort_order'] as int?) ?? 0,
      );

  Map<String, Object?> toMap() => {
        'id': id,
        'name': name,
        'role': role,
        'share': share,
        'sort_order': sortOrder,
      };
}
