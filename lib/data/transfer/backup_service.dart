import 'dart:convert';
import 'dart:io';

import 'package:archive/archive_io.dart';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import '../../core/app_info.dart';
import '../../core/format/entry_text.dart';
import '../../core/time/day_window.dart';
import '../../l10n/tr.dart';
import '../attachment/attachment_store.dart';
import '../categories.dart';
import '../dao/attachment_dao.dart';
import '../dao/baby_dao.dart';
import '../dao/custom_category_dao.dart';
import '../dao/entry_dao.dart';
import '../dao/family_member_dao.dart';
import '../dao/last_used_dao.dart';
import '../dao/milestone_dao.dart';
import '../models/attachment.dart';
import '../models/attr_option.dart';
import '../models/baby.dart';
import '../models/custom_category.dart';
import '../models/entry.dart';
import '../models/family_member.dart';
import '../models/milestone.dart';
import 'legacy_backup.dart';

/// 本应用完整备份的格式标记与版本。
const String kExportFormat = 'yayaji.export';
const int kExportSchema = 1;

/// 完整备份（zip）里的固定文件名与照片目录。
const String kBundleManifest = 'backup.json';
const String kBundleFilesDir = 'files';

/// 单次导出的 zip 结果，设置页用它来分享与提示。
class BundleExport {
  const BundleExport({
    required this.path,
    required this.bytes,
    required this.entries,
    required this.files,
    required this.missingFiles,
  });

  final String path;
  final int bytes;
  final int entries;

  /// 真正打进包里的照片 / 缩略图 / 头像数量。
  final int files;

  /// 数据库里有引用、但文件已不在本机的数量（导出时只能跳过）。
  final int missingFiles;
}

/// 导入失败：消息直接给用户看，事务已回滚，原数据不动。
class BackupException implements Exception {
  const BackupException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// 一次导入的结果，设置页用来给用户一个明确的交代。
class ImportReport {
  const ImportReport({
    required this.legacy,
    required this.sourceVersion,
    required this.babies,
    required this.entries,
    required this.milestones,
    required this.customCategories,
    required this.familyMembers,
    required this.skippedEntries,
    required this.skippedMilestones,
    required this.ignoredAttachmentRefs,
    required this.warnings,
    this.restoredFiles = 0,
    this.missingFiles = 0,
  });

  final bool legacy;
  final int sourceVersion;
  final int babies;
  final int entries;
  final int milestones;
  final int customCategories;
  final int familyMembers;
  final int skippedEntries;
  final int skippedMilestones;
  final int ignoredAttachmentRefs;
  final List<String> warnings;

  /// 从 zip 里还原到本机的照片 / 缩略图 / 头像数量。
  final int restoredFiles;

  /// 备份里有引用、但包里没有对应文件的数量。
  final int missingFiles;

  bool get hasAttachments => restoredFiles > 0 || missingFiles > 0;

  String get summary {
    final parts = <String>[
      tr('{n} 个宝宝', {'n': babies}),
      tr('{n} 条记录', {'n': entries}),
      if (milestones > 0) tr('{n} 个里程碑', {'n': milestones}),
      if (familyMembers > 0) tr('{n} 位家人', {'n': familyMembers}),
      if (restoredFiles > 0) tr('{n} 个附件文件', {'n': restoredFiles}),
    ];
    return parts.join(' · ');
  }

  String get skippedText {
    final parts = <String>[
      if (skippedEntries > 0)
        tr('跳过 {n} 条无法识别的记录', {'n': skippedEntries}),
      if (skippedMilestones > 0)
        tr('跳过 {n} 个里程碑', {'n': skippedMilestones}),
      if (ignoredAttachmentRefs > 0)
        tr('旧版附件引用 {n} 个未迁移（旧文件不含图片本体）', {
          'n': ignoredAttachmentRefs,
        }),
      if (missingFiles > 0)
        tr('{n} 个附件文件在备份里没有找到，相关图片不显示', {
          'n': missingFiles,
        }),
      ...warnings,
    ];
    return parts.join('\n');
  }
}

/// 导出与导入：JSON 备份、CSV 表格、旧版 0.7.2 迁移。
///
/// 导入一律「先校验、后替换、单事务」：校验阶段抛错不会碰库，
/// 事务里任一写入失败由 sqflite 整体回滚，不会留下半份数据。
class BackupService {
  BackupService(this._db, this._store);

  final Database _db;
  final AttachmentStore _store;

  // ---- 导出 ----

