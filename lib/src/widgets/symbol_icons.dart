/// Elle çizilen simgeler: yandan araç (bagaj), pervane (klima), rota.
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Yandan araç; [open] iken bagaj kapağı kalkık.
class CarSideSymbol extends StatelessWidget {
  const CarSideSymbol({super.key, required this.open, required this.color});

  final bool open;
  final Color color;

  @override
  Widget build(BuildContext context) =>
      CustomPaint(size: const Size(54, 36), painter: _CarSide(open, color));
}

/// Pervane; kapalıyken yanında termometre, açıkken rüzgâr çizgileri.
class FanSymbol extends StatelessWidget {
  const FanSymbol({super.key, required this.on, required this.color});

  final bool on;
  final Color color;

  @override
  Widget build(BuildContext context) =>
      CustomPaint(size: const Size(48, 40), painter: _Fan(on, color));
}

/// Uçlarında nokta olan S biçimli rota simgesi.
class RouteSymbol extends StatelessWidget {
  const RouteSymbol({super.key, required this.size, required this.color});

  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) =>
      CustomPaint(size: Size.square(size), painter: _Route(color));
}

Paint _line(Color color, double width) => Paint()
  ..style = PaintingStyle.stroke
  ..strokeWidth = width
  ..strokeCap = StrokeCap.round
  ..strokeJoin = StrokeJoin.round
  ..color = color;

class _CarSide extends CustomPainter {
  _CarSide(this.open, this.color);

  final bool open;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 54, size.height / 36);
    final p = _line(color, 2.6);
    final body = Path()
      ..moveTo(9, 28)
      ..lineTo(4, 27)
      ..lineTo(3, 20)
      ..quadraticBezierTo(6, 17, 14, 16)
      ..lineTo(23, 9)
      ..lineTo(40, 9)
      ..lineTo(48, 17)
      ..lineTo(51, 20)
      ..lineTo(50, 27)
      ..lineTo(46, 28)
      ..moveTo(36, 28)
      ..lineTo(19, 28)
      ..moveTo(15, 16)
      ..lineTo(47, 16);
    canvas.drawPath(body, p);
    canvas.drawCircle(const Offset(14, 28), 4.5, p);
    canvas.drawCircle(const Offset(41, 28), 4.5, p);
    if (open) {
      final hatch = Path()
        ..moveTo(40, 9)
        ..lineTo(52, 2)
        ..lineTo(46, 2);
      canvas.drawPath(hatch, p);
    }
  }

  @override
  bool shouldRepaint(_CarSide old) => old.open != open || old.color != color;
}

class _Fan extends CustomPainter {
  _Fan(this.on, this.color);

  final bool on;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 48, size.height / 40);
    final p = _line(color, 2.6);
    const c = Offset(17, 20);
    for (var i = 0; i < 4; i++) {
      canvas.save();
      canvas.translate(c.dx, c.dy);
      canvas.rotate(i * math.pi / 2 - .35);
      final blade = Path()
        ..moveTo(3, -2)
        ..cubicTo(6, -19, 19, -13, 14, -5)
        ..quadraticBezierTo(10, -1, 4, 0);
      canvas.drawPath(blade, p);
      canvas.restore();
    }
    canvas.drawCircle(c, 3.6, p);
    if (on) {
      final wind = Path()
        ..moveTo(34, 18)
        ..lineTo(47, 18)
        ..moveTo(36, 12)
        ..quadraticBezierTo(45, 14, 43, 8)
        ..moveTo(36, 25)
        ..quadraticBezierTo(45, 23, 43, 30);
      canvas.drawPath(wind, p);
    } else {
      canvas.drawLine(const Offset(41, 12), const Offset(41, 27), p);
      canvas.drawCircle(const Offset(41, 31), 3.6, p);
    }
  }

  @override
  bool shouldRepaint(_Fan old) => old.on != on || old.color != color;
}

class _Route extends CustomPainter {
  _Route(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width;
    final path = Path()
      ..moveTo(s * .18, s * .84)
      ..lineTo(s * .18, s * .30)
      ..arcToPoint(Offset(s * .50, s * .30), radius: Radius.circular(s * .16))
      ..lineTo(s * .50, s * .70)
      ..arcToPoint(
        Offset(s * .82, s * .70),
        radius: Radius.circular(s * .16),
        clockwise: false,
      )
      ..lineTo(s * .82, s * .16);
    canvas.drawPath(path, _line(color, s * .11));
    final dot = Paint()..color = color;
    canvas.drawCircle(Offset(s * .18, s * .84), s * .12, dot);
    canvas.drawCircle(Offset(s * .82, s * .16), s * .12, dot);
  }

  @override
  bool shouldRepaint(_Route old) => old.color != color;
}
