import 'package:clean_ops/features/onboarding/presentation/models/onboarding_slide_model.dart';
import 'package:clean_ops/features/onboarding/presentation/view/widgets/onboarding_content_section.dart';
import 'package:clean_ops/features/onboarding/presentation/view/widgets/onboarding_hero_section.dart';
import 'package:flutter/material.dart';

class OnboardingSlideLayout extends StatelessWidget {
  const OnboardingSlideLayout({
    required this.slide,
    required this.heroHeight,
    required this.scale,
    super.key,
  });

  final OnboardingSlide slide;
  final double heroHeight;
  final double scale;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        OnboardingHeroSection(
          slide: slide,
          height: heroHeight,
          scale: scale,
        ),
        OnboardingContentSection(
          slide: slide,
          scale: scale,
        ),
      ],
    );
  }
}
