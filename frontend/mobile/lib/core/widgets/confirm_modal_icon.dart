import 'package:clean_ops/core/constants/app_colors.dart';
import 'package:flutter/material.dart';

class ConfirmModalIcon extends StatelessWidget {
  const ConfirmModalIcon({this.isDestructive = true, super.key});

  final bool isDestructive;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 56,
      height: 56,
      decoration: BoxDecoration(
        color: isDestructive ? AppColors.errorFill : AppColors.orangeBadgeFill,
        shape: BoxShape.circle,
      ),
      alignment: Alignment.center,
      child: isDestructive
          ? const CustomPaint(
              size: Size(22, 22),
              painter: _WarningOutlinePainter(),
            )
          : const Icon(
              Icons.check_circle_outline_rounded,
              size: 28,
              color: AppColors.orange,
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
