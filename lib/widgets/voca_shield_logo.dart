
import 'package:flutter/material.dart';

class VocaShieldLogo extends StatelessWidget {
  const VocaShieldLogo({
    super.key,
    this.logoSize = 150,
    this.showWordmark = true,
    this.darkBackground = false,
  });

  final double logoSize;
  final bool showWordmark;
  final bool darkBackground;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          width: logoSize,
          height: logoSize * 1.12,
          child: Stack(
            alignment: Alignment.center,
            children: [
              CustomPaint(
                size: Size(logoSize, logoSize * 1.12),
                painter: _ShieldPainter(),
              ),
              Icon(
                Icons.memory_rounded,
                size: logoSize * 0.38,
                color: Colors.white,
                shadows: const [
                  Shadow(
                    color: Color(0x6600D9FF),
                    blurRadius: 18,
                  ),
                ],
              ),
              Positioned(
                top: logoSize * 0.22,
                right: logoSize * 0.24,
                child: _node(logoSize * 0.075),
              ),
              Positioned(
                bottom: logoSize * 0.27,
                left: logoSize * 0.23,
                child: _node(logoSize * 0.055),
              ),
            ],
          ),
        ),
        if (showWordmark) ...[
          const SizedBox(height: 12),
          Text(
            'VOCA',
            style: TextStyle(
              fontSize: logoSize * 0.22,
              fontWeight: FontWeight.w900,
              letterSpacing: 4,
              color: darkBackground
                  ? Colors.white
                  : const Color(0xFF172554),
            ),
          ),
          Text(
            'TECHXPO',
            style: TextStyle(
              fontSize: logoSize * 0.105,
              fontWeight: FontWeight.w800,
              letterSpacing: 5,
              color: const Color(0xFF0891D1),
            ),
          ),
          const SizedBox(height: 5),
          Text(
            'CONNECT • CREATE • INNOVATE',
            style: TextStyle(
              fontSize: logoSize * 0.055,
              fontWeight: FontWeight.w600,
              letterSpacing: 1.4,
              color: darkBackground
                  ? Colors.white70
                  : const Color(0xFF64748B),
            ),
          ),
        ],
      ],
    );
  }

  Widget _node(double size) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: const Color(0xFF67E8F9),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF06B6D4).withOpacity(0.8),
            blurRadius: size,
            spreadRadius: 2,
          ),
        ],
      ),
    );
  }
}

class _ShieldPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    final shield = Path()
      ..moveTo(w * 0.5, h * 0.035)
      ..lineTo(w * 0.93, h * 0.19)
      ..lineTo(w * 0.87, h * 0.62)
      ..cubicTo(
        w * 0.83, h * 0.79,
        w * 0.64, h * 0.94,
        w * 0.5, h * 0.98,
      )
      ..cubicTo(
        w * 0.36, h * 0.94,
        w * 0.17, h * 0.79,
        w * 0.13, h * 0.62,
      )
      ..lineTo(w * 0.07, h * 0.19)
      ..close();

    final shadowPaint = Paint()
      ..color = const Color(0x553B82F6)
      ..maskFilter = const MaskFilter.blur(
        BlurStyle.normal,
        16,
      );

    canvas.drawPath(
      shield.shift(Offset(0, h * 0.015)),
      shadowPaint,
    );

    final outerPaint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          Color(0xFF312E81),
          Color(0xFF2563EB),
          Color(0xFF06B6D4),
        ],
      ).createShader(
        Rect.fromLTWH(0, 0, w, h),
      );

    canvas.drawPath(shield, outerPaint);

    final inner = Path()
      ..moveTo(w * 0.5, h * 0.09)
      ..lineTo(w * 0.86, h * 0.22)
      ..lineTo(w * 0.81, h * 0.60)
      ..cubicTo(
        w * 0.77, h * 0.75,
        w * 0.62, h * 0.87,
        w * 0.5, h * 0.92,
      )
      ..cubicTo(
        w * 0.38, h * 0.87,
        w * 0.23, h * 0.75,
        w * 0.19, h * 0.60,
      )
      ..lineTo(w * 0.14, h * 0.22)
      ..close();

    canvas.drawPath(
      inner,
      Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = w * 0.025,
    );

    final innerFill = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          Color(0xFF0EA5E9),
          Color(0xFF1D4ED8),
          Color(0xFF172554),
        ],
      ).createShader(Rect.fromLTWH(0, 0, w, h));

    canvas.drawPath(inner, innerFill);

    final circuitPaint = Paint()
      ..color = const Color(0xFF67E8F9).withOpacity(0.8)
      ..strokeWidth = w * 0.009
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    final circuits = [
      Path()
        ..moveTo(w * 0.22, h * 0.35)
        ..lineTo(w * 0.32, h * 0.35)
        ..lineTo(w * 0.39, h * 0.42),
      Path()
        ..moveTo(w * 0.78, h * 0.35)
        ..lineTo(w * 0.68, h * 0.35)
        ..lineTo(w * 0.61, h * 0.42),
      Path()
        ..moveTo(w * 0.24, h * 0.57)
        ..lineTo(w * 0.34, h * 0.57)
        ..lineTo(w * 0.39, h * 0.53),
      Path()
        ..moveTo(w * 0.76, h * 0.57)
        ..lineTo(w * 0.66, h * 0.57)
        ..lineTo(w * 0.61, h * 0.53),
    ];

    for (final path in circuits) {
      canvas.drawPath(path, circuitPaint);
    }

    final highlight = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          Colors.white.withOpacity(0.20),
          Colors.transparent,
        ],
      ).createShader(Rect.fromLTWH(0, 0, w, h * 0.5));

    canvas.drawPath(inner, highlight);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) {
    return false;
  }
}
