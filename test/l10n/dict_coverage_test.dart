import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:yayaji/l10n/tr.dart';

/// 「词典键覆盖率」测试。
///
/// 词典以简体中文原文为键，键写错（比如繁体化的键）时 [tr] 查不到，
/// 界面会静默回落成简体，极难在人工点测里发现。这里把 `lib/` 里所有
/// `tr('…')` / `trn(n, '…', '…')` 的字面量源码键全量取出来，
/// 与各语言词典的键做集合比对，缺一条就失败。
void main() {
  test('词典覆盖所有 tr / trn 源码键', () {
    final collected = _collectTrKeys(_dartFilesIn('lib'));

    // 抽取器自己坏掉（正则/解析改错）时不能静默通过。
    expect(
      collected.keys.length,
      greaterThan(800),
      reason: '只抽到 ${collected.keys.length} 条源码键，抽取器可能失效',
    );

    final en = kEnDict.keys.toSet();
    final tw = kTwDict.keys.toSet();

    final enMissing = (collected.keys.difference(en).toList()..sort());
    final twMissing = (collected.keys.difference(tw).toList()..sort());

    expect(
      enMissing,
      isEmpty,
      reason: '英文词典缺少 ${enMissing.length} 条源码键：\n${enMissing.join('\n')}',
    );
    expect(
      twMissing,
      isEmpty,
      reason: '繁中词典缺少 ${twMissing.length} 条源码键：\n${twMissing.join('\n')}',
    );
  });
}

List<File> _dartFilesIn(String root) {
  final dir = Directory(root);
  return dir
      .listSync(recursive: true)
      .whereType<File>()
      .where((f) => f.path.endsWith('.dart'))
      // 词典文件里只有 Map 字面量，没有 tr 调用；tr.dart 是定义处。
      .where((f) => !f.path.contains('/l10n/dicts/'))
      .toList()
    ..sort((a, b) => a.path.compareTo(b.path));
}

/// 抽出所有源码键，并记录无法静态求值（变量参数 / 字符串插值）的调用位置。
({Set<String> keys, List<String> dynamicCalls}) _collectTrKeys(List<File> files) {
  final keys = <String>{};
  final dynamicCalls = <String>[];
  for (final file in files) {
    final scanner = _SourceScanner(file.path, file.readAsStringSync());
    scanner.run();
    keys.addAll(scanner.keys);
    dynamicCalls.addAll(scanner.dynamicCalls);
  }
  return (keys: keys, dynamicCalls: dynamicCalls);
}

class _SourceScanner {
  _SourceScanner(this.path, this.src);

  final String path;
  final String src;
  int i = 0;
  final Set<String> keys = {};
  final List<String> dynamicCalls = [];

  void run() {
    while (i < src.length) {
      final c = src[i];
      if (c == '/' && _at(1) == '/') {
        _skipLineComment();
        continue;
      }
      if (c == '/' && _at(1) == '*') {
        _skipBlockComment();
        continue;
      }
      if (_startsString()) {
        _skipString();
        continue;
      }
      if (_isIdentStart(c)) {
        final start = i;
        while (i < src.length && _isIdentPart(src[i])) {
          i++;
        }
        final word = src.substring(start, i);
        if ((word == 'tr' || word == 'trn') && _at(0) == '(') {
          _readCall(word);
        }
        continue;
      }
      i++;
    }
  }

  void _readCall(String word) {
    final open = i;
    final close = _matchingParen(open);
    if (close < 0) {
      i++;
      return;
    }
    final args = _splitArgs(open + 1, close);
    // tr(文案) 取第 1 个参数；trn(n, 单数, 复数) 取第 2、3 个。
    final wanted = word == 'tr' ? [0] : [1, 2];
    var ok = args.length >= wanted.last + 1;
    final values = <String>[];
    if (ok) {
      for (final index in wanted) {
        final value = _literalValue(args[index]);
        if (value == null) {
          ok = false;
          break;
        }
        values.add(value);
      }
    }
    if (ok) {
      keys.addAll(values);
    } else {
      final line = '\n'.allMatches(src.substring(0, open)).length + 1;
      final snippet = src
          .substring(open, (close + 1).clamp(0, src.length))
          .replaceAll('\n', ' ');
      dynamicCalls.add('$path:$line  $snippet');
    }
    i = close + 1;
  }

