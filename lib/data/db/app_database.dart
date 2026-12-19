import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import '../../core/time/day_window.dart';
import '../seed/seed_data.dart';

const int kSchemaVersion = 7;

/// 只在缺列时加列：迁移可重入，测试里用新库伪装旧版本也不会撞重复列。
Future<void> _ensureColumn(
  Database db,
  String table,
  String column,
  String definition,
) async {
  final info = await db.rawQuery('PRAGMA table_info($table)');
  if (info.any((row) => row['name'] == column)) return;
  await db.execute('ALTER TABLE $table ADD COLUMN $definition');
}

const List<String> _schemaStatements = [
  '''
  CREATE TABLE babies (
    id TEXT PRIMARY KEY,
    name TEXT NOT NULL,
    gender TEXT NOT NULL DEFAULT '女宝',
    birth TEXT NOT NULL DEFAULT '',
    due_date TEXT NOT NULL DEFAULT '',
    avatar_path TEXT NOT NULL DEFAULT '',
    color TEXT NOT NULL DEFAULT '',
    sort_order INTEGER NOT NULL DEFAULT 0,
    created_at INTEGER NOT NULL,
    updated_at INTEGER NOT NULL
  )
  ''',
  '''
  CREATE TABLE entries (
    id TEXT PRIMARY KEY,
    baby_id TEXT NOT NULL,
    category TEXT NOT NULL,
    custom_category_id TEXT NOT NULL DEFAULT '',
    type TEXT NOT NULL DEFAULT '',
    type_kind TEXT NOT NULL DEFAULT '',
    amount REAL NOT NULL DEFAULT 0,
    unit TEXT NOT NULL DEFAULT '',
    ts INTEGER NOT NULL,
    day_key TEXT NOT NULL,
    start_ts INTEGER,
    end_ts INTEGER,
    duration_min INTEGER,
    side TEXT NOT NULL DEFAULT '',
    left_sec INTEGER NOT NULL DEFAULT 0,
    right_sec INTEGER NOT NULL DEFAULT 0,
    height_cm REAL,
    weight_kg REAL,
    head_cm REAL,
    vax_name TEXT NOT NULL DEFAULT '',
    dose_no INTEGER,
    clinic TEXT NOT NULL DEFAULT '',
    batch TEXT NOT NULL DEFAULT '',
    med_name TEXT NOT NULL DEFAULT '',
    visit_diagnosis TEXT NOT NULL DEFAULT '',
    visit_advice TEXT NOT NULL DEFAULT '',
    follow_up TEXT NOT NULL DEFAULT '',
    routine INTEGER NOT NULL DEFAULT 0,
    note TEXT NOT NULL DEFAULT '',
    operator TEXT NOT NULL DEFAULT '',
    created_at INTEGER NOT NULL,
    updated_at INTEGER NOT NULL,
    FOREIGN KEY (baby_id) REFERENCES babies (id) ON DELETE CASCADE
  )
  ''',
  '''
  CREATE TABLE entry_attrs (
    entry_id TEXT NOT NULL,
    attr_key TEXT NOT NULL,
    attr_value TEXT NOT NULL DEFAULT '',
    PRIMARY KEY (entry_id, attr_key),
    FOREIGN KEY (entry_id) REFERENCES entries (id) ON DELETE CASCADE
  )
  ''',
  '''
  CREATE TABLE attachments (
    id TEXT PRIMARY KEY,
    entry_id TEXT NOT NULL,
    path TEXT NOT NULL,
    thumb_path TEXT NOT NULL DEFAULT '',
    mime TEXT NOT NULL DEFAULT '',
    width INTEGER,
    height INTEGER,
    bytes INTEGER,
    created_at INTEGER NOT NULL,
    in_album INTEGER NOT NULL DEFAULT 1,
    FOREIGN KEY (entry_id) REFERENCES entries (id) ON DELETE CASCADE
  )
  ''',
  '''
  CREATE TABLE custom_categories (
    id TEXT PRIMARY KEY,
    label TEXT NOT NULL,
    icon TEXT NOT NULL DEFAULT '⭐',
    color TEXT NOT NULL DEFAULT 'care',
    measure TEXT NOT NULL DEFAULT 'count',
    unit TEXT NOT NULL DEFAULT '',
    amount REAL NOT NULL DEFAULT 1,
    step REAL NOT NULL DEFAULT 1,
    min_value REAL NOT NULL DEFAULT 0,
    max_value REAL NOT NULL DEFAULT 999,
    decimals INTEGER NOT NULL DEFAULT 0,
    span INTEGER NOT NULL DEFAULT 0,
    home INTEGER NOT NULL DEFAULT 0,
    sort_order INTEGER NOT NULL DEFAULT 0,
    created_at INTEGER NOT NULL,
    updated_at INTEGER NOT NULL
  )
  ''',
  '''
  CREATE TABLE custom_category_presets (
    custom_category_id TEXT NOT NULL,
    value REAL NOT NULL,
    sort_order INTEGER NOT NULL DEFAULT 0,
    PRIMARY KEY (custom_category_id, value),
    FOREIGN KEY (custom_category_id) REFERENCES custom_categories (id) ON DELETE CASCADE
  )
  ''',
  '''
  CREATE TABLE milestones (
    id TEXT PRIMARY KEY,
    baby_id TEXT NOT NULL,
    name TEXT NOT NULL,
    done INTEGER NOT NULL DEFAULT 0,
    date TEXT NOT NULL DEFAULT '',
    note TEXT NOT NULL DEFAULT '',
    created_at INTEGER NOT NULL,
    updated_at INTEGER NOT NULL,
    FOREIGN KEY (baby_id) REFERENCES babies (id) ON DELETE CASCADE
  )
  ''',
  '''
  CREATE TABLE attr_options (
    category_key TEXT NOT NULL,
    attr_id TEXT NOT NULL,
    value TEXT NOT NULL,
    sort_order INTEGER NOT NULL DEFAULT 0,
    deleted INTEGER NOT NULL DEFAULT 0,
    created_at INTEGER NOT NULL,
    updated_at INTEGER NOT NULL,
    PRIMARY KEY (category_key, attr_id, value)
  )
  ''',
  '''
  CREATE TABLE last_used (
    baby_id TEXT NOT NULL,
    category TEXT NOT NULL,
    type TEXT NOT NULL DEFAULT '',
    amount REAL NOT NULL DEFAULT 0,
    unit TEXT NOT NULL DEFAULT '',
    updated_at INTEGER NOT NULL,
    PRIMARY KEY (baby_id, category),
    FOREIGN KEY (baby_id) REFERENCES babies (id) ON DELETE CASCADE
  )
  ''',
  '''
  CREATE TABLE last_used_attrs (
    baby_id TEXT NOT NULL,
    category TEXT NOT NULL,
    attr_key TEXT NOT NULL,
    attr_value TEXT NOT NULL DEFAULT '',
    PRIMARY KEY (baby_id, category, attr_key)
  )
  ''',
  '''
  CREATE TABLE family_members (
    id TEXT PRIMARY KEY,
    name TEXT NOT NULL,
    role TEXT NOT NULL DEFAULT '',
    share INTEGER NOT NULL DEFAULT 0,
    sort_order INTEGER NOT NULL DEFAULT 0,
    created_at INTEGER NOT NULL
  )
  ''',
  '''
  CREATE TABLE settings (
    key TEXT PRIMARY KEY,
    value TEXT NOT NULL DEFAULT ''
  )
  ''',
  // v4：重新引入时段计时。只存「开始时刻」与归属信息，时长永远由
  // started_at 到结束时刻实时算出，进程被杀也不会丢。
  // v5 追加亲喂分侧：side 为当前侧，left_sec / right_sec 为已累计秒数，
  // side_started_at 是当前侧这一段的起点，换侧时只累计并重置它。
  '''
  CREATE TABLE running_timers (
    id TEXT PRIMARY KEY,
    baby_id TEXT NOT NULL,
    category TEXT NOT NULL,
    type TEXT NOT NULL DEFAULT '',
    started_at INTEGER NOT NULL,
    created_at INTEGER NOT NULL,
    side TEXT NOT NULL DEFAULT '',
    left_sec INTEGER NOT NULL DEFAULT 0,
    right_sec INTEGER NOT NULL DEFAULT 0,
    side_started_at INTEGER,
    FOREIGN KEY (baby_id) REFERENCES babies (id) ON DELETE CASCADE
  )
  ''',
  'CREATE INDEX idx_entries_baby_day ON entries (baby_id, day_key)',
  'CREATE INDEX idx_entries_baby_ts ON entries (baby_id, ts)',
  'CREATE INDEX idx_entries_baby_category ON entries (baby_id, category)',
  'CREATE INDEX idx_entry_attrs_entry ON entry_attrs (entry_id, attr_key)',
  'CREATE INDEX idx_attachments_entry ON attachments (entry_id)',
  'CREATE INDEX idx_milestones_baby ON milestones (baby_id)',
  'CREATE INDEX idx_custom_presets_cat ON custom_category_presets (custom_category_id)',
  'CREATE INDEX idx_attr_options_cat ON attr_options (category_key, attr_id)',
  'CREATE INDEX idx_running_baby ON running_timers (baby_id, category)',
];

