import 'package:clean_ops/core/constants/app_colors.dart';
import 'package:flutter/material.dart';

class OnboardingHeaderButton extends StatelessWidget {
  const OnboardingHeaderButton({
    required this.onPressed,
    required this.size,
    required this.child,
    super.key,
  });

  final VoidCallback onPressed;
  final double size;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: Material(
        color: AppColors.white,
        shape: const CircleBorder(),
        elevation: 3,
        shadowColor: const Color(0x330B2447),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onPressed,
          child: Center(child: child),
        ),
      ),
    );
  }
}
