import 'dart:math' as math;

import 'package:clean_ops/core/widgets/custom_brand_mark.dart';
import 'package:clean_ops/core/widgets/custom_brand_wordmark.dart';
import 'package:flutter/material.dart';

class CustomOnboardingBrandLogo extends StatelessWidget {
  const CustomOnboardingBrandLogo({
    required this.top,
    required this.scale,
    super.key,
  });

  final double top;
  final double scale;

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.sizeOf(context).width;
    final markSize = 47 * scale;
    final wordmarkWidth = 120 * scale;
    return Positioned(
      top: math.max(top * scale, MediaQuery.viewPaddingOf(context).top + 8),
      left: screenWidth * (112 / 390),
      child: SizedBox(
        width: 171 * scale,
        height: 43 * scale,
        child: Stack(
          children: [
            Positioned(
              left: 0,
              top: 0,
              child: CustomBrandMark(
                width: markSize,
                height: markSize * (43 / 47),
              ),
            ),
            Positioned(
              left: 51 * scale,
              top: 11 * scale,
              child: CustomBrandWordmark(
                width: wordmarkWidth,
                height: 24 * scale,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