  Future<String> exportJson({DateTime? now}) async {
    final stamp = now ?? DateTime.now();
    final babies = await BabyDao(_db).all();
    final entries = await EntryDao(_db).all();
    final attachments = await AttachmentDao(_db).all();
    final milestones = await MilestoneDao(_db).all();
    final custom = await CustomCategoryDao(_db).all();
    final family = await FamilyMemberDao(_db).all();
    final attrOptions = await _readAttrOptions();
    final settings = await _readSettings();
    final lastUsed = await _readLastUsed(babies);

    final byEntry = <String, List<Attachment>>{};
    for (final a in attachments) {
      byEntry.putIfAbsent(a.entryId, () => []).add(a);
    }

    final data = <String, Object?>{
      'app': 'yayaji',
      'format': kExportFormat,
      'schemaVersion': kExportSchema,
      // 与关于页、pubspec 共用同一个版本常量，不在备份里手写版本号。
      'appVersion': kAppVersion,
      'exportedAt': stamp.millisecondsSinceEpoch,
      'exportedAtText': _stampText(stamp),
      'currentBabyId': settings['currentBabyId'] ??
          settings['current_baby_id'] ??
          (babies.isEmpty ? '' : babies.first.id),
      'babies': [
        for (final b in babies)
          {
            ...b.toMap(),
            'created_at': stamp.millisecondsSinceEpoch,
            'updated_at': stamp.millisecondsSinceEpoch,
          },
      ],
      'entries': [
        for (final e in entries)
          {
            ...e.toMap(),
            'attrs': e.attrs,
            'attachments': [
              for (final a in byEntry[e.id] ?? const <Attachment>[]) a.toMap(),
            ],
          },
      ],
      'milestones': [
        for (final m in milestones)
          {
            'id': m.id,
            'baby_id': m.babyId,
            'name': m.name,
            'done': m.done ? 1 : 0,
            'date': m.date,
            'note': m.note,
            'created_at': stamp.millisecondsSinceEpoch,
            'updated_at': stamp.millisecondsSinceEpoch,
          },
      ],
      'customCategories': [
        for (final c in custom) {...c.toMap(), 'presets': c.presets},
      ],
      'familyMembers': [
        for (final f in family)
          {...f.toMap(), 'created_at': stamp.millisecondsSinceEpoch},
      ],
      'attrOptions': [for (final o in attrOptions) o.toMap()],
      'lastUsed': [
        for (final babyId in lastUsed.keys)
          for (final entry in lastUsed[babyId]!.entries)
            {
              'baby_id': babyId,
              'category': entry.key,
              'type': entry.value.type,
              'amount': entry.value.amount,
              'unit': entry.value.unit,
              'attrs': entry.value.attrs,
            },
      ],
      'settings': settings,
    };
    return const JsonEncoder.withIndent('  ').convert(data);
  }

  /// 完整备份：`backup.json` + `files/` 下的照片、缩略图、头像，打成 zip。
  ///
  /// 照片一律通过 `ZipFileEncoder.addFile` 从磁盘流式写入，不把整张图读进内存；
  /// 照片本身已经是压缩过的 JPEG，用 store 模式避免重复压缩浪费时间。
  Future<BundleExport> exportBundle({DateTime? now}) async {
    final stamp = now ?? DateTime.now();
    final json = await exportJson(now: stamp);
    final attachments = await AttachmentDao(_db).all();
    final babies = await BabyDao(_db).all();
    final base = await _store.base();

    final zipPath = p.join(
      Directory.systemTemp.path,
      'yayaji-backup-${stamp.millisecondsSinceEpoch}.zip',
    );
    final manifest = File(
      p.join(
        Directory.systemTemp.path,
        'yayaji-manifest-${stamp.millisecondsSinceEpoch}.json',
      ),
    );
    final encoder = ZipFileEncoder();
    var files = 0;
    var missing = 0;
    try {
      await manifest.writeAsString(json, flush: true);
      encoder.create(zipPath, level: ZipFileEncoder.store);
      await encoder.addFile(manifest, kBundleManifest, ZipFileEncoder.store);

      final seen = <String>{};
      Future<void> add(String relative, {required bool requiredFile}) async {
        if (relative.isEmpty || !seen.add(relative)) return;
        final file = File(p.join(base.path, relative));
        if (!await file.exists()) {
          if (requiredFile) missing++;
          return;
        }
        await encoder.addFile(
          file,
          p.posix.join(kBundleFilesDir, relative),
          ZipFileEncoder.store,
        );
        files++;
      }

      for (final a in attachments) {
        await add(a.path, requiredFile: true);
        await add(a.thumbPath, requiredFile: false);
      }
      for (final b in babies) {
        await add(b.avatarPath, requiredFile: false);
      }
    } finally {
      await encoder.close();
      try {
        if (await manifest.exists()) await manifest.delete();
      } catch (_) {
        // 临时清单删不掉不影响导出结果。
      }
    }

    final bytes = await File(zipPath).length();
    return BundleExport(
      path: zipPath,
      bytes: bytes,
      entries: _entryCount(json),
      files: files,
      missingFiles: missing,
    );
  }

  static int _entryCount(String json) {
    try {
      final data = jsonDecode(json);
      if (data is Map && data['entries'] is List) {
        return (data['entries'] as List).length;
      }
    } catch (_) {
      // 统计失败只影响提示文案。
    }
    return 0;
  }

  Future<String> exportCsv({DateTime? now}) async {
    final babies = await BabyDao(_db).all();
    final names = {for (final b in babies) b.id: b.name};
    final entries = await EntryDao(_db).all();
    const header = [
      '宝宝',
      '宝宝ID',
      '日期',
      '时间',
      '类别',
      '类型',
      '数值',
      '数量',
      '单位',
      '开始',
      '结束',
      '时长(分)',
      '左侧(秒)',
      '右侧(秒)',
      '侧别',
      '属性',
      '颜色',
      '药品',
      '疫苗',
      '备注',
      '记录人',
    ];
    final rows = <List<String>>[header];
    for (final e in entries) {
      final def = e.category == 'custom' ? null : kCategories[e.category];
      final typeDef = def?.byValue(e.type);
      final start = e.startTs == null
          ? ''
          : clockOf(DateTime.fromMillisecondsSinceEpoch(e.startTs!));
      final end = e.endTs == null
          ? ''
          : clockOf(DateTime.fromMillisecondsSinceEpoch(e.endTs!));
      rows.add([
        names[e.babyId] ?? '',
        e.babyId,
        calendarKey(e.dateTime),
        clockOf(e.dateTime),
        def?.label ?? (e.type.isEmpty ? '自定义记录' : e.type),
        e.type,
        entryValue(e),
        (typeDef?.hasQty ?? e.amount > 0) ? _numText(e.amount) : '',
        e.unit,
        start,
        end,
        e.durationMin?.toString() ?? '',
        e.leftSec > 0 ? '${e.leftSec}' : '',
        e.rightSec > 0 ? '${e.rightSec}' : '',
        e.side,
        e.attrs.values.join(' · '),
        '',
        e.medName,
        e.vaxName,
        e.note,
        e.operator,
      ]);
    }
    final body = rows.map((r) => r.map(_csvCell).join(',')).join('\r\n');
    return '\uFEFF$body';
  }

