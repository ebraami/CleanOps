import 'package:clean_ops/features/onboarding/presentation/models/onboarding_slide_model.dart';
import 'package:clean_ops/features/onboarding/presentation/view/widgets/onboarding_page_header.dart';
import 'package:clean_ops/features/onboarding/presentation/view/widgets/onboarding_floating_brand_logo.dart';
import 'package:clean_ops/features/onboarding/presentation/view/widgets/onboarding_curved_hero_image.dart';
import 'package:flutter/material.dart';

class OnboardingHeroSection extends StatelessWidget {
  const OnboardingHeroSection({
    required this.slide,
    required this.height,
    required this.scale,
    required this.showBackButton,
    required this.onBack,
    required this.onSkip,
    super.key,
  });

  final OnboardingSlide slide;
  final double height;
  final double scale;
  final bool showBackButton;
  final VoidCallback onBack;
  final VoidCallback onSkip;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: double.infinity,
    height: height,
    child: Stack(
      fit: StackFit.expand,
      children: [
        CustomOnboardingImage(imagePath: slide.imageAsset, fit: BoxFit.cover),
        CustomOnboardingBrandLogo(top: slide.logoTop, scale: scale),
        CustomOnboardingHeader(
          showBackButton: showBackButton,
          onBack: onBack,
          onSkip: onSkip,
        ),
      ],
    ),
  );
}