/// 数据库入口。P1 冻结 v1 schema；后续阶段只做迁移，不再整块重写。
class AppDatabase {
  AppDatabase._(this.db);

  final Database db;

  static Future<AppDatabase> open({
    String? path,
    /// 新装不自动灌入任何演示数据，用户确认欢迎说明后建立空白档案。
    /// 测试 / 工具需要固定数据时显式传 true。
    bool enableSeed = false,
    DateTime? seedNow,
  }) async {
    final dbPath = path ?? p.join(await getDatabasesPath(), 'yayangji.db');
    final database = await openDatabase(
      dbPath,
      version: kSchemaVersion,
      onConfigure: (db) async {
        await db.execute('PRAGMA foreign_keys = ON');
      },
      onCreate: (db, version) async {
        for (final sql in _schemaStatements) {
          await db.execute(sql);
        }
      },
      onUpgrade: (db, oldVersion, newVersion) async {
        if (oldVersion < 2) {
          // v2：亲喂换侧需要独立锚点，累计秒数只增不改。
          await db.execute(
            'ALTER TABLE running_timers ADD COLUMN side_started_at INTEGER',
          );
        }
        if (oldVersion < 3) {
          // v3：移除计时功能。先把进行中的计时结算成普通记录，再删表，
          // 避免用户升级后凭空丢掉一段睡眠 / 亲喂。
          await _migrateToV3(db);
        }
        if (oldVersion < 4) {
          // v4：计时功能以新结构回归，只记开始时刻，时长现算。
          await db.execute('''
            CREATE TABLE IF NOT EXISTS running_timers (
              id TEXT PRIMARY KEY,
              baby_id TEXT NOT NULL,
              category TEXT NOT NULL,
              type TEXT NOT NULL DEFAULT '',
              started_at INTEGER NOT NULL,
              created_at INTEGER NOT NULL,
              FOREIGN KEY (baby_id) REFERENCES babies (id) ON DELETE CASCADE
            )
          ''');
          await db.execute(
            'CREATE INDEX IF NOT EXISTS idx_running_baby '
            'ON running_timers (baby_id, category)',
          );
        }
        if (oldVersion < 5) {
          // v5：附件可标记是否计入成长相册；亲喂计时记录当前侧与两侧累计秒。
          // 用「缺列才加」的方式，避免测试或中断后重跑时撞重复列。
          await _ensureColumn(
            db,
            'attachments',
            'in_album',
            'in_album INTEGER NOT NULL DEFAULT 1',
          );
          await _ensureColumn(
            db,
            'running_timers',
            'side',
            "side TEXT NOT NULL DEFAULT ''",
          );
          await _ensureColumn(
            db,
            'running_timers',
            'left_sec',
            'left_sec INTEGER NOT NULL DEFAULT 0',
          );
          await _ensureColumn(
            db,
            'running_timers',
            'right_sec',
            'right_sec INTEGER NOT NULL DEFAULT 0',
          );
          await _ensureColumn(
            db,
            'running_timers',
            'side_started_at',
            'side_started_at INTEGER',
          );
        }
        if (oldVersion < 6) {
          // v6：早产儿可填预产期，成长页据此计算矫正月龄。
          await _ensureColumn(
            db,
            'babies',
            'due_date',
            "due_date TEXT NOT NULL DEFAULT ''",
          );
        }
        if (oldVersion < 7) {
          // v7：就诊记录补充诊断、医嘱与复诊日期；机构复用 clinic 列。
          await _ensureColumn(
            db,
            'entries',
            'visit_diagnosis',
            "visit_diagnosis TEXT NOT NULL DEFAULT ''",
          );
          await _ensureColumn(
            db,
            'entries',
            'visit_advice',
            "visit_advice TEXT NOT NULL DEFAULT ''",
          );
          await _ensureColumn(
            db,
            'entries',
            'follow_up',
            "follow_up TEXT NOT NULL DEFAULT ''",
          );
        }
      },
    );
    if (enableSeed) {
      await SeedData.ensure(database, now: seedNow);
    }
    return AppDatabase._(database);
  }

