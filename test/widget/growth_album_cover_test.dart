import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yayaji/data/models/attachment.dart';
import 'package:yayaji/data/models/baby_photo.dart';
import 'package:yayaji/data/attachment/attachment_store.dart';
import 'package:yayaji/features/growth/growth_peek.dart';
import 'package:yayaji/services/widget_bridge.dart';
import 'package:yayaji/state/app_scope.dart';

import '../helpers/test_env.dart';

void main() {
  late TestEnv env;

  setUp(() async {
    env = await createTestEnv();
  });

  tearDown(() async {
    await env.dispose();
  });

  testWidgets('相册大图设为桌面小部件封面后关闭弹窗并提示成功', (tester) async {
    final ts = DateTime(2026, 3, 18, 10).millisecondsSinceEpoch;
    final photos = [
      BabyPhoto(
        attachment: Attachment(
          id: 'cover-photo-1',
          entryId: 'entry-1',
          path: 'attachments/baby-1/entry-1/cover-photo-1.jpg',
          mime: 'image/jpeg',
          createdAt: ts,
        ),
        entryTs: ts,
        category: 'milk',
      ),
    ];
    final store = AttachmentStore();

    late BuildContext pageContext;
    await tester.pumpWidget(
      AppScope(
        state: env.state,
        child: MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) {
                pageContext = context;
                return const SizedBox.shrink();
              },
            ),
          ),
        ),
      ),
    );

    showGrowthAlbum(pageContext, photos: photos, store: store);
    await tester.pumpAndSettle();

    await tester.tap(find.text('3/18'));
    await tester.pumpAndSettle();
    expect(find.text('设为桌面小部件封面'), findsOneWidget);

    await tester.tap(find.text('设为桌面小部件封面'));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 100)),
    );
    await tester.pumpAndSettle();

    expect(find.text('已设为桌面小部件封面'), findsOneWidget);
    expect(find.text('设为桌面小部件封面'), findsNothing);
    expect(env.state.settings[WidgetBridge.coverSettingKey], 'cover-photo-1');

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 300));
  });
}
