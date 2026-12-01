import 'package:flutter/material.dart';

/// Draws the SyncLeaf leaf mark from two outlined paths.
class LeafIcon extends StatelessWidget {
  const LeafIcon({
    super.key,
    this.size = 44,
    this.color = const Color(0xFFB8ED75),
    this.strokeWidth = 2,
  });

  final double size;
  final Color color;
  final double strokeWidth;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _LeafPainter(color: color, strokeWidth: strokeWidth),
      ),
    );
  }
}

class _LeafPainter extends CustomPainter {
  const _LeafPainter({required this.color, required this.strokeWidth});

  final Color color;
  final double strokeWidth;

  // Leaf body: M11 20A7 7 0 0 1 9.8 6.1C15.5 5 17 4.48 19 2
  // c1 2 2 4.18 2 8 0 5.5-4.78 10-10 10Z
  static final Path _leafPath = Path()
    ..moveTo(11, 20)
    ..arcToPoint(
      const Offset(9.8, 6.1),
      radius: const Radius.circular(7),
      largeArc: false,
      clockwise: true,
    )
    ..cubicTo(15.5, 5, 17, 4.48, 19, 2)
    ..cubicTo(20, 4, 21, 6.18, 21, 10)
    ..cubicTo(21, 15.5, 16.22, 20, 11, 20)
    ..close();

  // Stem/vein: M2 21c0-3 1.85-5.36 5.08-6C9.5 14.52 12 13 13 12
  static final Path _stemPath = Path()
    ..moveTo(2, 21)
    ..cubicTo(2, 18, 3.85, 15.64, 7.08, 15)
    ..cubicTo(9.5, 14.52, 12, 13, 13, 12);

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..color = color;

    canvas.save();
    canvas.scale(size.width / 24, size.height / 24);
    canvas.drawPath(_leafPath, paint);
    canvas.drawPath(_stemPath, paint);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_LeafPainter oldDelegate) {
    return oldDelegate.color != color || oldDelegate.strokeWidth != strokeWidth;
  }
}
