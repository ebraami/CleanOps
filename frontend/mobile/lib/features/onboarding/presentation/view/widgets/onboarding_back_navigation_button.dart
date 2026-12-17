import 'package:clean_ops/core/constants/app_colors.dart';
import 'package:clean_ops/features/onboarding/presentation/view/widgets/onboarding_header_button.dart';
import 'package:flutter/material.dart';

class CustomOnboardingBackButton extends StatelessWidget {
  const CustomOnboardingBackButton({required this.onPressed, super.key});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return OnboardingHeaderButton(
      onPressed: onPressed,
      size: 30,
      child: const Icon(
        Icons.arrow_back_ios_new_rounded,
        size: 15,
        color: AppColors.navy,
      ),
    );
  }
}