  // ---- 导入 ----

  /// 识别本应用备份或旧版 0.7.2 备份。文件不是备份时抛 [BackupException]。
  Future<ImportReport> importJson(String text, {DateTime? now}) async {
    final stamp = now ?? DateTime.now();
    if (text.trim().isEmpty) throw BackupException(tr('文件是空的'));

    Object? decoded;
    try {
      decoded = jsonDecode(text);
    } on FormatException {
      throw BackupException(tr('文件不是有效的 JSON，可能已损坏'));
    }
    if (decoded is! Map) {
      throw BackupException(tr('文件格式不对：根节点不是对象'));
    }
    final map = <String, Object?>{
      for (final entry in decoded.entries) '${entry.key}': entry.value,
    };
    if (map['format'] == kExportFormat) {
      return _importNative(map, stamp);
    }
    return _importLegacy(map, stamp);
  }

  Future<ImportReport> _importLegacy(
    Map<String, Object?> map,
    DateTime stamp,
  ) async {
    final LegacyBackup backup;
    try {
      backup = parseLegacyBackup(map, now: stamp);
    } on FormatException catch (e) {
      throw BackupException(e.message);
    }
    final rawEntries = map['entries'];
    if (rawEntries is List && rawEntries.isNotEmpty && backup.entries.isEmpty) {
      throw BackupException(tr('没有找到可导入的记录，文件可能不是羊羊记备份'));
    }

    // 头像先落文件：失败不算导入失败，只丢头像。
    final writtenAvatars = <String>[];
    final warnings = [...backup.warnings];
    final babies = <Baby>[];
    for (final baby in backup.babies) {
      final dataUrl = backup.avatarDataUrls[baby.id];
      var avatarPath = '';
      if (dataUrl != null) {
        try {
          avatarPath = await _writeAvatar(baby.id, dataUrl, stamp);
          writtenAvatars.add(avatarPath);
        } catch (_) {
          warnings.add(
            tr('{name} 的头像图片无法解码，已跳过', {'name': baby.name}),
          );
        }
      }
      babies.add(
        Baby(
          id: baby.id,
          name: baby.name,
          gender: baby.gender,
          birth: baby.birth,
          dueDate: baby.dueDate,
          avatarPath: avatarPath,
          color: baby.color,
          sortOrder: baby.sortOrder,
        ),
      );
    }

    try {
      await _db.transaction((txn) async {
        await _clearAll(txn);
        for (final baby in babies) {
          await txn.insert('babies', {
            ...baby.toMap(),
            'created_at': stamp.millisecondsSinceEpoch,
            'updated_at': stamp.millisecondsSinceEpoch,
          });
        }
        await _insertSettings(txn, {
          ...backup.settings,
          'currentBabyId': backup.currentBabyId,
        });
        await _insertCustom(txn, backup.customCategories);
        await _insertFamily(txn, backup.familyMembers);
        await _insertMilestones(txn, backup.milestones, stamp);
        await _insertEntries(txn, backup.entries);
        await _insertLastUsed(txn, backup.lastUsed, stamp);
      });
    } catch (e) {
      for (final path in writtenAvatars) {
        try {
          await File(path).delete();
        } catch (_) {
          // 回滚时清理失败也不影响原数据。
        }
      }
      throw BackupException(
        tr('导入失败，原数据已保留：{error}', {'error': '$e'}),
      );
    }

    await _cleanupLegacyFiles(writtenAvatars);

    return ImportReport(
      legacy: true,
      sourceVersion: backup.sourceVersion,
      babies: babies.length,
      entries: backup.entries.length,
      milestones: backup.milestones.length,
      customCategories: backup.customCategories.length,
      familyMembers: backup.familyMembers.length,
      skippedEntries: backup.skippedEntries,
      skippedMilestones: backup.skippedMilestones,
      ignoredAttachmentRefs: backup.ignoredAttachmentRefs,
      warnings: warnings,
    );
  }

  /// 从文件导入：自动识别完整备份（zip）与纯数据（JSON）。
  ///
  /// 文件读取与解压都是流式的：zip 用随机读 + 逐条解压写盘，照片不整张进内存。
  Future<ImportReport> importFile(String filePath, {DateTime? now}) async {
    final stamp = now ?? DateTime.now();
    final file = File(filePath);
    if (!await file.exists()) {
      throw BackupException(tr('找不到备份文件'));
    }

    var isZip = false;
    try {
      final raf = await file.open();
      try {
        final head = await raf.read(4);
        isZip = head.length == 4 &&
            head[0] == 0x50 &&
            head[1] == 0x4B &&
            head[2] == 0x03 &&
            head[3] == 0x04;
      } finally {
        await raf.close();
      }
    } catch (_) {
      throw BackupException(tr('无法读取备份文件'));
    }

    if (!isZip) {
      const maxJson = 32 * 1024 * 1024;
      if (await file.length() > maxJson) {
        throw BackupException(
          tr('数据文件超过 32 MB，请用完整备份（zip）导入'),
        );
      }
      final String text;
      try {
        text = await file.readAsString();
      } catch (_) {
        throw BackupException(tr('无法读取备份文件'));
      }
      return importJson(text, now: stamp);
    }
    return _importBundle(file, stamp);
  }