  Future<void> close() => db.close();
}

Future<void> _migrateToV3(DatabaseExecutor db) async {
  // 结算出来的记录要按用户自己的换日时刻归属；这时 AppState 还没加载设置，
  // 否则会一律按默认 06:00 落到错误的育儿日。
  final startRows = await db.query(
    'settings',
    columns: ['value'],
    where: 'key = ?',
    whereArgs: ['dayStartMin'],
    limit: 1,
  );
  final storedStart = startRows.isEmpty ? null : startRows.first['value'] as String?;
  setDayStartMinutes(dayStartMinutesOf(storedStart));
  final tables = await db.rawQuery(
    "SELECT name FROM sqlite_master WHERE type = 'table' AND name = 'running_timers'",
  );
  if (tables.isNotEmpty) {
    final rows = await db.query('running_timers');
    final now = DateTime.now();
    final nowMs = now.millisecondsSinceEpoch;
    for (final row in rows) {
      await _settleTimer(db, row, now, nowMs);
    }
    await db.execute('DROP TABLE IF EXISTS running_timers');
  }
  await db.execute(
    "DELETE FROM settings WHERE key = 'trackNotify' OR key LIKE 'lastBreastSide:%'",
  );
  await db.execute('''
    CREATE TABLE IF NOT EXISTS attr_options (
      category_key TEXT NOT NULL,
      attr_id TEXT NOT NULL,
      value TEXT NOT NULL,
      sort_order INTEGER NOT NULL DEFAULT 0,
      deleted INTEGER NOT NULL DEFAULT 0,
      created_at INTEGER NOT NULL,
      updated_at INTEGER NOT NULL,
      PRIMARY KEY (category_key, attr_id, value)
    )
  ''');
  await db.execute(
    'CREATE INDEX IF NOT EXISTS idx_attr_options_cat ON attr_options (category_key, attr_id)',
  );
}

