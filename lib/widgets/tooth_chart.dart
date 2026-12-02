import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/theme/tokens.dart';
import '../core/theme/yaya_theme.dart';
import '../l10n/formats.dart';
import '../l10n/tr.dart';

/// 乳牙类型：决定图形（切牙 / 尖牙 / 磨牙）、配色与参考萌出月龄。
enum ToothKind {
  central('中切牙', 6, 12),
  lateral('侧切牙', 9, 16),
  canine('尖牙', 16, 22),
  firstMolar('第一乳磨牙', 13, 19),
  secondMolar('第二乳磨牙', 25, 33);

  const ToothKind(this.label, this.fromMonth, this.toMonth);

  final String label;
  final int fromMonth;
  final int toMonth;

  String get range => fmtMonthRange(fromMonth, toMonth);

  String get shortLabel => switch (this) {
    ToothKind.central => '中切牙',
    ToothKind.lateral => '侧切牙',
    ToothKind.canine => '尖牙',
    ToothKind.firstMolar => '第一磨牙',
    ToothKind.secondMolar => '第二磨牙',
  };
}

/// 一个牙位。名称与数据层 attrs 的取值完全一致，历史记录无需迁移。
class ToothPosition {
  const ToothPosition(
    this.name,
    this.kind, {
    required this.upper,
    required this.childRight,
    required this.index,
  });

  final String name;
  final ToothKind kind;

  /// true = 上颌（上排）；false = 下颌（下排）。
  final bool upper;

  /// true = 孩子自己的右侧（画在屏幕左侧，因为图示是「面对孩子看」）。
  final bool childRight;

  /// 从中线往外的第几颗，1–5。
  final int index;

  String get archLabel => upper ? '上颌' : '下颌';
  String get sideLabel => childRight ? '右' : '左';

  /// 面对孩子时的方位说明，用于长按提示与无障碍朗读。
  String get detail => tr(
    '{name}：孩子的{arch}{side}，从中间数第 {i} 颗（{kind}），一般 {range} 萌出。',
    {
      'name': tr(name),
      'arch': tr(archLabel),
      'side': tr(childRight ? '右侧' : '左侧'),
      'i': index,
      'kind': tr(kind.label),
      'range': kind.range,
    },
  );
}

/// 图示朝向：面对孩子看，所以屏幕左侧是孩子的右侧。
const String kToothChartOrientation = '面对孩子看 · 屏幕左 = 孩子的右';

/// 20 颗乳牙，按「上排从左到右、下排从左到右」的绘制顺序排列。
/// 上排左侧 5 颗是孩子的右侧，右侧 5 颗是孩子的左侧；下排同理。
const List<ToothPosition> kToothChartPositions = [
  ToothPosition('上颌右第二乳磨牙', ToothKind.secondMolar,
      upper: true, childRight: true, index: 5),
  ToothPosition('上颌右第一乳磨牙', ToothKind.firstMolar,
      upper: true, childRight: true, index: 4),
  ToothPosition('上颌右尖牙', ToothKind.canine,
      upper: true, childRight: true, index: 3),
  ToothPosition('上颌右侧切牙', ToothKind.lateral,
      upper: true, childRight: true, index: 2),
  ToothPosition('上颌右中切牙', ToothKind.central,
      upper: true, childRight: true, index: 1),
  ToothPosition('上颌左中切牙', ToothKind.central,
      upper: true, childRight: false, index: 1),
  ToothPosition('上颌左侧切牙', ToothKind.lateral,
      upper: true, childRight: false, index: 2),
  ToothPosition('上颌左尖牙', ToothKind.canine,
      upper: true, childRight: false, index: 3),
  ToothPosition('上颌左第一乳磨牙', ToothKind.firstMolar,
      upper: true, childRight: false, index: 4),
  ToothPosition('上颌左第二乳磨牙', ToothKind.secondMolar,
      upper: true, childRight: false, index: 5),
  ToothPosition('下颌右第二乳磨牙', ToothKind.secondMolar,
      upper: false, childRight: true, index: 5),
  ToothPosition('下颌右第一乳磨牙', ToothKind.firstMolar,
      upper: false, childRight: true, index: 4),
  ToothPosition('下颌右尖牙', ToothKind.canine,
      upper: false, childRight: true, index: 3),
  ToothPosition('下颌右侧切牙', ToothKind.lateral,
      upper: false, childRight: true, index: 2),
  ToothPosition('下颌右中切牙', ToothKind.central,
      upper: false, childRight: true, index: 1),
  ToothPosition('下颌左中切牙', ToothKind.central,
      upper: false, childRight: false, index: 1),
  ToothPosition('下颌左侧切牙', ToothKind.lateral,
      upper: false, childRight: false, index: 2),
  ToothPosition('下颌左尖牙', ToothKind.canine,
      upper: false, childRight: false, index: 3),
  ToothPosition('下颌左第一乳磨牙', ToothKind.firstMolar,
      upper: false, childRight: false, index: 4),
  ToothPosition('下颌左第二乳磨牙', ToothKind.secondMolar,
      upper: false, childRight: false, index: 5),
];

