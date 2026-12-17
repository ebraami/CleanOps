import 'dart:math' as math;

import 'package:clean_ops/features/onboarding/presentation/view/widgets/onboarding_back_navigation_button.dart';
import 'package:clean_ops/features/onboarding/presentation/view/widgets/onboarding_skip_action_button.dart';
import 'package:flutter/material.dart';

class CustomOnboardingHeader extends StatelessWidget {
  const CustomOnboardingHeader({
    required this.showBackButton,
    required this.onBack,
    required this.onSkip,
    super.key,
  });

  final bool showBackButton;
  final VoidCallback onBack;
  final VoidCallback onSkip;

  @override
  Widget build(BuildContext context) {
    return Positioned(
      top: math.max(44, MediaQuery.viewPaddingOf(context).top + 8),
      left: 18,
      right: 18,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Visibility(
            visible: showBackButton,
            maintainSize: true,
            maintainAnimation: true,
            maintainState: true,
            child: CustomOnboardingBackButton(onPressed: onBack),
          ),
          CustomOnboardingSkipButton(onPressed: onSkip),
        ],
      ),
    );
  }
}