/// 把一条进行中的计时折算成记录。时间上限 24 小时，防止忘了结束的计时
/// 在升级时变成离谱的超长记录。
Future<void> _settleTimer(
  DatabaseExecutor db,
  Map<String, Object?> row,
  DateTime now,
  int nowMs,
) async {
  final babyId = (row['baby_id'] as String?) ?? '';
  final category = (row['category'] as String?) ?? '';
  if (babyId.isEmpty) return;
  final startedAt = (row['started_at'] as int?) ?? nowMs;
  const capMs = 24 * 60 * 60 * 1000;
  final floor = nowMs - capMs;
  final start = startedAt < floor ? floor : startedAt;
  // id 里带上类别：同一宝宝的两个计时若恰好同毫秒开始，也不会主键冲突。
  final id = 'settled-$babyId-$category-$startedAt';
  final dayKey = parentingDayKey(now);

  if (category == 'sleep') {
    final rawMinutes = ((nowMs - start) / 60000).round();
    final minutes = rawMinutes < 1 ? 1 : rawMinutes;
    final rawType = (row['type'] as String?) ?? '';
    const sleepTypes = {'自然入睡', '奶睡', '抱睡'};
    final type = sleepTypes.contains(rawType) ? rawType : '自然入睡';
    await db.insert('entries', {
      'id': id,
      'baby_id': babyId,
      'category': 'sleep',
      'type': type,
      'type_kind': 'asleep',
      'amount': minutes.toDouble(),
      'unit': '分',
      'ts': nowMs,
      'day_key': dayKey,
      'start_ts': start,
      'end_ts': nowMs,
      'duration_min': minutes,
      'note': '由计时自动结算',
      'created_at': nowMs,
      'updated_at': nowMs,
    });
    return;
  }

  if (category != 'milk') return;
  var left = (row['left_sec'] as int?) ?? 0;
  var right = (row['right_sec'] as int?) ?? 0;
  final side = (row['side'] as String?) == '右' ? '右' : '左';
  final anchor = (row['side_started_at'] as int?) ?? nowMs;
  var delta = (nowMs - anchor) ~/ 1000;
  if (delta < 0) delta = 0;
  if (delta > 24 * 3600) delta = 24 * 3600;
  if (side == '右') {
    right += delta;
  } else {
    left += delta;
  }
  final total = left + right;
  var minutes = (total / 60).round();
  if (minutes < 1) minutes = 1;
  final both = left >= 30 && right >= 30;
  await db.insert('entries', {
    'id': id,
    'baby_id': babyId,
    'category': 'milk',
    'type': both ? '母乳双侧' : (side == '右' ? '母乳右' : '母乳左'),
    'type_kind': 'breast',
    'amount': minutes.toDouble(),
    'unit': '分',
    'ts': nowMs,
    'day_key': dayKey,
    'start_ts': start,
    'end_ts': nowMs,
    'duration_min': minutes,
    'side': both ? '双侧' : side,
    'left_sec': left,
    'right_sec': right,
    'note': '由计时自动结算',
    'created_at': nowMs,
    'updated_at': nowMs,
  });
}
