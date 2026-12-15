import 'package:clean_ops/features/onboarding/presentation/view/widgets/onboarding_view_body.dart';
import 'package:flutter/material.dart';

class OnboardingView extends StatelessWidget {
  const OnboardingView({this.onComplete, super.key});
  final VoidCallback? onComplete;

  @override
  Widget build(BuildContext context) {
    return OnboardingViewBody(onComplete: onComplete);
  }
}
