import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/constants/app_colors.dart';

class CukurinBrandMark extends StatelessWidget {
  const CukurinBrandMark({super.key, this.size = 96});

  final double size;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'CukurIn brand mark',
      image: true,
      child: ExcludeSemantics(
        child: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            color: AppColors.midnightNavy,
            borderRadius: BorderRadius.circular(size * 0.29),
            boxShadow: [
              BoxShadow(
                color: AppColors.midnightNavy.withValues(alpha: 0.14),
                blurRadius: size * 0.2,
                offset: Offset(0, size * 0.09),
              ),
            ],
          ),
          child: CustomPaint(painter: _BrandMarkPainter()),
        ),
      ),
    );
  }
}

class _BrandMarkPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final unit = math.min(size.width, size.height);
    final center = Offset(unit * 0.43, unit * 0.5);
    final radius = unit * 0.3;
    final cPaint = Paint()
      ..color = AppColors.pureWhite
      ..style = PaintingStyle.stroke
      ..strokeWidth = unit * 0.075
      ..strokeCap = StrokeCap.round;

    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      math.pi * 0.2,
      math.pi * 1.6,
      false,
      cPaint,
    );

    final pivot = Offset(unit * 0.49, unit * 0.5);
    final bladePaint = Paint()
      ..color = AppColors.pureWhite
      ..style = PaintingStyle.stroke
      ..strokeWidth = unit * 0.065
      ..strokeCap = StrokeCap.round;
    final kPath = Path()
      ..moveTo(pivot.dx, unit * 0.28)
      ..lineTo(pivot.dx, unit * 0.72)
      ..moveTo(pivot.dx, pivot.dy)
      ..lineTo(unit * 0.81, unit * 0.22)
      ..moveTo(pivot.dx, pivot.dy)
      ..lineTo(unit * 0.81, unit * 0.78);
    canvas.drawPath(kPath, bladePaint);

    final pivotPaint = Paint()
      ..color = AppColors.steelBlue
      ..style = PaintingStyle.fill;
    canvas.drawCircle(pivot, unit * 0.075, pivotPaint);
    canvas.drawCircle(
      pivot,
      unit * 0.075,
      Paint()
        ..color = AppColors.pureWhite
        ..style = PaintingStyle.stroke
        ..strokeWidth = unit * 0.018,
    );
  }

  @override
  bool shouldRepaint(covariant _BrandMarkPainter oldDelegate) => false;
}
