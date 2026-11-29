import 'package:sqflite/sqflite.dart';

class SettingsDao {
  SettingsDao(this._db);

  final Database _db;

  Future<Map<String, String>> all() async {
    final rows = await _db.query('settings');
    return {
      for (final row in rows)
        row['key'] as String: (row['value'] as String?) ?? '',
    };
  }

  Future<void> put(String key, String value) async {
    await _db.insert(
      'settings',
      {'key': key, 'value': value},
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> remove(String key) async {
    await _db.delete('settings', where: 'key = ?', whereArgs: [key]);
  }
}
