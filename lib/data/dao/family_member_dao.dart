import 'package:sqflite/sqflite.dart';

import '../models/family_member.dart';

class FamilyMemberDao {
  FamilyMemberDao(this._db);

  final Database _db;

  Future<List<FamilyMember>> all() async {
    final rows = await _db.query(
      'family_members',
      orderBy: 'sort_order ASC, created_at ASC',
    );
    return rows.map(FamilyMember.fromMap).toList();
  }

  Future<void> insert(FamilyMember member) async {
    await _db.insert('family_members', {
      ...member.toMap(),
      'created_at': DateTime.now().millisecondsSinceEpoch,
    });
  }

  Future<void> delete(String id) async {
    await _db.delete('family_members', where: 'id = ?', whereArgs: [id]);
  }
}
