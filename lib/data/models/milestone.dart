class Milestone {
  const Milestone({
    required this.id,
    required this.babyId,
    required this.name,
    required this.done,
    this.date = '',
    this.note = '',
  });

  final String id;
  final String babyId;
  final String name;
  final bool done;
  final String date;
  final String note;

  factory Milestone.fromMap(Map<String, Object?> row) => Milestone(
        id: row['id'] as String,
        babyId: row['baby_id'] as String,
        name: row['name'] as String,
        done: ((row['done'] as int?) ?? 0) == 1,
        date: (row['date'] as String?) ?? '',
        note: (row['note'] as String?) ?? '',
      );
}