  Future<ImportReport> _importBundle(File zip, DateTime stamp) async {
    final dir = await Directory.systemTemp.createTemp('yayaji-import-');
    try {
      await _extract(zip, dir);
      final manifest = File(p.join(dir.path, kBundleManifest));
      if (!await manifest.exists()) {
        throw BackupException(
          tr('备份包里没有数据文件，可能不是本应用的完整备份'),
        );
      }
      if (await manifest.length() > 32 * 1024 * 1024) {
        throw BackupException(tr('备份数据超过 32 MB，已取消导入'));
      }
      final Object? decoded;
      try {
        decoded = jsonDecode(await manifest.readAsString());
      } on FormatException {
        throw BackupException(tr('备份包里的数据已损坏'));
      }
      if (decoded is! Map || decoded['format'] != kExportFormat) {
        throw BackupException(tr('备份包里的数据格式不认识'));
      }
      final map = <String, Object?>{
        for (final entry in decoded.entries) '${entry.key}': entry.value,
      };
      return await _importNative(map, stamp, bundle: dir);
    } finally {
      try {
        await dir.delete(recursive: true);
      } catch (_) {
        // 临时目录删不掉不影响导入结果。
      }
    }
  }

  /// 流式解压：逐条解压写盘，按实际写出字节计数限制体积并同步完成写入，
  /// 防止解压炸弹与写入未完成时进入落库流程。
  Future<void> _extract(File zip, Directory dir) async {
    const maxEntries = 3000;
    const maxTotal = 1536 * 1024 * 1024;
    final input = InputFileStream(zip.path);
    try {
      final Archive archive;
      try {
        archive = ZipDecoder().decodeStream(input);
      } catch (_) {
        throw BackupException(tr('备份包已损坏，无法解压'));
      }
      final files = archive.files.where((e) => e.isFile).toList();
      if (files.length > maxEntries) {
        throw BackupException(tr('备份包内容异常，已取消导入'));
      }
      for (final entry in files) {
        final name = entry.name.replaceAll('\\', '/');
        final normalized = p.posix.normalize(name);
        if (name.startsWith('/') ||
            name.contains(':') ||
            normalized == '..' ||
            normalized.startsWith('../') ||
            name.split('/').contains('..')) {
          throw BackupException(tr('备份包路径异常，已取消导入'));
        }
      }
      try {
        await extractArchiveToDisk(
          archive,
          dir.path,
          maxSize: maxTotal,
          throwOnError: true,
          allowAbsoluteSymlinks: false,
        );
      } catch (error) {
        if (error is ArchiveLimitException) {
          throw BackupException(tr('备份包内容异常，已取消导入'));
        }
        throw BackupException(tr('备份包解压失败，可能已损坏'));
      }
    } finally {
      await input.close();
    }
  }