  /// 从 `(` 找到配对的 `)`，跳过字符串与注释里的括号。
  int _matchingParen(int open) {
    var depth = 0;
    final saved = i;
    i = open;
    while (i < src.length) {
      final c = src[i];
      if (c == '/' && _at(1) == '/') {
        _skipLineComment();
        continue;
      }
      if (c == '/' && _at(1) == '*') {
        _skipBlockComment();
        continue;
      }
      if (_startsString()) {
        _skipString();
        continue;
      }
      if (c == '(') depth++;
      if (c == ')') {
        depth--;
        if (depth == 0) {
          final end = i;
          i = saved;
          return end;
        }
      }
      i++;
    }
    i = saved;
    return -1;
  }

  /// 按顶层逗号切参数；字符串、括号、花括号里的逗号不切。
  List<String> _splitArgs(int from, int to) {
    final result = <String>[];
    var depth = 0;
    var start = from;
    var j = from;
    while (j < to) {
      final c = src[j];
      if (c == '/' && j + 1 < to && src[j + 1] == '/') {
        final nl = src.indexOf('\n', j);
        j = nl < 0 || nl > to ? to : nl + 1;
        continue;
      }
      if (c == '/' && j + 1 < to && src[j + 1] == '*') {
        final end = src.indexOf('*/', j + 2);
        j = end < 0 || end > to ? to : end + 2;
        continue;
      }
      if (c == "'" || c == '"') {
        j = _skipStringAt(j);
        continue;
      }
      if ((c == 'r' || c == 'R') &&
          j + 1 < to &&
          (src[j + 1] == "'" || src[j + 1] == '"')) {
        j = _skipStringAt(j);
        continue;
      }
      if (c == '(' || c == '[' || c == '{') depth++;
      if (c == ')' || c == ']' || c == '}') depth--;
      if (c == ',' && depth == 0) {
        result.add(src.substring(start, j));
        start = j + 1;
      }
      j++;
    }
    if (src.substring(start, to).trim().isNotEmpty) {
      result.add(src.substring(start, to));
    }
    return result;
  }

  String? _literalValue(String arg) {
    final parser = _LiteralParser(arg);
    final value = parser.parse();
    return value;
  }

  bool _startsString() {
    final c = src[i];
    if (c == "'" || c == '"') return true;
    if ((c == 'r' || c == 'R') && i + 1 < src.length) {
      final n = src[i + 1];
      if ((n == "'" || n == '"') && (i == 0 || !_isIdentPart(src[i - 1]))) {
        return true;
      }
    }
    return false;
  }

  void _skipString() {
    i = _skipStringAt(i);
  }

  int _skipStringAt(int start) {
    var j = start;
    var raw = false;
    if ((src[j] == 'r' || src[j] == 'R') &&
        j + 1 < src.length &&
        (src[j + 1] == "'" || src[j + 1] == '"')) {
      raw = true;
      j++;
    }
    final quote = src[j];
    final triple = src.startsWith(quote * 3, j);
    j += triple ? 3 : 1;
    while (j < src.length) {
      if (!raw && src[j] == r'\') {
        j += 2;
        continue;
      }
      if (triple) {
        if (src.startsWith(quote * 3, j)) return j + 3;
      } else if (src[j] == quote) {
        return j + 1;
      }
      j++;
    }
    return src.length;
  }

  void _skipLineComment() {
    final nl = src.indexOf('\n', i);
    i = nl < 0 ? src.length : nl + 1;
  }

