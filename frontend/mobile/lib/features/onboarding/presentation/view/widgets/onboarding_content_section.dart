import 'package:clean_ops/features/onboarding/presentation/models/onboarding_slide_model.dart';
import 'package:clean_ops/features/onboarding/presentation/view/widgets/onboarding_slide_copy.dart';
import 'package:flutter/material.dart';

class OnboardingContentSection extends StatelessWidget {
  const OnboardingContentSection({
    required this.slide,
    required this.scale,
    super.key,
  });

  final OnboardingSlide slide;
  final double scale;

  @override
  Widget build(BuildContext context) => Expanded(
    child: LayoutBuilder(
      builder: (context, constraints) => SingleChildScrollView(
        child: Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: 390,
              minHeight: constraints.maxHeight,
            ),
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                20 * scale,
                26 * scale,
                20 * scale,
                12 * scale,
              ),
              child: OnboardingSlideCopy(slide: slide, scale: scale),
            ),
          ),
        ),
      ),
    ),
  );
}