  Future<ImportReport> _importNative(
    Map<String, Object?> map,
    DateTime stamp, {
    Directory? bundle,
  }) async {
    final schema = _intOf(map['schemaVersion']) ?? 0;
    if (schema > kExportSchema) {
      throw BackupException(tr('备份来自更高版本的应用，请先升级再导入'));
    }
    final rawBabies = map['babies'];
    final rawEntries = map['entries'];
    if (rawBabies is! List || rawEntries is! List) {
      throw BackupException(tr('备份缺少宝宝或记录列表'));
    }

    final babies = <Baby>[];
    for (final raw in rawBabies) {
      if (raw is! Map) continue;
      final row = _rowOf(raw);
      final id = row['id'];
      final name = row['name'];
      if (id is! String || id.isEmpty || name is! String) continue;
      babies.add(
        Baby(
          id: id,
          name: name,
          gender: row['gender'] == '男宝' ? '男宝' : '女宝',
          birth: (row['birth'] as String?) ?? '',
          dueDate: (row['due_date'] as String?) ?? '',
          avatarPath: (row['avatar_path'] as String?) ?? '',
          color: (row['color'] as String?) ?? '',
          sortOrder: _intOf(row['sort_order']) ?? babies.length,
        ),
      );
      if (babies.length >= 6) break;
    }
    if (babies.isEmpty) {
      throw BackupException(tr('备份里没有可用的宝宝档案'));
    }
    final babyIds = {for (final b in babies) b.id};
    var currentBabyId = map['currentBabyId'] is String
        ? map['currentBabyId'] as String
        : '';
    if (!babyIds.contains(currentBabyId)) currentBabyId = babies.first.id;

    final entries = <Entry>[];
    final attachments = <Attachment>[];
    final entryIds = <String>{};
    var skippedEntries = 0;
    for (final raw in rawEntries) {
      if (raw is! Map) {
        skippedEntries++;
        continue;
      }
      final row = _rowOf(raw);
      final id = row['id'];
      final babyId = row['baby_id'];
      final category = row['category'];
      final ts = _intOf(row['ts']);
      if (id is! String ||
          id.isEmpty ||
          entryIds.contains(id) ||
          babyId is! String ||
          !babyIds.contains(babyId) ||
          category is! String ||
          ts == null ||
          ts <= 0) {
        skippedEntries++;
        continue;
      }
      final attrs = <String, String>{};
      final rawAttrs = row['attrs'];
      if (rawAttrs is Map) {
        rawAttrs.forEach((k, v) {
          if (k is String && k.isNotEmpty) attrs[k] = '${v ?? ''}';
        });
      }
      // 育儿日以 ts 为准重算，防止手工改过的备份把记录放到错误的日期下。
      row['day_key'] = parentingDayKey(
        DateTime.fromMillisecondsSinceEpoch(ts),
      );
      final entry = Entry.fromMap(row, attrs: attrs);
      entryIds.add(entry.id);
      entries.add(entry);
      final rawAttachments = row['attachments'];
      if (rawAttachments is List) {
        for (final item in rawAttachments) {
          if (item is! Map) continue;
          final a = _rowOf(item);
          final path = a['path'];
          final aId = a['id'];
          if (path is! String || path.isEmpty || aId is! String || aId.isEmpty) {
            continue;
          }
          attachments.add(
            Attachment(
              id: aId,
              entryId: entry.id,
              path: path,
              thumbPath: (a['thumb_path'] as String?) ?? '',
              mime: (a['mime'] as String?) ?? '',
              width: _intOf(a['width']),
              height: _intOf(a['height']),
              bytes: _intOf(a['bytes']),
              createdAt: _intOf(a['created_at']) ?? stamp.millisecondsSinceEpoch,
              // 老备份没有这个字段：默认计入相册，保持旧行为。
              inAlbum: a['in_album'] == null
                  ? true
                  : _intOf(a['in_album']) != 0,
            ),
          );
        }
      }
    }
    if (rawEntries.isNotEmpty && entries.isEmpty) {
      throw BackupException(tr('备份里的记录都无法识别，已取消导入'));
    }

    final custom = <CustomCategory>[];
    final rawCustom = map['customCategories'];
    if (rawCustom is List) {
      for (final raw in rawCustom) {
        if (raw is! Map) continue;
        final row = _rowOf(raw);
        if (row['id'] is! String || row['label'] is! String) continue;
        final presets = <double>[];
        final rawPresets = row['presets'];
        if (rawPresets is List) {
          for (final v in rawPresets) {
            final n = _numOf(v);
            if (n != null) presets.add(n);
          }
        }
        custom.add(CustomCategory.fromMap(row, presets: presets));
        if (custom.length >= kMaxCustomCategories) break;
      }
    }

    final milestones = <Milestone>[];
    final rawMilestones = map['milestones'];
    if (rawMilestones is List) {
      for (final raw in rawMilestones) {
        if (raw is! Map) continue;
        final row = _rowOf(raw);
        final id = row['id'];
        final babyId = row['baby_id'];
        final name = row['name'];
        if (id is! String || name is! String || babyId is! String) continue;
        if (!babyIds.contains(babyId) || name.trim().isEmpty) continue;
        milestones.add(
          Milestone(
            id: id,
            babyId: babyId,
            name: name,
            done: (_intOf(row['done']) ?? 0) == 1,
            date: (row['date'] as String?) ?? '',
            note: (row['note'] as String?) ?? '',
          ),
        );
      }
    }

    final family = <FamilyMember>[];
    final rawFamily = map['familyMembers'];
    if (rawFamily is List) {
      for (final raw in rawFamily) {
        if (raw is! Map) continue;
        final row = _rowOf(raw);
        final id = row['id'];
        final name = row['name'];
        if (id is! String || name is! String || name.trim().isEmpty) continue;
        family.add(
          FamilyMember(
            id: id,
            name: name,
            role: (row['role'] as String?) ?? '',
            share: _intOf(row['share']) ?? 0,
            sortOrder: _intOf(row['sort_order']) ?? family.length,
          ),
        );
      }
    }

    final attrOptions = <AttrOption>[];
    final rawOptions = map['attrOptions'];
    if (rawOptions is List) {
      final seen = <String>{};
      for (final raw in rawOptions) {
        if (raw is! Map) continue;
        final row = _rowOf(raw);
        final categoryKey = row['category_key'];
        final attrId = row['attr_id'];
        final value = row['value'];
        if (categoryKey is! String ||
            categoryKey.isEmpty ||
            attrId is! String ||
            attrId.isEmpty ||
            value is! String ||
            value.isEmpty) {
          continue;
        }
        if (!seen.add('$categoryKey|$attrId|$value')) continue;
        attrOptions.add(
          AttrOption(
            categoryKey: categoryKey,
            attrId: attrId,
            value: value,
            sortOrder: _intOf(row['sort_order']) ?? 0,
            deleted: (_intOf(row['deleted']) ?? 0) == 1,
            createdAt: _intOf(row['created_at']) ?? stamp.millisecondsSinceEpoch,
            updatedAt: _intOf(row['updated_at']) ?? stamp.millisecondsSinceEpoch,
          ),
        );
      }
    }

    final lastUsed = <String, Map<String, LastUsed>>{};
    final rawLastUsed = map['lastUsed'];
    if (rawLastUsed is List) {
      for (final raw in rawLastUsed) {
        if (raw is! Map) continue;
        final row = _rowOf(raw);
        final babyId = row['baby_id'];
        final bucket = row['category'];
        if (babyId is! String || !babyIds.contains(babyId) || bucket is! String) {
          continue;
        }
        final attrs = <String, String>{};
        final rawAttrs = row['attrs'];
        if (rawAttrs is Map) {
          rawAttrs.forEach((k, v) {
            if (k is String && k.isNotEmpty) attrs[k] = '${v ?? ''}';
          });
        }
        lastUsed.putIfAbsent(babyId, () => {})[bucket] = LastUsed(
          type: (row['type'] as String?) ?? '',
          amount: _numOf(row['amount']) ?? 0,
          unit: (row['unit'] as String?) ?? '',
          attrs: attrs,
        );
      }
    }

    final settings = <String, String>{};
    final rawSettings = map['settings'];
    if (rawSettings is Map) {
      rawSettings.forEach((k, v) {
        if (k is String) settings[k] = '${v ?? ''}';
      });
    }
    settings['currentBabyId'] = currentBabyId;

    // 有 zip 时先把照片 / 头像还原到本机，并把路径改写成新位置。
    var restoredFiles = 0;
    var missingFiles = 0;
    String? stagedDir;
    var stagedBabies = babies;
    var stagedAttachments = attachments;
    final warnings = <String>[];
    if (bundle != null) {
      final restoredAvatars = await _restoreAvatars(babies, bundle, stamp);
      stagedBabies = restoredAvatars.items;
      restoredFiles += restoredAvatars.restored;
      for (final name in restoredAvatars.missingNames) {
        warnings.add(
          tr('「{name}」的头像文件不在备份里，已用默认头像', {'name': name}),
        );
      }
      final restored = await _restoreAttachments(attachments, bundle, stamp);
      stagedAttachments = restored.items;
      restoredFiles += restored.restored;
      missingFiles += restored.missing;
      stagedDir = restored.dirName;
    }

    try {
      await _db.transaction((txn) async {
        await _clearAll(txn);
        for (final baby in stagedBabies) {
          await txn.insert('babies', {
            ...baby.toMap(),
            'created_at': stamp.millisecondsSinceEpoch,
            'updated_at': stamp.millisecondsSinceEpoch,
          });
        }
        await _insertSettings(txn, settings);
        await _insertCustom(txn, custom);
        await _insertFamily(txn, family);
        await _insertMilestones(txn, milestones, stamp);
        await _insertEntries(txn, entries);
        for (final item in stagedAttachments) {
          await txn.insert('attachments', item.toMap());
        }
        for (final option in attrOptions) {
          await txn.insert(
            'attr_options',
            option.toMap(),
            conflictAlgorithm: ConflictAlgorithm.replace,
          );
        }
        for (final babyId in lastUsed.keys) {
          for (final entry in lastUsed[babyId]!.entries) {
            await _insertLastUsedRow(
              txn,
              babyId: babyId,
              bucket: entry.key,
              type: entry.value.type,
              amount: entry.value.amount,
              unit: entry.value.unit,
              attrs: entry.value.attrs,
              nowMs: stamp.millisecondsSinceEpoch,
            );
          }
        }
      });
    } catch (e) {
      if (stagedDir != null) {
        // 事务已回滚，顺手删掉这次刚还原的文件，避免留下孤儿。
        try {
          final base = await _store.base();
          final dir = Directory(p.join(base.path, 'attachments', stagedDir));
          if (await dir.exists()) await dir.delete(recursive: true);
        } catch (_) {
          // 清理失败不影响「原数据已保留」。
        }
      }
      throw BackupException(
        tr('导入失败，原数据已保留：{error}', {'error': '$e'}),
      );
    }

    await _pruneAttachments(stagedAttachments, stagedBabies);

    return ImportReport(
      legacy: false,
      sourceVersion: schema,
      babies: stagedBabies.length,
      entries: entries.length,
      milestones: milestones.length,
      customCategories: custom.length,
      familyMembers: family.length,
      skippedEntries: skippedEntries,
      skippedMilestones: 0,
      ignoredAttachmentRefs: 0,
      warnings: warnings,
      restoredFiles: restoredFiles,
      missingFiles: missingFiles,
    );
  }

