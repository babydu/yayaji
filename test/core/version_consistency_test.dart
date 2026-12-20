import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:yayaji/core/app_info.dart';

/// 版本号单一来源校验：pubspec.yaml 是唯一手写处，
/// lib/core/version_gen.dart 由 `dart run tool/gen_version.dart` 生成，
/// docs/version.json 由站点脚本同步。三处必须一致。
void main() {
  test('pubspec、生成常量、站点版本文件三处一致', () {
    final pubspec = File('pubspec.yaml').readAsStringSync();
    final match = RegExp(
      r'^version:\s*([0-9][\w.\-]*)\+(\d+)\s*$',
      multiLine: true,
    ).firstMatch(pubspec);
    expect(match, isNotNull, reason: 'pubspec.yaml 缺少 `version: X.Y.Z+N`');

    final pubVersion = match!.group(1)!;
    final pubCode = int.parse(match.group(2)!);

    // 生成常量：应用内所有版本展示与备份 manifest 都读这两个值。
    expect(kAppVersion, pubVersion);
    expect(kAppVersionCode, pubCode);

    final generated = File('lib/core/version_gen.dart').readAsStringSync();
    expect(
      generated.contains("const String kVersionName = '$pubVersion';"),
      isTrue,
      reason: 'lib/core/version_gen.dart 过期，请运行 `dart run tool/gen_version.dart`',
    );
    expect(
      generated.contains('const int kVersionCode = $pubCode;'),
      isTrue,
      reason: 'lib/core/version_gen.dart 过期，请运行 `dart run tool/gen_version.dart`',
    );

    final site = jsonDecode(File('docs/version.json').readAsStringSync()) as Map;
    expect(site['version'], pubVersion, reason: 'docs/version.json 的 version 过期');
    expect(
      site['version_code'],
      pubCode,
      reason: 'docs/version.json 的 version_code 过期',
    );
  });

  test('版本展示串带 v 前缀', () {
    expect(kAppVersionLabel, 'v$kAppVersion');
  });
}
