import 'dart:math' as math;

import 'package:clean_ops/features/onboarding/presentation/models/onboarding_slide_model.dart';
import 'package:clean_ops/features/onboarding/presentation/view/widgets/onboarding_content_section.dart';
import 'package:clean_ops/features/onboarding/presentation/view/widgets/onboarding_hero_section.dart';
import 'package:flutter/material.dart';

class OnboardingSlideLayout extends StatelessWidget {
  const OnboardingSlideLayout({
    required this.slide,
    required this.pageIndex,
    required this.pageCount,
    required this.onBack,
    required this.onSkip,
    required this.onContinue,
    super.key,
  });

  final OnboardingSlide slide;
  final int pageIndex;
  final int pageCount;
  final VoidCallback onBack;
  final VoidCallback onSkip;
  final VoidCallback onContinue;

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final bottomInset = MediaQuery.viewPaddingOf(context).bottom;
    final isLandscape = size.width > size.height;
    final scale = math
        .min(size.width / 390, size.height / 844)
        .clamp(0.72, 1.15)
        .toDouble();
    final heroHeight = math.min(
      470 * scale,
      size.height * (isLandscape ? 0.45 : 0.68),
    );

    return Column(
      children: [
        OnboardingHeroSection(
          slide: slide,
          height: heroHeight,
          scale: scale,
          showBackButton: pageIndex > 0,
          onBack: onBack,
          onSkip: onSkip,
        ),
        OnboardingContentSection(
          slide: slide,
          pageIndex: pageIndex,
          pageCount: pageCount,
          scale: scale,
          bottomInset: bottomInset,
          onContinue: onContinue,
        ),
      ],
    );
  }
}