  void _skipBlockComment() {
    final end = src.indexOf('*/', i + 2);
    i = end < 0 ? src.length : end + 2;
  }

  String? _at(int offset) =>
      i + offset < src.length ? src[i + offset] : null;

  static bool _isIdentStart(String c) {
    final code = c.codeUnitAt(0);
    return (code >= 0x41 && code <= 0x5a) ||
        (code >= 0x61 && code <= 0x7a) ||
        c == '_' ||
        c == r'$';
  }

  static bool _isIdentPart(String c) => _isIdentStart(c) || _isDigit(c);

  static bool _isDigit(String c) {
    final code = c.codeUnitAt(0);
    return code >= 0x30 && code <= 0x39;
  }
}

/// 解析「若干个相邻字符串字面量」，返回拼接后的值；不是纯字面量时返回 null。
class _LiteralParser {
  _LiteralParser(this.text);

  final String text;
  int i = 0;
  bool interpolated = false;

  String? parse() {
    _skipWs();
    final buffer = StringBuffer();
    var count = 0;
    while (true) {
      final piece = _string();
      if (piece == null) break;
      buffer.write(piece);
      count++;
      _skipWs();
    }
    if (count == 0 || i != text.length || interpolated) return null;
    return buffer.toString();
  }

  String? _string() {
    if (i >= text.length) return null;
    var raw = false;
    if ((text[i] == 'r' || text[i] == 'R') &&
        i + 1 < text.length &&
        (text[i + 1] == "'" || text[i + 1] == '"')) {
      raw = true;
      i++;
    }
    if (i >= text.length) return null;
    final quote = text[i];
    if (quote != "'" && quote != '"') return null;
    final triple = text.startsWith(quote * 3, i);
    i += triple ? 3 : 1;
    final buffer = StringBuffer();
    while (i < text.length) {
      if (triple && text.startsWith(quote * 3, i)) {
        i += 3;
        return buffer.toString();
      }
      final c = text[i];
      if (!triple && c == quote) {
        i++;
        return buffer.toString();
      }
      if (!raw && c == r'\') {
        i++;
        if (i >= text.length) return buffer.toString();
        final e = text[i];
        i++;
        switch (e) {
          case 'n':
            buffer.write('\n');
          case 'r':
            buffer.write('\r');
          case 't':
            buffer.write('\t');
          case 'b':
            buffer.write('\b');
          case 'f':
            buffer.write('\f');
          case 'v':
            buffer.write('\v');
          case 'u':
            if (i < text.length && text[i] == '{') {
              final end = text.indexOf('}', i);
              if (end < 0) return buffer.toString();
              final code = int.tryParse(text.substring(i + 1, end), radix: 16);
              if (code == null) return buffer.toString();
              buffer.writeCharCode(code);
              i = end + 1;
            } else {
              if (i + 4 > text.length) return buffer.toString();
              final code = int.tryParse(text.substring(i, i + 4), radix: 16);
              if (code == null) return buffer.toString();
              buffer.writeCharCode(code);
              i += 4;
            }
          default:
            // \\ \' \" \$ 等：转义后就是字符本身。
            buffer.write(e);
        }
        continue;
      }
      if (!raw && c == r'$') {
        interpolated = true;
        i++;
        continue;
      }
      if (raw && c == r'$') {
        interpolated = true;
        i++;
        continue;
      }
      buffer.write(c);
      i++;
    }
    // 没找到结束引号：不算字面量。
    return null;
  }

  void _skipWs() {
    while (i < text.length) {
      final c = text[i];
      if (c == ' ' || c == '\t' || c == '\n' || c == '\r') {
        i++;
        continue;
      }
      if (c == '/' && i + 1 < text.length && text[i + 1] == '/') {
        final nl = text.indexOf('\n', i);
        i = nl < 0 ? text.length : nl + 1;
        continue;
      }
      break;
    }
  }
}
