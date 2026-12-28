import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive_io.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yayaji/data/attachment/attachment_store.dart';
import 'package:yayaji/data/categories.dart';
import 'package:yayaji/data/dao/attachment_dao.dart';
import 'package:yayaji/data/transfer/backup_service.dart';

import '../helpers/test_env.dart';

AttachmentStore storeAt(String path) =>
    AttachmentStore(baseDirectory: () async => Directory(path));

Future<TestEnv> envAt(String tmp, String name, {DateTime? now}) async =>
    createTestEnv(
      now: now,
      path: '$tmp/$name.db',
      attachmentStore: storeAt('$tmp/$name'),
    );

Uint8List bytesOf(int length, int fill) =>
    Uint8List.fromList(List<int>.filled(length, fill));

void main() {
  final now = DateTime(2026, 3, 18, 20, 30);

  test('完整备份把照片与缩略图一起打包，换机导入后文件与引用都在', () async {
    final tmp = await Directory.systemTemp.createTemp('yayaji-bundle');
    addTearDown(() => tmp.delete(recursive: true));

    final src = await envAt(tmp.path, 'src', now: now);
    addTearDown(src.dispose);
    final entry = await src.state.quickAdd(kCategories['milk']!);
    final photo = await src.state.attachmentStore.putPhoto(
      bytes: bytesOf(4096, 7),
      thumbBytes: bytesOf(512, 8),
      babyId: src.state.baby!.id,
      entryId: entry.id,
      width: 1600,
      height: 1200,
      now: now,
    );
    await AttachmentDao(src.db.db).insertAll([photo]);

    final bundle = await src.state.exportBundle();
    expect(bundle.entries, src.state.totalEntries);
    expect(bundle.files, 2, reason: '原图 + 缩略图');
    expect(bundle.missingFiles, 0);
    expect(File(bundle.path).existsSync(), isTrue);
    expect(bundle.bytes, greaterThan(0));

    final dst = await envAt(tmp.path, 'dst', now: now);
    addTearDown(dst.dispose);
    final report = await dst.state.importBackupFile(bundle.path);

    expect(report.restoredFiles, 2);
    expect(report.missingFiles, 0);
    expect(report.entries, src.state.totalEntries);
    expect(dst.state.totalEntries, src.state.totalEntries);
    expect(dst.state.baby!.name, src.state.baby!.name);

    final items = await AttachmentDao(dst.db.db).all();
    expect(items.length, 1);
    expect(items.single.entryId, entry.id);
    // 路径换成了本机的新位置，不是原来那台机器的路径。
    expect(items.single.path, isNot(photo.path));
    expect(items.single.path, startsWith('attachments/import-'));
    expect(items.single.bytes, 4096);
    expect(await dst.state.attachmentStore.exists(items.single.path), isTrue);
    expect(await dst.state.attachmentStore.exists(items.single.thumbPath), isTrue);
    expect(
      await File(await dst.state.attachmentStore.absolutePath(items.single.path)).readAsBytes(),
      bytesOf(4096, 7),
      reason: '照片字节要原样还原',
    );
  });

  test('导出时有照片已不在本机：数量如实告知，导入后对应引用被跳过', () async {
    final tmp = await Directory.systemTemp.createTemp('yayaji-bundle-miss');
    addTearDown(() => tmp.delete(recursive: true));

    final src = await envAt(tmp.path, 'src', now: now);
    addTearDown(src.dispose);
    final entry = await src.state.quickAdd(kCategories['milk']!);
    final photo = await src.state.attachmentStore.putPhoto(
      bytes: bytesOf(1024, 1),
      thumbBytes: bytesOf(128, 2),
      babyId: src.state.baby!.id,
      entryId: entry.id,
      now: now,
    );
    await AttachmentDao(src.db.db).insertAll([photo]);
    await File(await src.state.attachmentStore.absolutePath(photo.path)).delete();
    await File(await src.state.attachmentStore.absolutePath(photo.thumbPath)).delete();

    final bundle = await src.state.exportBundle();
    expect(bundle.files, 0);
    expect(bundle.missingFiles, 1);
    expect(bundle.entries, src.state.totalEntries);

    final dst = await envAt(tmp.path, 'dst', now: now);
    addTearDown(dst.dispose);
    final report = await dst.state.importBackupFile(bundle.path);
    expect(report.restoredFiles, 0);
    expect(report.missingFiles, 1);
    expect(report.skippedText, contains('没有找到'));
    expect(await AttachmentDao(dst.db.db).all(), isEmpty);
  });

  test('坏的 zip / 不是备份的 zip：整体拒绝，原数据一条不动', () async {
    final tmp = await Directory.systemTemp.createTemp('yayaji-bundle-bad');
    addTearDown(() => tmp.delete(recursive: true));

    final env = await envAt(tmp.path, 'only', now: now);
    addTearDown(env.dispose);
    final before = env.state.totalEntries;
    final name = env.state.baby!.name;

    final notZip = File('${tmp.path}/broken.zip')
      ..writeAsBytesSync([0x50, 0x4B, 0x03, 0x04, 1, 2, 3]);
    await expectLater(
      env.state.importBackupFile(notZip.path),
      throwsA(isA<BackupException>()),
    );

    final notBackup = File('${tmp.path}/plain.zip')
      ..writeAsBytesSync([0x50, 0x4B, 0x03, 0x04, 0, 0, 0, 0]);
    await expectLater(
      env.state.importBackupFile(notBackup.path),
      throwsA(isA<BackupException>()),
    );

    expect(env.state.totalEntries, before);
    expect(env.state.baby!.name, name);
  });

  test('纯 JSON 文件也能按文件路径导入', () async {
    final tmp = await Directory.systemTemp.createTemp('yayaji-json-file');
    addTearDown(() => tmp.delete(recursive: true));

    final src = await envAt(tmp.path, 'src', now: now);
    addTearDown(src.dispose);
    final text = await src.state.backup.exportJson(now: now);
    final file = File('${tmp.path}/data.json')..writeAsStringSync(text);

    final dst = await envAt(tmp.path, 'dst', now: now);
    addTearDown(dst.dispose);
    final report = await dst.state.importBackupFile(file.path);
    expect(report.legacy, isFalse);
    expect(report.entries, src.state.totalEntries);
    expect(dst.state.totalEntries, src.state.totalEntries);
  });

  test('zip 使用盘符绕过的条目也被拒绝，原数据不动', () async {
    final tmp = await Directory.systemTemp.createTemp('yayaji-bundle-drive');
    addTearDown(() => tmp.delete(recursive: true));

    final env = await envAt(tmp.path, 'only', now: now);
    addTearDown(env.dispose);
    final before = env.state.totalEntries;

    final zip = File('${tmp.path}/drive.zip');
    final encoder = ZipFileEncoder();
    encoder.create(zip.path);
    encoder.addFile(
      File('${tmp.path}/payload.json')
        ..writeAsStringSync('{"format":"yayaji.export","schemaVersion":1}'),
      'C:/escaped.json',
    );
    await encoder.close();

    await expectLater(
      env.state.importBackupFile(zip.path),
      throwsA(isA<BackupException>()),
    );
    expect(env.state.totalEntries, before);
    expect(File('${tmp.path}/escaped.json').existsSync(), isFalse);
  });

  test('zip 路径穿越条目被拒绝，原数据不动', () async {
    final tmp = await Directory.systemTemp.createTemp('yayaji-bundle-traversal');
    addTearDown(() => tmp.delete(recursive: true));

    final env = await envAt(tmp.path, 'only', now: now);
    addTearDown(env.dispose);
    final before = env.state.totalEntries;

    final zip = File('${tmp.path}/traversal.zip');
    final encoder = ZipFileEncoder();
    encoder.create(zip.path);
    encoder.addFile(
      File('${tmp.path}/payload.json')
        ..writeAsStringSync('{"format":"yayaji.export","schemaVersion":1}'),
      'files/../../escaped.json',
    );
    await encoder.close();

    await expectLater(
      env.state.importBackupFile(zip.path),
      throwsA(isA<BackupException>()),
    );
    expect(env.state.totalEntries, before);
    expect(File('${tmp.path}/escaped.json').existsSync(), isFalse);
  });

  test('manifest 里的附件/头像路径带 .. 或绝对路径时不会被还原', () {
    expect(BackupService.isBundleFileRef('attachments/import-1/a.jpg'), isTrue);
    expect(BackupService.isBundleFileRef('avatars/import-1.png'), isTrue);
    expect(BackupService.isBundleFileRef('attachments/../secret.txt'), isFalse);
    expect(BackupService.isBundleFileRef('attachments/../../secret.txt'), isFalse);
    expect(BackupService.isBundleFileRef('/secret.txt'), isFalse);
    expect(BackupService.isBundleFileRef('secret.txt'), isFalse);
    expect(BackupService.isBundleFileRef('files/attachments/a.jpg'), isFalse);
    expect(BackupService.isBundleFileRef('backup.json'), isFalse);
    expect(BackupService.isBundleFileRef('attachments\\..\\secret.txt'), isFalse);
  });
}
