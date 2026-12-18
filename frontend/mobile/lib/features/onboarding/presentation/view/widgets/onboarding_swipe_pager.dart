import 'package:clean_ops/features/onboarding/presentation/models/onboarding_slide_model.dart';
import 'package:clean_ops/features/onboarding/presentation/view/widgets/onboarding_slide_layout.dart';
import 'package:flutter/material.dart';

class CustomOnboardingPageView extends StatelessWidget {
  const CustomOnboardingPageView({
    required this.controller,
    required this.slides,
    required this.heroHeight,
    required this.scale,
    required this.onPageChanged,
    super.key,
  });

  final PageController controller;
  final List<OnboardingSlide> slides;
  final double heroHeight;
  final double scale;
  final ValueChanged<int> onPageChanged;

  @override
  Widget build(BuildContext context) {
    return PageView.builder(
      controller: controller,
      itemCount: slides.length,
      onPageChanged: onPageChanged,
      itemBuilder: (context, index) => OnboardingSlideLayout(
        slide: slides[index],
        heroHeight: heroHeight,
        scale: scale,
      ),
    );
  }
}
