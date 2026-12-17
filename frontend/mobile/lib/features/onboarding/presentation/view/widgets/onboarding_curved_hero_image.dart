import 'package:clean_ops/features/onboarding/presentation/view/widgets/onboarding_image_clipper.dart';
import 'package:flutter/material.dart';

class CustomOnboardingImage extends StatelessWidget {
  const CustomOnboardingImage({
    required this.imagePath,
    this.width,
    this.height,
    this.borderRadius = BorderRadius.zero,
    this.fit = BoxFit.cover,
    this.alignment = Alignment.center,
    super.key,
  });

  final String imagePath;
  final double? width;
  final double? height;
  final BorderRadius borderRadius;
  final BoxFit fit;
  final Alignment alignment;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: borderRadius,
      child: ClipPath(
        clipper: const OnboardingImageClipper(),
        child: Image.asset(
          imagePath,
          width: width,
          height: height,
          fit: fit,
          alignment: alignment,
        ),
      ),
    );
  }
}
