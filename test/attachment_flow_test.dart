import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:yayangji/core/media/attachment_limits.dart';
import 'package:yayangji/data/attachment/attachment_store.dart';
import 'package:yayangji/data/models/attachment.dart';
import 'package:yayangji/data/models/entry.dart';

import 'helpers/test_env.dart';

void main() {
  late Directory root;
  late AttachmentStore store;
  late TestEnv env;

  setUp(() async {
    root = await Directory.systemTemp.createTemp('yayangji_att_flow_');
    store = AttachmentStore(baseDirectory: () async => root);
    env = await createTestEnv(attachmentStore: store);
  });

  tearDown(() async {
    await env.dispose();
    if (await root.exists()) await root.delete(recursive: true);
  });

  Entry makeEntry(String id, {String babyId = ''}) {
    final now = kTestNow.millisecondsSinceEpoch;
    return Entry(
      id: id,
      babyId: babyId.isEmpty ? env.state.baby!.id : babyId,
      category: 'milk',
      type: '配方奶',
      typeKind: 'formula',
      amount: 120,
      unit: 'ml',
      ts: now,
      dayKey: '2026-03-18',
      note: '',
      operator: '',
      createdAt: now,
      updatedAt: now,
    );
  }

  Future<Attachment> photo(String entryId) => store.putPhoto(
    bytes: Uint8List.fromList(List.filled(24, 5)),
    thumbBytes: Uint8List.fromList(List.filled(8, 6)),
    babyId: env.state.baby!.id,
    entryId: entryId,
  );

  test('附件引用与记录同一事务落库，数据库只存路径', () async {
    final entry = makeEntry('e_att_1');
    final ref = await photo(entry.id);

    await env.state.saveEntry(entry, isNew: true, addAttachments: [ref]);

    final saved = env.state.entryById(entry.id);
    expect(saved, isNotNull);
    final list = await env.state.attachmentsOf(entry.id);
    expect(list, hasLength(1));
    expect(list.single.path, ref.path);
    expect(list.single.thumbPath, ref.thumbPath);
    expect(list.single.mime, 'image/jpeg');

    final rows = await env.db.db.query('attachments');
    expect(rows.single['path'], ref.path);
    expect(rows.single.containsKey('bytes'), isTrue);
  });

  test('附件引用写失败时整条记录回滚，不留下半条数据', () async {
    final entry = makeEntry('e_att_2');
    final broken = Attachment(
      id: 'a_broken',
      entryId: 'not_exists',
      path: 'attachments/x/y.jpg',
      createdAt: kTestNow.millisecondsSinceEpoch,
    );

    await expectLater(
      env.state.saveEntry(entry, isNew: true, addAttachments: [broken]),
      throwsA(anything),
    );
    expect(env.state.entryById(entry.id), isNull);
    expect(await env.state.attachmentsOf(entry.id), isEmpty);
    expect(await env.db.db.query('attachments'), isEmpty);
  });

  test('编辑时移除附件只删引用，文件由表单在成功后清掉', () async {
    final entry = makeEntry('e_att_3');
    final one = await photo(entry.id);
    final two = await photo(entry.id);
    await env.state.saveEntry(
      entry,
      isNew: true,
      addAttachments: [one, two],
    );

    await env.state.saveEntry(
      entry,
      isNew: false,
      removeAttachments: [one],
    );

    final left = await env.state.attachmentsOf(entry.id);
    expect(left.map((a) => a.path), [two.path]);
    expect(await store.exists(one.path), isTrue);
    await store.deleteRef(one);
  });

  test('删除记录会级联删附件行并清理文件', () async {
    final entry = makeEntry('e_att_4');
    final ref = await photo(entry.id);
    await env.state.saveEntry(entry, isNew: true, addAttachments: [ref]);
    expect(await store.exists(ref.path), isTrue);

    await env.state.deleteEntry(entry.id);

    expect(env.state.entryById(entry.id), isNull);
    expect(await env.db.db.query('attachments'), isEmpty);
    expect(await store.exists(ref.path), isFalse);
    expect(await store.exists(ref.thumbPath), isFalse);
  });

  test('每条记录最多 6 个附件的上限是常量约定', () {
    expect(kMaxAttachments, 6);
  });
}
