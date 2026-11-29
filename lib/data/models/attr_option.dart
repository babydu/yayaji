/// 一条自定义属性选项。内置选项留在代码里，只有用户新增的才落库。
class AttrOption {
  const AttrOption({
    required this.categoryKey,
    required this.attrId,
    required this.value,
    this.sortOrder = 0,
    this.deleted = false,
    this.createdAt = 0,
    this.updatedAt = 0,
  });

  final String categoryKey;
  final String attrId;
  final String value;
  final int sortOrder;

  /// 软删除：历史记录的属性值不跟着消失。
  final bool deleted;
  final int createdAt;
  final int updatedAt;

  factory AttrOption.fromMap(Map<String, Object?> row) {
    return AttrOption(
      categoryKey: (row['category_key'] as String?) ?? '',
      attrId: (row['attr_id'] as String?) ?? '',
      value: (row['value'] as String?) ?? '',
      sortOrder: (row['sort_order'] as int?) ?? 0,
      deleted: ((row['deleted'] as int?) ?? 0) == 1,
      createdAt: (row['created_at'] as int?) ?? 0,
      updatedAt: (row['updated_at'] as int?) ?? 0,
    );
  }

  Map<String, Object?> toMap() => {
    'category_key': categoryKey,
    'attr_id': attrId,
    'value': value,
    'sort_order': sortOrder,
    'deleted': deleted ? 1 : 0,
    'created_at': createdAt,
    'updated_at': updatedAt,
  };
}
