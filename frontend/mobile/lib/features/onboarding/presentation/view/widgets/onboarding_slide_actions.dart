import 'package:clean_ops/features/onboarding/presentation/models/onboarding_slide_model.dart';
import 'package:clean_ops/features/onboarding/presentation/view/widgets/onboarding_primary_action_button.dart';
import 'package:clean_ops/features/onboarding/presentation/view/widgets/onboarding_step_indicator.dart';
import 'package:flutter/material.dart';

class OnboardingSlideActions extends StatelessWidget {
  const OnboardingSlideActions({
    required this.slide,
    required this.pageIndex,
    required this.pageCount,
    required this.scale,
    required this.onContinue,
    super.key,
  });

  final OnboardingSlide slide;
  final int pageIndex;
  final int pageCount;
  final double scale;
  final VoidCallback onContinue;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      CustomOnboardingPageIndicator(
        currentPage: pageIndex,
        pageCount: pageCount,
        scale: scale,
      ),
      Padding(
        padding: EdgeInsetsDirectional.fromSTEB(
          26 * scale,
          34 * scale,
          26 * scale,
          0,
        ),
        child: CustomOnboardingButton(
          label: slide.actionLabel,
          onPressed: onContinue,
          scale: scale,
        ),
      ),
    ],
  );
}
