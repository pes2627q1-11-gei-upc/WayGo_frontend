import 'package:material_ui/material_ui.dart';

/// Dynamic Google "G" logo painted cleanly without requiring asset images or extra packages.
class GoogleLogoIcon extends StatelessWidget {
  final double size;

  const GoogleLogoIcon({super.key, this.size = 20});

  @override
  Widget build(BuildContext context) {
    return CustomPaint(size: Size(size, size), painter: _GoogleLogoPainter());
  }
}

class _GoogleLogoPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final double w = size.width;
    final double h = size.height;
    final Offset center = Offset(w / 2, h / 2);
    final double outerRadius = w / 2;
    final double innerRadius = w * 0.28;

    final Paint paint = Paint()..style = PaintingStyle.fill;

    // 1. Blue arc (right arm & bar)
    paint.color = const Color(0xFF4285F4);
    final Path bluePath = Path();
    bluePath.moveTo(center.dx, center.dy);
    bluePath.arcTo(
      Rect.fromCircle(center: center, radius: outerRadius),
      -0.52,
      1.25,
      false,
    );
    bluePath.close();
    canvas.drawPath(bluePath, paint);

    // Blue horizontal bar
    canvas.drawRect(
      Rect.fromLTRB(
        center.dx,
        center.dy - (outerRadius - innerRadius) / 2,
        w,
        center.dy + (outerRadius - innerRadius) / 2,
      ),
      paint,
    );

    // 2. Green arc (bottom)
    paint.color = const Color(0xFF34A853);
    final Path greenPath = Path();
    greenPath.moveTo(center.dx, center.dy);
    greenPath.arcTo(
      Rect.fromCircle(center: center, radius: outerRadius),
      0.73,
      1.35,
      false,
    );
    greenPath.close();
    canvas.drawPath(greenPath, paint);

    // 3. Yellow arc (left/bottom-left)
    paint.color = const Color(0xFFFBBC05);
    final Path yellowPath = Path();
    yellowPath.moveTo(center.dx, center.dy);
    yellowPath.arcTo(
      Rect.fromCircle(center: center, radius: outerRadius),
      2.08,
      1.15,
      false,
    );
    yellowPath.close();
    canvas.drawPath(yellowPath, paint);

    // 4. Red arc (top)
    paint.color = const Color(0xFFEA4335);
    final Path redPath = Path();
    redPath.moveTo(center.dx, center.dy);
    redPath.arcTo(
      Rect.fromCircle(center: center, radius: outerRadius),
      3.23,
      1.25,
      false,
    );
    redPath.close();
    canvas.drawPath(redPath, paint);

    // Inner white circle to create G donut hole
    paint.color = Colors.white;
    canvas.drawCircle(center, innerRadius, paint);

    // White cutout box for Google G right arm notch
    final Rect cutout = Rect.fromLTRB(
      center.dx,
      center.dy - (outerRadius - innerRadius) / 2,
      center.dx + innerRadius + 1,
      center.dy - (outerRadius) / 2,
    );
    canvas.drawRect(cutout, paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
