import 'package:flutter/material.dart';

import 'bootstrap.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // 入口只负责拉起启动页：隐私同意通过后才会打开数据库并进入应用。
  runApp(const BootstrapApp());
}