  // ---- 附件还原 ----

  Future<_RestoredAttachments> _restoreAttachments(
    List<Attachment> attachments,
    Directory bundle,
    DateTime stamp,
  ) async {
    final base = await _store.base();
    final dirName = 'import-${stamp.millisecondsSinceEpoch}';
    final items = <Attachment>[];
    var restored = 0;
    var missing = 0;
    for (final item in attachments) {
      if (!isBundleFileRef(item.path)) {
        missing++;
        continue;
      }
      final source = File(p.join(bundle.path, kBundleFilesDir, item.path));
      if (!await source.exists()) {
        missing++;
        continue;
      }
      final ext = _safeExt(item.path);
      final relative = p.posix.join('attachments', dirName, '${item.id}$ext');
      final target = File(p.join(base.path, relative));
      try {
        await target.parent.create(recursive: true);
        await source.copy(target.path);
      } catch (_) {
        missing++;
        continue;
      }
      var thumbRelative = '';
      if (item.thumbPath.isNotEmpty) {
        if (!isBundleFileRef(item.thumbPath)) {
          missing++;
          continue;
        }
        final thumbSource = File(
          p.join(bundle.path, kBundleFilesDir, item.thumbPath),
        );
        if (await thumbSource.exists()) {
          final rel = p.posix.join(
            'attachments',
            dirName,
            '${item.id}.thumb$ext',
          );
          try {
            await thumbSource.copy(p.join(base.path, rel));
            thumbRelative = rel;
            restored++;
          } catch (_) {
            // 缩略图丢了不影响原图显示，列表会退回原图。
          }
        }
      }
      restored++;
      items.add(
        item.copyWith(
          path: relative,
          thumbPath: thumbRelative,
          bytes: await target.length(),
        ),
      );
    }
    return _RestoredAttachments(items, dirName, restored, missing);
  }

  Future<_RestoredAvatars> _restoreAvatars(
    List<Baby> babies,
    Directory bundle,
    DateTime stamp,
  ) async {
    final base = await _store.base();
    final items = <Baby>[];
    var restored = 0;
    final missingNames = <String>[];
    for (final baby in babies) {
      if (baby.avatarPath.isEmpty) {
        items.add(baby);
        continue;
      }
      if (!isBundleFileRef(baby.avatarPath)) {
        missingNames.add(baby.name);
        items.add(
          Baby(
            id: baby.id,
            name: baby.name,
            gender: baby.gender,
            birth: baby.birth,
            dueDate: baby.dueDate,
            color: baby.color,
            sortOrder: baby.sortOrder,
          ),
        );
        continue;
      }
      final source = File(p.join(bundle.path, kBundleFilesDir, baby.avatarPath));
      if (!await source.exists()) {
        missingNames.add(baby.name);
        items.add(
          Baby(
            id: baby.id,
            name: baby.name,
            gender: baby.gender,
            birth: baby.birth,
            dueDate: baby.dueDate,
            color: baby.color,
            sortOrder: baby.sortOrder,
          ),
        );
        continue;
      }
      final relative = p.posix.join(
        'avatars',
        'import-${stamp.millisecondsSinceEpoch}-${baby.id}${_safeExt(baby.avatarPath)}',
      );
      try {
        final target = File(p.join(base.path, relative));
        await target.parent.create(recursive: true);
        await source.copy(target.path);
        restored++;
        items.add(
          Baby(
            id: baby.id,
            name: baby.name,
            gender: baby.gender,
            birth: baby.birth,
            dueDate: baby.dueDate,
            avatarPath: relative,
            color: baby.color,
            sortOrder: baby.sortOrder,
          ),
        );
      } catch (_) {
        missingNames.add(baby.name);
        items.add(
          Baby(
            id: baby.id,
            name: baby.name,
            gender: baby.gender,
            birth: baby.birth,
            dueDate: baby.dueDate,
            color: baby.color,
            sortOrder: baby.sortOrder,
          ),
        );
      }
    }
    return _RestoredAvatars(items, restored, missingNames);
  }

