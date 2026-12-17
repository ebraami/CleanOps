import 'package:clean_ops/features/onboarding/presentation/models/onboarding_slide_model.dart';
import 'package:clean_ops/features/onboarding/presentation/view/widgets/onboarding_slide_actions.dart';
import 'package:clean_ops/features/onboarding/presentation/view/widgets/onboarding_slide_copy.dart';
import 'package:flutter/material.dart';

class OnboardingContentSection extends StatelessWidget {
  const OnboardingContentSection({
    required this.slide,
    required this.pageIndex,
    required this.pageCount,
    required this.scale,
    required this.bottomInset,
    required this.onContinue,
    super.key,
  });

  final OnboardingSlide slide;
  final int pageIndex;
  final int pageCount;
  final double scale;
  final double bottomInset;
  final VoidCallback onContinue;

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
            child: IntrinsicHeight(
              child: Padding(
                padding: EdgeInsetsDirectional.only(
                  top: 30 * scale,
                  bottom: bottomInset + 20 * scale,
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    OnboardingSlideCopy(slide: slide, scale: scale),
                    OnboardingSlideActions(
                      slide: slide,
                      pageIndex: pageIndex,
                      pageCount: pageCount,
                      scale: scale,
                      onContinue: onContinue,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
