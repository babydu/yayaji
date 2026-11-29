import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yayangji/core/theme/tokens.dart';

void main() {
  test('四套主题 id 唯一且与 settings 取值一致', () {
    expect(AppTokens.all.map((t) => t.id).toList(),
        ['light', 'cool', 'night', 'forest']);
    expect(AppTokens.all.map((t) => t.name).toList(),
        ['暖砂', '青岚', '夜览', '松影']);
  });

  test('跟随系统：浅色暖砂，深色夜览', () {
    expect(AppTokens.resolve('auto', Brightness.light).id, 'light');
    expect(AppTokens.resolve('auto', Brightness.dark).id, 'night');
  });

  test('显式主题不被系统亮度覆盖', () {
    expect(AppTokens.resolve('forest', Brightness.light).id, 'forest');
    expect(AppTokens.resolve('cool', Brightness.dark).id, 'cool');
  });

  test('未知主题回退到暖砂', () {
    expect(AppTokens.resolve('nope', Brightness.dark).id, 'light');
  });

  test('类别色与深浅色标记', () {
    expect(AppTokens.sand.category('sleep'), AppTokens.sand.sleep);
    expect(AppTokens.night.category('unknown'), AppTokens.night.accent);
    expect(AppTokens.night.isDark, isTrue);
    expect(AppTokens.cool.isDark, isFalse);
    expect(AppTokens.sand.accentSoft.a, closeTo(0.14, 0.001));
    expect(AppTokens.night.accentSoft.a, closeTo(0.22, 0.001));
  });
}