  /// manifest 中的路径是 `files/` 内的相对路径，只接受 `attachments/` 或 `avatars/`
  /// 下的普通文件，拒绝绝对路径与 `..`，防止拼出临时解压目录之外。
  @visibleForTesting
  static bool isBundleFileRef(String path) {
    if (path.isEmpty || path.startsWith('/') || path.contains('\\')) return false;
    final normalized = p.posix.normalize(path);
    if (normalized == '.' || normalized == '..' || normalized.startsWith('../')) {
      return false;
    }
    final parts = normalized.split('/');
    if (parts.contains('..')) return false;
    return (parts[0] == 'attachments' || parts[0] == 'avatars') && parts.length > 1;
  }

  static String _safeExt(String path) {
    final ext = p.extension(path);
    if (ext.length < 2 || ext.length > 8) return '.jpg';
    return ext;
  }

  /// 导入成功后清掉旧附件与旧头像，避免照片越攒越多。
  Future<void> _pruneAttachments(
    List<Attachment> keepAttachments,
    List<Baby> keepBabies,
  ) async {
    final keep = <String>{
      for (final a in keepAttachments) ...[
        if (a.path.isNotEmpty) a.path,
        if (a.thumbPath.isNotEmpty) a.thumbPath,
      ],
      for (final b in keepBabies)
        if (b.avatarPath.isNotEmpty) b.avatarPath,
    };
    try {
      final base = await _store.base();
      final root = Directory(base.path);
      for (final folder in const ['attachments', 'avatars']) {
        final dir = Directory(p.join(root.path, folder));
        if (!await dir.exists()) continue;
        final files = <File>[];
        final dirs = <Directory>[];
        await for (final entity in dir.list(
          recursive: true,
          followLinks: false,
        )) {
          if (entity is File) {
            files.add(entity);
          } else if (entity is Directory) {
            dirs.add(entity);
          }
        }
        for (final file in files) {
          final relative = p.relative(file.path, from: base.path);
          if (keep.contains(relative)) continue;
          try {
            await file.delete();
          } catch (_) {
            // 单个文件删不掉不影响导入结果。
          }
        }
        dirs.sort((a, b) => b.path.length.compareTo(a.path.length));
        for (final d in dirs) {
          try {
            if (await d.list(followLinks: false).isEmpty) await d.delete();
          } catch (_) {
            // 目录非空或被占用就保留。
          }
        }
      }
    } catch (_) {
      // 清理属于尽力而为，失败不影响已经导入的数据。
    }
  }

  // ---- 落库辅助 ----

  Future<void> _clearAll(DatabaseExecutor txn) async {
    // 先删子表再删父表，避免外键顺序问题。
    await txn.delete('entry_attrs');
    await txn.delete('attachments');
    await txn.delete('entries');
    await txn.delete('last_used_attrs');
    await txn.delete('last_used');
    await txn.delete('attr_options');
    await txn.delete('milestones');
    await txn.delete('custom_category_presets');
    await txn.delete('custom_categories');
    await txn.delete('family_members');
    await txn.delete('settings');
    await txn.delete('babies');
  }

