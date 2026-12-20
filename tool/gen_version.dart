/// 版本号的唯一来源是 `pubspec.yaml` 的 `version: X.Y.Z+N`。
///
/// 本脚本把版本名与版本码生成为 `lib/core/version_gen.dart` 常量，
/// 应用内（关于页、备份 manifest）只引用生成的常量，不再手写。
///
/// 用法：
///   dart run tool/gen_version.dart          # 生成 / 更新
///   dart run tool/gen_version.dart --check  # 只校验是否最新，过期返回 1
library;

import 'dart:io';

const _pubspecPath = 'pubspec.yaml';
const _outputPath = 'lib/core/version_gen.dart';

void main(List<String> args) {
  final checkOnly = args.contains('--check');
  final pubspec = File(_pubspecPath);
  if (!pubspec.existsSync()) {
    stderr.writeln('找不到 $_pubspecPath，请在项目根目录运行');
    exit(1);
  }
  final match = RegExp(
    r'^version:\s*([0-9]+(?:\.[0-9]+)*)\+([0-9]+)\s*$',
    multiLine: true,
  ).firstMatch(pubspec.readAsStringSync());
  if (match == null) {
    stderr.writeln('pubspec.yaml 里没有形如 `version: 1.0.0+10000` 的版本号');
    exit(1);
  }
  final name = match.group(1)!;
  final code = int.parse(match.group(2)!);
  final content = _render(name, code);

  final output = File(_outputPath);
  final current = output.existsSync() ? output.readAsStringSync() : '';
  if (current == content) {
    stdout.writeln('版本常量已是最新：$name+$code');
    return;
  }
  if (checkOnly) {
    stderr.writeln(
      '$_outputPath 与 $_pubspecPath 不一致（pubspec: $name+$code）。\n'
      '请运行 `dart run tool/gen_version.dart` 重新生成。',
    );
    exit(1);
  }
  output.parent.createSync(recursive: true);
  output.writeAsStringSync(content);
  stdout.writeln('已生成 $_outputPath：$name+$code');
}

String _render(String name, int code) => '''
// GENERATED CODE - DO NOT MODIFY BY HAND.
//
// 由 `dart run tool/gen_version.dart` 从 pubspec.yaml 生成。
// 改版本号只改 pubspec.yaml 的 `version:`，然后重新运行该脚本。

const String kVersionName = '$name';
const int kVersionCode = $code;
''';