/// 按名称找牙位；历史记录里可能还有别的写法，找不到返回 null。
ToothPosition? toothPositionOf(String name) {
  for (final p in kToothChartPositions) {
    if (p.name == name) return p;
  }
  return null;
}

/// 牙位图：上下牙弓围成一圈，20 颗乳牙按牙型配色，点牙齿即选择。
///
/// 视觉沿用「环形牙位」思路：牙冠朝外、牙颈朝内，未记录只留描边，已记录填实，
/// 已选再加一圈强调色光环；中心标「上牙 / 下牙」，两侧标「右侧 / 左侧」。
/// 方向仍为「面对孩子看」，屏幕左侧是孩子的右侧，不做镜像。
class ToothChart extends StatelessWidget {
  const ToothChart({
    super.key,
    this.selected = const {},
    this.recorded = const {},
    this.onTap,
    this.onLongPress,
    this.onHelp,
    this.height = 206,
    this.tag = 'tooth',
    this.enabled = true,
  });

  final Set<String> selected;

  /// 牙位名 → 已记录日期文案（例如「3 月 2 日」）。
  final Map<String, String> recorded;

  final void Function(String name)? onTap;
  final void Function(String name)? onLongPress;

  /// 右上角「?」：说明朝向与长按用法。
  final VoidCallback? onHelp;

