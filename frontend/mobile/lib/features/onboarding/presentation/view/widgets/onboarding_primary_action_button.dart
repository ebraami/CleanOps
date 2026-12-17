import 'package:clean_ops/core/constants/app_colors.dart';
import 'package:flutter/material.dart';

class CustomOnboardingButton extends StatelessWidget {
  const CustomOnboardingButton({
    required this.label,
    required this.onPressed,
    this.scale = 1,
    super.key,
  });

  final String label;
  final VoidCallback onPressed;
  final double scale;

  @override
  Widget build(BuildContext context) {
    final height = 58 * scale;
    final radius = BorderRadius.circular(height / 2);

    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: radius,
        boxShadow: const [
          BoxShadow(
            color: AppColors.orangeGlow,
            blurRadius: 7,
            offset: Offset(0, 6),
          ),
        ],
      ),
      child: SizedBox(
        width: double.infinity,
        height: height,
        child: OutlinedButton(
          onPressed: onPressed,
          style: OutlinedButton.styleFrom(
            backgroundColor: AppColors.white,
            foregroundColor: AppColors.navyDeep,
            side: BorderSide(color: AppColors.orange, width: 2 * scale),
            shape: RoundedRectangleBorder(borderRadius: radius),
            padding: EdgeInsets.symmetric(horizontal: 24 * scale),
          ),
          child: Text(
            label,
            style: TextStyle(
              color: AppColors.navyDeep,
              fontSize: 17 * scale,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ),
    );
  }
}
