import 'package:clean_ops/core/constants/app_colors.dart';
import 'package:flutter/material.dart';

class ConfirmModalIcon extends StatelessWidget {
  const ConfirmModalIcon({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 56,
      height: 56,
      decoration: const BoxDecoration(
        color: AppColors.errorFill,
        shape: BoxShape.circle,
      ),
      alignment: Alignment.center,
      child: const CustomPaint(
        size: Size(22, 22),
        painter: _WarningOutlinePainter(),
      ),
    );
  }
}

class _WarningOutlinePainter extends CustomPainter {
  const _WarningOutlinePainter();

  @override
  void paint(Canvas canvas, Size size) {
    final stroke = Paint()
      ..color = AppColors.error
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round;
    final triangle = Path()
      ..moveTo(size.width / 2, 1)
      ..lineTo(size.width - 1, size.height - 2)
      ..lineTo(1, size.height - 2)
      ..close();
    canvas.drawPath(triangle, stroke);
    canvas.drawLine(
      Offset(size.width / 2, 7),
      Offset(size.width / 2, 13),
      stroke,
    );
    canvas.drawCircle(
      Offset(size.width / 2, 16.5),
      0.8,
      Paint()..color = AppColors.error,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
