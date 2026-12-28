import 'package:clean_ops/core/constants/app_colors.dart';
import 'package:flutter/material.dart';

class CustomOnboardingSkipButton extends StatelessWidget {
  const CustomOnboardingSkipButton({required this.onPressed, super.key});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.white,
      borderRadius: BorderRadius.circular(24),
      elevation: 3,
      shadowColor: const Color(0x330B2447),
      child: InkWell(
        borderRadius: BorderRadius.circular(24),
        onTap: onPressed,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minWidth: 54, minHeight: 48),
          child: const Padding(
            padding: EdgeInsets.symmetric(horizontal: 14),
            child: Center(
              child: Text(
                'Skip',
                style: TextStyle(
                  color: AppColors.navy,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
