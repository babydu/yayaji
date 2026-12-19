import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';

/// 隐私同意状态的本地记录。
///
/// 单独存一个文件而不是写进业务数据库：未同意前不能初始化数据库，
/// 但仍需要记住上次的选择；只存隐私政策的版本号，便于政策更新后重新征得同意。
class ConsentStore {
  ConsentStore({Future<Directory> Function()? directory})
    : _directory = directory ?? getApplicationSupportDirectory;

  final Future<Directory> Function() _directory;

  static const String fileName = 'consent.json';
  static const String versionKey = 'privacyVersion';

  /// 已同意的隐私政策版本；没有记录或读取失败时返回 null（按未同意处理）。
  Future<String?> readAcceptedVersion() async {
    try {
      final file = File('${(await _directory()).path}/$fileName');
      if (!await file.exists()) return null;
      final raw = jsonDecode(await file.readAsString());
      if (raw is Map && raw[versionKey] is String) {
        return raw[versionKey] as String;
      }
    } catch (_) {
      // 文件损坏或目录不可用时重新询问一次，不阻断启动。
    }
    return null;
  }

  Future<void> accept(String version) async {
    try {
      final dir = await _directory();
      await dir.create(recursive: true);
      await File('${dir.path}/$fileName').writeAsString(
        jsonEncode({
          versionKey: version,
          'acceptedAt': DateTime.now().toIso8601String(),
        }),
      );
    } catch (_) {
      // 写失败不影响本次使用，下次启动会再询问一次。
    }
  }
}