  Future<void> _insertSettings(
    DatabaseExecutor txn,
    Map<String, String> settings,
  ) async {
    for (final entry in settings.entries) {
      await txn.insert(
        'settings',
        {'key': entry.key, 'value': entry.value},
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    }
  }

  Future<void> _insertCustom(
    DatabaseExecutor txn,
    List<CustomCategory> items,
  ) async {
    for (final item in items) {
      await txn.insert(
        'custom_categories',
        item.toMap(),
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
      for (var i = 0; i < item.presets.length; i++) {
        await txn.insert(
          'custom_category_presets',
          {
            'custom_category_id': item.id,
            'value': item.presets[i],
            'sort_order': i,
          },
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }
    }
  }

  Future<void> _insertFamily(
    DatabaseExecutor txn,
    List<FamilyMember> items,
  ) async {
    for (final item in items) {
      await txn.insert('family_members', {
        ...item.toMap(),
        'created_at': DateTime.now().millisecondsSinceEpoch,
      });
    }
  }

  Future<void> _insertMilestones(
    DatabaseExecutor txn,
    List<Milestone> items,
    DateTime stamp,
  ) async {
    for (final item in items) {
      await txn.insert('milestones', {
        'id': item.id,
        'baby_id': item.babyId,
        'name': item.name,
        'done': item.done ? 1 : 0,
        'date': item.date,
        'note': item.note,
        'created_at': stamp.millisecondsSinceEpoch,
        'updated_at': stamp.millisecondsSinceEpoch,
      });
    }
  }

  Future<void> _insertEntries(
    DatabaseExecutor txn,
    List<Entry> items,
  ) async {
    for (final item in items) {
      await txn.insert('entries', item.toMap());
      for (final attr in item.attrs.entries) {
        await txn.insert(
          'entry_attrs',
          {
            'entry_id': item.id,
            'attr_key': attr.key,
            'attr_value': attr.value,
          },
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }
    }
  }

  Future<void> _insertLastUsed(
    DatabaseExecutor txn,
    Map<String, Map<String, LastUsed>> lastUsed,
    DateTime stamp,
  ) async {
    for (final babyId in lastUsed.keys) {
      for (final entry in lastUsed[babyId]!.entries) {
        final value = entry.value;
        await _insertLastUsedRow(
          txn,
          babyId: babyId,
          bucket: entry.key,
          type: value.type,
          amount: value.amount,
          unit: value.unit,
          attrs: value.attrs,
          nowMs: stamp.millisecondsSinceEpoch,
        );
      }
    }
  }

  Future<void> _insertLastUsedRow(
    DatabaseExecutor txn, {
    required String babyId,
    required String bucket,
    required String type,
    required double amount,
    required String unit,
    required Map<String, String> attrs,
    required int nowMs,
  }) async {
    await txn.insert(
      'last_used',
      {
        'baby_id': babyId,
        'category': bucket,
        'type': type,
        'amount': amount,
        'unit': unit,
        'updated_at': nowMs,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
    for (final attr in attrs.entries) {
      await txn.insert(
        'last_used_attrs',
        {
          'baby_id': babyId,
          'category': bucket,
          'attr_key': attr.key,
          'attr_value': attr.value,
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    }
  }

  // ---- 文件辅助 ----

  Future<List<AttrOption>> _readAttrOptions() async {
    final rows = await _db.query(
      'attr_options',
      orderBy: 'category_key, attr_id, sort_order, created_at',
    );
    return [for (final row in rows) AttrOption.fromMap(row)];
  }

  Future<Map<String, String>> _readSettings() async {
    final rows = await _db.query('settings');
    return {
      for (final row in rows)
        row['key'] as String: (row['value'] as String?) ?? '',
    };
  }

  Future<Map<String, Map<String, LastUsed>>> _readLastUsed(
    List<Baby> babies,
  ) async {
    final out = <String, Map<String, LastUsed>>{};
    for (final baby in babies) {
      final rows = await _db.query(
        'last_used',
        where: 'baby_id = ?',
        whereArgs: [baby.id],
      );
      if (rows.isEmpty) continue;
      final attrRows = await _db.query(
        'last_used_attrs',
        where: 'baby_id = ?',
        whereArgs: [baby.id],
      );
      final grouped = <String, Map<String, String>>{};
      for (final a in attrRows) {
        final bucket = (a['category'] as String?) ?? '';
        grouped.putIfAbsent(bucket, () => {})[(a['attr_key'] as String?) ?? ''] =
            (a['attr_value'] as String?) ?? '';
      }
      out[baby.id] = {
        for (final row in rows)
          (row['category'] as String): LastUsed(
            type: (row['type'] as String?) ?? '',
            amount: ((row['amount'] as num?) ?? 0).toDouble(),
            unit: (row['unit'] as String?) ?? '',
            attrs: grouped[(row['category'] as String)] ?? const {},
          ),
      };
    }
    return out;
  }

  Future<String> _writeAvatar(
    String babyId,
    String dataUrl,
    DateTime stamp,
  ) async {
    final comma = dataUrl.indexOf(',');
    if (comma <= 0) throw const FormatException('头像不是 data URL');
    final bytes = base64Decode(dataUrl.substring(comma + 1));
    final base = await _store.base();
    final dir = Directory(p.join(base.path, 'avatars'));
    await dir.create(recursive: true);
    final safe = babyId.replaceAll(RegExp(r'[^A-Za-z0-9_-]'), '');
    final file = File(
      p.join(dir.path, 'import-${stamp.millisecondsSinceEpoch}-$safe.jpg'),
    );
    final tmp = File('${file.path}.tmp');
    try {
      await tmp.writeAsBytes(bytes, flush: true);
      final renamed = await tmp.rename(file.path);
      return renamed.path;
    } catch (e) {
      try {
        if (await tmp.exists()) await tmp.delete();
      } catch (_) {}
      rethrow;
    }
  }

  /// 旧版迁移成功后清理旧附件与不再引用的头像，避免孤儿文件。
  Future<void> _cleanupLegacyFiles(List<String> keepAvatars) async {
    try {
      final base = await _store.base();
      final attachments = Directory(p.join(base.path, 'attachments'));
      if (await attachments.exists()) {
        await attachments.delete(recursive: true);
      }
      final avatars = Directory(p.join(base.path, 'avatars'));
      if (!await avatars.exists()) return;
      final keep = keepAvatars.toSet();
      await for (final entity in avatars.list()) {
        if (entity is File && !keep.contains(entity.path)) {
          try {
            await entity.delete();
          } catch (_) {}
        }
      }
    } catch (_) {
      // 清理尽力而为，不影响导入结果。
    }
  }

  static String _stampText(DateTime d) =>
      '${calendarKey(d)} ${clockOf(d)}';

  static String _numText(double value) {
    final rounded = value == value.roundToDouble();
    return trimNumber(value, decimals: rounded ? 0 : 1);
  }

  static String _csvCell(String value) {
    if (value.contains(',') ||
        value.contains('"') ||
        value.contains('\n') ||
        value.contains('\r')) {
      return '"${value.replaceAll('"', '""')}"';
    }
    return value;
  }

  static Map<String, Object?> _rowOf(Map raw) => {
        for (final entry in raw.entries) '${entry.key}': entry.value,
      };

  static int? _intOf(Object? value) {
    if (value is int) return value;
    if (value is double && value.isFinite) return value.round();
    if (value is String) return int.tryParse(value);
    return null;
  }

  static double? _numOf(Object? value) {
    if (value is num && value.isFinite) return value.toDouble();
    if (value is String) return double.tryParse(value);
    return null;
  }
}

class _RestoredAttachments {
  const _RestoredAttachments(
    this.items,
    this.dirName,
    this.restored,
    this.missing,
  );

  final List<Attachment> items;
  final String dirName;
  final int restored;
  final int missing;
}

class _RestoredAvatars {
  const _RestoredAvatars(this.items, this.restored, this.missingNames);

  final List<Baby> items;
  final int restored;
  final List<String> missingNames;
}