  final double height;
  final String tag;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                tr(kToothChartOrientation),
                style: YayaText.mono(t, 10, color: t.muted),
              ),
            ),
            if (onHelp != null)
              InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: onHelp,
                child: Padding(
                  padding: const EdgeInsets.all(2),
                  child: Icon(
                    Icons.help_outline,
                    size: 15,
                    color: t.muted,
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 2),
        SizedBox(
          height: height,
          child: LayoutBuilder(
            builder: (context, box) {
              final layout = _ToothLayout.compute(box.maxWidth, height);
              return Stack(
                children: [
                  Positioned.fill(
                    child: RepaintBoundary(
                      child: CustomPaint(
                        painter: _ToothPainter(
                          layout: layout,
                          selected: selected,
                          recorded: recorded,
                          tokens: t,
                        ),
                      ),
                    ),
                  ),
                  for (final entry in layout.hitRects.entries)
                    Positioned.fromRect(
                      rect: entry.value,
                      child: Semantics(
                        button: true,
                        selected: selected.contains(entry.key),
                        label: _semanticsLabel(entry.key),
                        child: GestureDetector(
                          key: ValueKey('$tag:${entry.key}'),
                          behavior: HitTestBehavior.opaque,
                          onTap: enabled && onTap != null
                              ? () => onTap!(entry.key)
                              : null,
                          onLongPress: enabled && onLongPress != null
                              ? () => onLongPress!(entry.key)
                              : null,
                          child: const SizedBox.expand(),
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
        ),
        const SizedBox(height: 5),
        _kindLegend(t),
        const SizedBox(height: 4),
        _stateLegend(t),
      ],
    );
  }

  String _semanticsLabel(String name) {
    final date = recorded[name];
    final state = date == null ? tr('未记录') : tr('已记录 {date}', {'date': date});
    final picked = selected.contains(name) ? tr('，已选中') : '';
    return tr('{name}，{state}{picked}', {
      'name': tr(name),
      'state': state,
      'picked': picked,
    });
  }

  Widget _kindLegend(AppTokens t) {
    return Wrap(
      spacing: 12,
      runSpacing: 3,
      children: [
        for (final kind in ToothKind.values)
          _LegendDot(
            color: _kindColor(t, kind),
            filled: true,
            text: tr(kind.shortLabel),
            t: t,
          ),
      ],
    );
  }

  Widget _stateLegend(AppTokens t) {
    return Wrap(
      spacing: 14,
      runSpacing: 4,
      children: [
        _LegendDot(color: null, border: t.borderStrong, text: tr('未记录'), t: t),
        _LegendDot(color: t.measure, filled: true, text: tr('已记录'), t: t),
        _LegendDot(
          color: null,
          border: t.accent,
          text: tr('已选'),
          t: t,
          ring: true,
        ),
      ],
    );
  }
}

/// 牙型配色：五种牙型取主题里五种可分辨的色，深浅主题都自适应。
Color _kindColor(AppTokens t, ToothKind kind) => switch (kind) {
  ToothKind.central => t.accent,
  ToothKind.lateral => t.sun,
  ToothKind.canine => t.measure,
  ToothKind.firstMolar => t.water,
  ToothKind.secondMolar => t.sleep,
};

class _LegendDot extends StatelessWidget {
  const _LegendDot({
    required this.color,
    required this.text,
    required this.t,
    this.border,
    this.filled = false,
    this.ring = false,
  });

  final Color? color;
  final Color? border;
  final String text;
  final AppTokens t;
  final bool filled;
  final bool ring;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 9,
          height: 9,
          decoration: BoxDecoration(
            color: filled ? color : Colors.transparent,
            border: Border.all(
              color: border ?? (color ?? t.borderStrong),
              width: ring ? 1.6 : 1,
            ),
            borderRadius: BorderRadius.circular(3),
          ),
        ),
        const SizedBox(width: 5),
        Text(text, style: YayaText.mono(t, 10, color: t.muted)),
      ],
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// 几何：牙位沿一个扁椭圆排布，上半圈是上牙、下半圈是下牙，牙冠朝外。
// ─────────────────────────────────────────────────────────────────────────────

class _Placement {
  const _Placement({
    required this.pos,
    required this.center,
    required this.rotation,
    required this.width,
    required this.height,
  });

  final ToothPosition pos;
  final Offset center;

  /// 顺时针旋转角（弧度），让牙冠顶端指向椭圆外侧。
  final double rotation;
  final double width;
  final double height;
}

class _ToothLayout {
  _ToothLayout({
    required this.teeth,
    required this.hitRects,
    required this.cx,
    required this.cy,
    required this.rx,
    required this.ry,
  });

  final List<_Placement> teeth;
  final Map<String, Rect> hitRects;
  final double cx;
  final double cy;
  final double rx;
  final double ry;

  static const double _sidePad = 24;
  static const double _edgePad = 4;

  static _ToothLayout compute(double width, double height) {
    final cx = width / 2;
    final cy = height / 2;
    final rx = math.max(52.0, width / 2 - _sidePad - 14);
    // 高度决定纵向半径；再保一个下限，让两侧牙离中线够远，命中区不跨排。
    var ry = math.min(height / 2 - 28, rx * 0.62);
    ry = math.max(ry, 22 / math.sin(20 * math.pi / 180));
    ry = math.min(ry, height / 2 - 18);

    final k = (rx / 131).clamp(0.72, 1.06).toDouble();
    final teeth = <_Placement>[];
    // 横向等距排布，保证每颗牙的命中槽都够宽；纵向按椭圆弧起伏。
    const tMax = 0.94; // ≈ cos(20°)，两端牙略高于/低于中线
    for (final upper in [true, false]) {
      final row = [
        for (final p in kToothChartPositions)
          if (p.upper == upper) p,
      ];
      final n = row.length;
      for (var i = 0; i < n; i++) {
        final t = -tMax + 2 * tMax * i / (n - 1);
        final a = (upper ? -1 : 1) * math.acos(t);
        final size = _sizeOf(row[i].kind, k);
        teeth.add(
          _Placement(
            pos: row[i],
            center: Offset(cx + rx * t, cy + ry * math.sin(a)),
            rotation: a + math.pi / 2,
            width: size.width,
            height: size.height,
          ),
        );
      }
    }

    final hitRects = <String, Rect>{};
    for (final upper in [true, false]) {
      final row = [
        for (final p in teeth)
          if (p.pos.upper == upper) p,
      ]..sort((a, b) => a.center.dx.compareTo(b.center.dx));
      for (var i = 0; i < row.length; i++) {
        final p = row[i];
        final left = i == 0
            ? _edgePad
            : (row[i - 1].center.dx + p.center.dx) / 2;
        final right = i == row.length - 1
            ? width - _edgePad
            : (p.center.dx + row[i + 1].center.dx) / 2;
        const h = 42.0;
        var top = p.center.dy - h / 2;
        var bottom = p.center.dy + h / 2;
        if (upper) {
          bottom = math.min(bottom, cy);
        } else {
          top = math.max(top, cy);
        }
        top = math.max(0.0, top);
        bottom = math.min(height, bottom);
        if (bottom - top < 40) {
          if (upper) {
            top = math.max(0.0, bottom - 40);
          } else {
            bottom = math.min(height, top + 40);
          }
        }
        hitRects[p.pos.name] = Rect.fromLTRB(left, top, right, bottom);
      }
    }

    return _ToothLayout(
      teeth: teeth,
      hitRects: hitRects,
      cx: cx,
      cy: cy,
      rx: rx,
      ry: ry,
    );
  }

  static Size _sizeOf(ToothKind kind, double k) {
    final base = switch (kind) {
      ToothKind.central => const Size(26, 30),
      ToothKind.lateral => const Size(25, 29),
      ToothKind.canine => const Size(23, 29),
      ToothKind.firstMolar => const Size(27, 29),
      ToothKind.secondMolar => const Size(29, 30),
    };
    return Size(base.width * k, base.height * k);
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// 绘制
// ─────────────────────────────────────────────────────────────────────────────

class _ToothPainter extends CustomPainter {
  _ToothPainter({
    required this.layout,
    required this.selected,
    required this.recorded,
    required this.tokens,
  });

  final _ToothLayout layout;
  final Set<String> selected;
  final Map<String, String> recorded;
  final AppTokens tokens;

  @override
  void paint(Canvas canvas, Size size) {
    for (final p in layout.teeth) {
      _paintTooth(canvas, p);
    }
    _paintLabels(canvas, size);
  }

  void _paintTooth(Canvas canvas, _Placement p) {
    final color = _kindColor(tokens, p.pos.kind);
    final isSelected = selected.contains(p.pos.name);
    final isRecorded = recorded.containsKey(p.pos.name);
    final path = _toothPath(p.pos.kind, p.width, p.height);

    canvas.save();
    canvas.translate(p.center.dx, p.center.dy);
    canvas.rotate(p.rotation);

    if (isSelected) {
      canvas.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 5
          ..color = tokens.accent.withValues(alpha: 0.22),
      );
    }

    final fill = isRecorded
        ? color.withValues(alpha: 0.92)
        : color.withValues(alpha: isSelected ? 0.34 : 0.10);
    canvas.drawPath(path, Paint()..color = fill);

    if (isRecorded) {
      // 实心牙给一点左上高光，避免整块死色。
      canvas.save();
      canvas.clipPath(path);
      canvas.drawCircle(
        Offset(-p.width * 0.12, -p.height * 0.18),
        p.width * 0.42,
        Paint()..color = Colors.white.withValues(alpha: 0.16),
      );
      canvas.restore();
    }

    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = isSelected ? 1.6 : 1.3
        ..color = isSelected
            ? tokens.accent
            : isRecorded
            ? Color.lerp(color, tokens.fg, 0.28)!
            : color.withValues(alpha: 0.7),
    );

    canvas.restore();
  }

  Path _toothPath(ToothKind kind, double width, double height) {
    final w = width / 2;
    final h = height / 2;
    final path = Path();
    switch (kind) {
      case ToothKind.central:
      case ToothKind.lateral:
        final cutW = w * 0.86;
        final outW = w * 1.00;
        final neckW = w * 0.58;
        path
          ..moveTo(-cutW, -h * 0.88)
          ..cubicTo(-cutW * 0.92, -h * 0.95, cutW * 0.92, -h * 0.95, cutW,
              -h * 0.88)
          ..cubicTo(outW * 0.98, -h * 0.55, outW * 0.90, h * 0.10, neckW * 1.05,
              h * 0.82)
          ..cubicTo(neckW * 0.56, h * 0.96, -neckW * 0.56, h * 0.96, -neckW,
              h * 0.82)
          ..cubicTo(-outW * 0.90, h * 0.10, -outW * 0.98, -h * 0.55, -cutW,
              -h * 0.88)
          ..close();
      case ToothKind.canine:
        final cutW = w * 0.66;
        final outW = w * 0.98;
        final neckW = w * 0.58;
        path
          ..moveTo(-cutW, -h * 0.55)
          ..cubicTo(-cutW * 0.80, -h * 0.80, -w * 0.24, -h * 0.90, 0,
              -h * 0.99)
          ..cubicTo(w * 0.24, -h * 0.90, cutW * 0.80, -h * 0.80, cutW,
              -h * 0.55)
          ..cubicTo(outW * 1.02, -h * 0.18, outW * 0.92, h * 0.30, neckW * 1.08,
              h * 0.84)
          ..cubicTo(neckW * 0.55, h * 0.97, -neckW * 0.55, h * 0.97, -neckW,
              h * 0.84)
          ..cubicTo(-outW * 0.92, h * 0.30, -outW * 1.02, -h * 0.18, -cutW,
              -h * 0.55)
          ..close();
      case ToothKind.firstMolar:
      case ToothKind.secondMolar:
        final cutW = w * 0.84;
        final outW = w * 1.00;
        final top = -h * 0.86;
        final bot = h * 0.86;
        final cusp = h * 0.24;
        path
          ..moveTo(-cutW, top)
          ..cubicTo(-cutW * 0.82, top - cusp * 0.55, -w * 0.46,
              top - cusp * 1.15, -w * 0.24, top - cusp * 0.18)
          ..cubicTo(-w * 0.12, top + cusp * 0.10, w * 0.12, top + cusp * 0.10,
              w * 0.24, top - cusp * 0.18)
          ..cubicTo(w * 0.46, top - cusp * 1.15, cutW * 0.82, top - cusp * 0.55,
              cutW, top)
          ..cubicTo(outW * 1.02, top + h * 0.30, outW, bot * 0.50, outW * 0.96,
              bot)
          ..cubicTo(outW * 0.86, bot + cusp * 0.26, outW * 0.62,
              bot + cusp * 0.06, outW * 0.44, bot - cusp * 0.02)
          ..cubicTo(outW * 0.24, bot + cusp * 0.04, -outW * 0.24,
              bot + cusp * 0.04, -outW * 0.44, bot - cusp * 0.02)
          ..cubicTo(-outW * 0.62, bot + cusp * 0.06, -outW * 0.86,
              bot + cusp * 0.26, -outW * 0.96, bot)
          ..cubicTo(-outW, bot * 0.50, -outW * 1.02, top + h * 0.30, -cutW, top)
          ..close();
    }
    return path;
  }

  void _paintLabels(Canvas canvas, Size size) {
    _textCentered(canvas, tr('上牙'), Offset(layout.cx, layout.cy - layout.ry * 0.42),
        size: 10.5, weight: FontWeight.w600);
    _textCentered(canvas, tr('下牙'), Offset(layout.cx, layout.cy + layout.ry * 0.42),
        size: 10.5, weight: FontWeight.w600);
    _textCentered(
      canvas,
      tr('右侧'),
      Offset(layout.cx - layout.rx - 14, layout.cy),
      size: 9.5,
    );
    _textCentered(
      canvas,
      tr('左侧'),
      Offset(layout.cx + layout.rx + 14, layout.cy),
      size: 9.5,
    );
  }

  void _textCentered(
    Canvas canvas,
    String text,
    Offset center, {
    double size = 10,
    FontWeight weight = FontWeight.w400,
  }) {
    final painter = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          color: tokens.muted,
          fontSize: size,
          fontWeight: weight,
          fontFamily: AppFonts.body,
          height: 1.2,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    painter.paint(
      canvas,
      Offset(center.dx - painter.width / 2, center.dy - painter.height / 2),
    );
  }

  @override
  bool shouldRepaint(_ToothPainter old) =>
      old.selected != selected ||
      old.recorded != recorded ||
      old.layout != layout ||
      old.tokens != tokens;
}
