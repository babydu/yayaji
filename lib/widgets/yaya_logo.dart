import 'package:flutter/material.dart';

/// 品牌 logo：与 `assets/images/app_icon.png` 一致的芽苗标识。
///
/// 用 CustomPaint 画出来而不是直接贴图：小尺寸下更清晰，不依赖资源解码，
/// golden 截图也稳定（测试环境里 Image.asset 常常赶不上解码）。
class YayaLogo extends StatefulWidget {
  const YayaLogo({
    super.key,
    this.size = 26,
    required this.onTap,
    this.onLongPress,
  });

  final double size;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;

  @override
  State<YayaLogo> createState() => _YayaLogoState();
}

class _YayaLogoState extends State<YayaLogo> {
  bool _pressed = false;

  void _setPressed(bool value) {
    if (_pressed == value) return;
    setState(() => _pressed = value);
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: '芽芽记 · 回首页',
      hint: widget.onLongPress == null ? null : '长按查看成长一瞥',
      onTap: widget.onTap,
      onLongPress: widget.onLongPress,
      child: ExcludeSemantics(
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: (_) => _setPressed(true),
          onTapUp: (_) => _setPressed(false),
          onTapCancel: () => _setPressed(false),
          onLongPressStart: (_) => _setPressed(false),
          onTap: widget.onTap,
          onLongPress: widget.onLongPress,
          child: AnimatedScale(
            scale: _pressed ? 0.9 : 1,
            duration: const Duration(milliseconds: 90),
            curve: Curves.easeOut,
            child: CustomPaint(
              size: Size.square(widget.size),
              painter: const _LogoPainter(),
            ),
          ),
        ),
      ),
    );
  }
}

class _LogoPainter extends CustomPainter {
  const _LogoPainter();

  // 品牌色固定，不随主题变化：logo 认的是同一枚标，不是主题色块。
  static const Color _bg = Color(0xFFA9562E);
  static const Color _disc = Color(0xFFFCF7F0);
  static const Color _sprout = Color(0xFF4A2414);

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.shortestSide;
    final rect = Offset.zero & Size.square(s);
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, Radius.circular(s * 0.3)),
      Paint()..color = _bg,
    );

    canvas.drawCircle(
      Offset(s / 2, s / 2),
      s * 0.5 - s * 0.075,
      Paint()..color = _disc,
    );

    final stem = Paint()
      ..color = _sprout
      ..strokeWidth = s * 0.06
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(Offset(s * 0.5, s * 0.40), Offset(s * 0.5, s * 0.74), stem);

    _leaf(canvas, Offset(s * 0.385, s * 0.415), s * 0.23, s * 0.19, -0.45);
    _leaf(canvas, Offset(s * 0.615, s * 0.415), s * 0.23, s * 0.19, 0.45);
  }

  void _leaf(Canvas canvas, Offset center, double w, double h, double angle) {
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(angle);
    canvas.drawOval(
      Rect.fromCenter(center: Offset.zero, width: w, height: h),
      Paint()..color = _sprout,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _LogoPainter oldDelegate) => false;
}
